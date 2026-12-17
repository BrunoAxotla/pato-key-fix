-- Use Auth app_metadata, which users cannot edit themselves, as the
-- authoritative administrator role for issue-management actions.
-- Keep the RPC server-only; the Next.js endpoint validates the signed-in user.
BEGIN;

CREATE OR REPLACE FUNCTION public.admin_manage_service_request_issue (
  p_issue_id          uuid,
  p_admin_user_id     uuid,
  p_action            text,
  p_resolution_action text,
  p_resolution_notes  text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
declare
  v_issue public.service_request_issues%rowtype;
  v_request public.service_requests%rowtype;
  v_admin_role text;
  v_notes text;
begin
  select u.raw_app_meta_data ->> 'role'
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
$function$;

REVOKE ALL ON FUNCTION public.admin_manage_service_request_issue(uuid, uuid, text, text, text)
  FROM PUBLIC, anon, authenticated, service_role, postgres;
GRANT EXECUTE ON FUNCTION public.admin_manage_service_request_issue(uuid, uuid, text, text, text)
  TO service_role, postgres;

COMMIT;
