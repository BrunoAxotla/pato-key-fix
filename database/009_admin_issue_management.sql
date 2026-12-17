-- PATO v10: gestión administrativa de incidencias.
-- Aditiva: conserva incidencias, asignaciones y funciones existentes.
-- Ejecutar una sola vez en Supabase SQL Editor.

begin;

-- Una solicitud puede tener varias incidencias históricas, pero solo una abierta/en revisión.
-- Esto permite volver a reportar si un servicio reabierto continúa sin resolverse.
do $$
declare
  v_constraint record;
  v_service_request_attnum smallint;
begin
  select a.attnum into v_service_request_attnum
  from pg_attribute a
  where a.attrelid = 'public.service_request_issues'::regclass
    and a.attname = 'service_request_id'
    and not a.attisdropped;

  for v_constraint in
    select c.conname
    from pg_constraint c
    where c.conrelid = 'public.service_request_issues'::regclass
      and c.contype = 'u'
      and pg_catalog.array_length(c.conkey, 1) = 1
      and c.conkey[1] = v_service_request_attnum
  loop
    execute format(
      'alter table public.service_request_issues drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

create unique index if not exists service_request_issues_one_active_per_request_idx
  on public.service_request_issues(service_request_id)
  where status in ('open', 'in_review');

-- Reemplazamos el RPC de reporte para preservar la historia y permitir
-- un nuevo reporte solo cuando el anterior ya se resolvió/descartó.
create or replace function public.report_customer_tracking_problem_by_hash(
  p_token_hash text,
  p_category text,
  p_details text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request_id uuid;
  v_request_status text;
  v_issue_id uuid;
  v_details text := nullif(pg_catalog.btrim(coalesce(p_details, '')), '');
begin
  if p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'TOKEN_INVALID' using errcode = '22023';
  end if;

  if p_category is null or p_category not in (
    'incomplete_work', 'issue_persists', 'damage', 'price_disagreement', 'other'
  ) then
    raise exception 'PROBLEM_CATEGORY_INVALID' using errcode = '22023';
  end if;

  if v_details is null or pg_catalog.char_length(v_details) < 10 then
    raise exception 'PROBLEM_DETAILS_REQUIRED' using errcode = '22023';
  end if;
  if pg_catalog.char_length(v_details) > 2000 then
    raise exception 'PROBLEM_DETAILS_TOO_LONG' using errcode = '22023';
  end if;

  -- El bloqueo serializa los reportes y la confirmación para una solicitud.
  select sr.id, sr.status
    into v_request_id, v_request_status
  from public.customer_tracking_tokens ct
  join public.service_requests sr on sr.id = ct.service_request_id
  where ct.token_hash = p_token_hash
    and ct.revoked_at is null
    and ct.expires_at > pg_catalog.now()
  for update of sr;

  if not found then
    raise exception 'TRACKING_TOKEN_INVALID' using errcode = 'P0002';
  end if;

  if v_request_status = 'disputed' then
    raise exception 'PROBLEM_ALREADY_REPORTED' using errcode = 'P0001';
  end if;

  if v_request_status <> 'awaiting_customer_confirmation' then
    raise exception 'REQUEST_NOT_REPORTABLE' using errcode = 'P0001';
  end if;

  begin
    insert into public.service_request_issues (
      service_request_id, category, details, status, reported_at
    ) values (
      v_request_id, p_category, v_details, 'open', pg_catalog.now()
    ) returning id into v_issue_id;
  exception
    when unique_violation then
      raise exception 'PROBLEM_ALREADY_REPORTED' using errcode = 'P0001';
  end;

  update public.service_requests
  set status = 'disputed', updated_at = pg_catalog.now()
  where id = v_request_id
    and status = 'awaiting_customer_confirmation';

  if not found then
    raise exception 'REQUEST_NOT_REPORTABLE' using errcode = 'P0001';
  end if;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'issue_id', v_issue_id,
    'service_request_status', 'disputed'
  );
end;
$$;

revoke all on function public.report_customer_tracking_problem_by_hash(text, text, text)
  from public, anon, authenticated;
grant execute on function public.report_customer_tracking_problem_by_hash(text, text, text)
  to service_role;

-- Auditoría de quién tomó y resolvió cada caso.
alter table public.service_request_issues
  add column if not exists reviewed_by uuid references auth.users(id),
  add column if not exists review_started_at timestamptz,
  add column if not exists resolved_by uuid references auth.users(id),
  add column if not exists resolution_action text;

-- Acciones válidas que resuelven o descartan el caso.
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.service_request_issues'::regclass
      and conname = 'service_request_issues_resolution_action_check'
  ) then
    alter table public.service_request_issues
      add constraint service_request_issues_resolution_action_check
      check (
        resolution_action is null or resolution_action in (
          'complete_service',
          'reopen_service',
          'return_to_confirmation',
          'dismiss'
        )
      );
  end if;
end;
$$;

-- Damos soporte al origen de cierre administrativo sin fingir que el cliente
-- confirmó el servicio. Eliminamos checks previos asociados a esta columna,
-- cualquiera que sea su nombre, y dejamos una restricción explícita.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select c.conname
    from pg_constraint c
    join pg_attribute a
      on a.attrelid = c.conrelid
     and a.attnum = any(c.conkey)
    where c.conrelid = 'public.service_requests'::regclass
      and c.contype = 'c'
      and a.attname = 'completion_source'
  loop
    execute format(
      'alter table public.service_requests drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.service_requests
  add constraint service_requests_completion_source_check
  check (
    completion_source is null or completion_source in (
      'customer',
      'auto_timeout',
      'admin'
    )
  );

-- Todas las transiciones de administración se realizan en una transacción.
-- Solo service_role puede ejecutar esta función; el endpoint también verifica
-- getUser() y role=admin, y la función vuelve a comprobar el rol en auth.users.
create or replace function public.admin_manage_service_request_issue(
  p_issue_id uuid,
  p_admin_user_id uuid,
  p_action text,
  p_resolution_action text,
  p_resolution_notes text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_issue public.service_request_issues%rowtype;
  v_request public.service_requests%rowtype;
  v_admin_role text;
  v_notes text;
begin
  select u.raw_user_meta_data ->> 'role'
    into v_admin_role
  from auth.users u
  where u.id = p_admin_user_id;

  if v_admin_role is distinct from 'admin' then
    raise exception 'ADMIN_NOT_AUTHORIZED' using errcode = '42501';
  end if;

  select i.*
    into v_issue
  from public.service_request_issues i
  where i.id = p_issue_id
  for update;

  if not found then
    raise exception 'ISSUE_NOT_FOUND' using errcode = 'P0002';
  end if;

  select sr.*
    into v_request
  from public.service_requests sr
  where sr.id = v_issue.service_request_id
  for update;

  if not found then
    raise exception 'REQUEST_NOT_FOUND' using errcode = 'P0002';
  end if;

  if p_action is null or p_action not in ('take', 'resolve') then
    raise exception 'INVALID_ISSUE_ACTION' using errcode = '22023';
  end if;

  if p_action = 'take' then
    if v_issue.status = 'in_review' then
      if v_issue.reviewed_by = p_admin_user_id then
        return jsonb_build_object(
          'success', true,
          'issue_id', v_issue.id,
          'issue_status', v_issue.status,
          'request_status', v_request.status,
          'idempotent', true
        );
      end if;
      raise exception 'ISSUE_ALREADY_IN_REVIEW' using errcode = 'P0001';
    end if;

    if v_issue.status <> 'open' then
      raise exception 'ISSUE_NOT_OPEN' using errcode = 'P0001';
    end if;

    if v_request.status <> 'disputed' then
      raise exception 'REQUEST_NOT_DISPUTED' using errcode = 'P0001';
    end if;

    update public.service_request_issues
    set status = 'in_review',
        reviewed_by = p_admin_user_id,
        review_started_at = now(),
        updated_at = now()
    where id = v_issue.id;

    return jsonb_build_object(
      'success', true,
      'issue_id', v_issue.id,
      'issue_status', 'in_review',
      'request_status', v_request.status
    );
  end if;

  if p_action <> 'resolve' then
    raise exception 'INVALID_ISSUE_ACTION' using errcode = '22023';
  end if;

  if v_issue.status <> 'in_review' then
    raise exception 'ISSUE_NOT_IN_REVIEW' using errcode = 'P0001';
  end if;

  v_notes := nullif(btrim(coalesce(p_resolution_notes, '')), '');
  if v_notes is null or char_length(v_notes) < 5 or char_length(v_notes) > 2000 then
    raise exception 'INVALID_RESOLUTION_NOTES' using errcode = '22023';
  end if;

  if p_resolution_action is null or p_resolution_action not in (
    'complete_service',
    'reopen_service',
    'return_to_confirmation',
    'dismiss'
  ) then
    raise exception 'INVALID_RESOLUTION_ACTION' using errcode = '22023';
  end if;

  if v_request.status <> 'disputed' then
    raise exception 'REQUEST_NOT_DISPUTED' using errcode = 'P0001';
  end if;

  if p_resolution_action = 'complete_service' then
    update public.service_requests
    set status = 'completed',
        completion_source = 'admin',
        customer_confirmed_at = null,
        updated_at = now()
    where id = v_request.id;

    update public.service_request_issues
    set status = 'resolved',
        resolution_action = p_resolution_action,
        resolution_notes = v_notes,
        resolved_by = p_admin_user_id,
        resolved_at = now(),
        updated_at = now()
    where id = v_issue.id;

    return jsonb_build_object(
      'success', true,
      'issue_id', v_issue.id,
      'issue_status', 'resolved',
      'request_status', 'completed',
      'resolution_action', p_resolution_action
    );
  elsif p_resolution_action = 'reopen_service' then
    -- La asignación previa queda como historial de lo que registró el cerrajero.
    -- La solicitud vuelve a pending para que el mecanismo de matching existente
    -- pueda ofrecerla otra vez. No se borra ni se modifica ese historial.
    if exists (
      select 1
      from public.service_assignments sa
      where sa.service_request_id = v_request.id
        and sa.status in ('assigned', 'in_progress')
    ) then
      raise exception 'REQUEST_HAS_ACTIVE_ASSIGNMENT' using errcode = 'P0001';
    end if;

    update public.service_requests
    set status = 'pending',
        completion_source = null,
        customer_confirmed_at = null,
        updated_at = now()
    where id = v_request.id;

    update public.service_request_issues
    set status = 'resolved',
        resolution_action = p_resolution_action,
        resolution_notes = v_notes,
        resolved_by = p_admin_user_id,
        resolved_at = now(),
        updated_at = now()
    where id = v_issue.id;

    return jsonb_build_object(
      'success', true,
      'issue_id', v_issue.id,
      'issue_status', 'resolved',
      'request_status', 'pending',
      'resolution_action', p_resolution_action
    );
  elsif p_resolution_action = 'return_to_confirmation' then
    update public.service_requests
    set status = 'awaiting_customer_confirmation',
        completion_source = null,
        customer_confirmed_at = null,
        updated_at = now()
    where id = v_request.id;

    update public.service_request_issues
    set status = 'resolved',
        resolution_action = p_resolution_action,
        resolution_notes = v_notes,
        resolved_by = p_admin_user_id,
        resolved_at = now(),
        updated_at = now()
    where id = v_issue.id;

    return jsonb_build_object(
      'success', true,
      'issue_id', v_issue.id,
      'issue_status', 'resolved',
      'request_status', 'awaiting_customer_confirmation',
      'resolution_action', p_resolution_action
    );
  else
    -- Descartar el reporte NO completa el servicio automáticamente. Se devuelve
    -- a la espera de confirmación para que el cliente conserve esa decisión.
    update public.service_requests
    set status = 'awaiting_customer_confirmation',
        completion_source = null,
        customer_confirmed_at = null,
        updated_at = now()
    where id = v_request.id;

    update public.service_request_issues
    set status = 'dismissed',
        resolution_action = 'dismiss',
        resolution_notes = v_notes,
        resolved_by = p_admin_user_id,
        resolved_at = now(),
        updated_at = now()
    where id = v_issue.id;

    return jsonb_build_object(
      'success', true,
      'issue_id', v_issue.id,
      'issue_status', 'dismissed',
      'request_status', 'awaiting_customer_confirmation',
      'resolution_action', 'dismiss'
    );
  end if;
end;
$$;

revoke all on function public.admin_manage_service_request_issue(uuid, uuid, text, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_manage_service_request_issue(uuid, uuid, text, text, text)
  to service_role;

notify pgrst, 'reload schema';

commit;
