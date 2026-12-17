-- PATO 007: confirmación de finalización por parte del cliente.
-- Aplicar después de la migración de customer tracking.
-- Aditivo: no elimina ni reemplaza las funciones existentes.

begin;

-- Distingue la finalización confirmada por el cliente del futuro auto-cierre.
alter table public.service_requests
  add column if not exists customer_confirmed_at timestamptz,
  add column if not exists completion_source text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.service_requests'::regclass
      and conname = 'service_requests_completion_source_check'
  ) then
    alter table public.service_requests
      add constraint service_requests_completion_source_check
      check (
        completion_source is null
        or completion_source in ('customer', 'auto_timeout')
      );
  end if;
end;
$$;

-- La credencial pública es el token original; a esta función solo llega su hash.
-- Solo permite cerrar solicitudes válidas que estén esperando confirmación.
create or replace function public.confirm_customer_tracking_by_hash(
  p_token_hash text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'TOKEN_INVALID' using errcode = '22023';
  end if;

  update public.service_requests as sr
  set
    status = 'completed',
    customer_confirmed_at = now(),
    completion_source = 'customer',
    updated_at = now()
  where sr.status = 'awaiting_customer_confirmation'
    and exists (
      select 1
      from public.customer_tracking_tokens as ct
      where ct.service_request_id = sr.id
        and ct.token_hash = p_token_hash
        and ct.revoked_at is null
        and ct.expires_at > now()
    );

  if not found then
    -- Mismo mensaje si el enlace no sirve o el trabajo ya no espera confirmación.
    raise exception 'NOT_CONFIRMABLE' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public.confirm_customer_tracking_by_hash(text)
  from public, anon, authenticated;
grant execute on function public.confirm_customer_tracking_by_hash(text)
  to service_role;

commit;

notify pgrst, 'reload schema';
