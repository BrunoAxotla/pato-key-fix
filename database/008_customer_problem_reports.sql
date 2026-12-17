-- PATO 008: reportar un problema desde el enlace privado de seguimiento.
-- Aditivo: conserva la máquina de estados y el historial de asignaciones.

begin;

-- Una reclamación saca la solicitud del estado que permite confirmar o
-- auto-cerrar el trabajo; no modifica la asignación histórica del cerrajero.
alter table public.service_requests
  drop constraint if exists service_requests_status_check;

alter table public.service_requests
  add constraint service_requests_status_check
  check (
    status in (
      'pending',
      'notified',
      'accepted',
      'assigned',
      'in_progress',
      'awaiting_customer_confirmation',
      'completed',
      'cancelled',
      'disputed'
    )
  );

create table if not exists public.service_request_issues (
  id uuid primary key default gen_random_uuid(),
  service_request_id uuid not null unique
    references public.service_requests(id) on delete cascade,
  category text not null
    check (category in (
      'incomplete_work',
      'issue_persists',
      'damage',
      'price_disagreement',
      'other'
    )),
  details text not null
    check (char_length(btrim(details)) between 10 and 2000),
  status text not null default 'open'
    check (status in ('open', 'in_review', 'resolved', 'dismissed')),
  reported_at timestamptz not null default now(),
  resolved_at timestamptz,
  resolution_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_service_request_issues_status_reported
  on public.service_request_issues(status, reported_at desc);

alter table public.service_request_issues enable row level security;
revoke all on table public.service_request_issues from public, anon, authenticated;
grant select, insert, update on table public.service_request_issues to service_role;

drop trigger if exists service_request_issues_set_updated_at
  on public.service_request_issues;
create trigger service_request_issues_set_updated_at
before update on public.service_request_issues
for each row execute function public.set_updated_at();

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

  -- La fila se bloquea para que reportar y confirmar no puedan ganar a la vez.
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

  if v_request_status <> 'awaiting_customer_confirmation' then
    if v_request_status = 'disputed' then
      raise exception 'PROBLEM_ALREADY_REPORTED' using errcode = 'P0001';
    end if;
    raise exception 'REQUEST_NOT_REPORTABLE' using errcode = 'P0001';
  end if;

  insert into public.service_request_issues (
    service_request_id, category, details, status, reported_at
  ) values (
    v_request_id, p_category, v_details, 'open', pg_catalog.now()
  )
  on conflict (service_request_id) do nothing
  returning id into v_issue_id;

  if v_issue_id is null then
    raise exception 'PROBLEM_ALREADY_REPORTED' using errcode = 'P0001';
  end if;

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

commit;
notify pgrst, 'reload schema';
