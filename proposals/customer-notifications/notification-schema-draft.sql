-- PATO customer tracking notifications — DRAFT ONLY.
-- Do not run this file. Reconcile the live schema and migration history first.
-- This draft does not store tracking tokens, full tracking URLs, or raw destinations.

begin;

alter table public.service_requests
  add column tracking_notification_preference text not null default 'none',
  add column tracking_notification_consent_at timestamptz;

alter table public.service_requests
  add constraint service_requests_tracking_notification_preference_check
  check (tracking_notification_preference in ('none', 'whatsapp', 'email', 'both')),
  add constraint service_requests_tracking_notification_consent_check
  check (
    (tracking_notification_preference = 'none' and tracking_notification_consent_at is null)
    or
    (tracking_notification_preference <> 'none' and tracking_notification_consent_at is not null)
  );

create table public.customer_notification_attempts (
  id uuid primary key default gen_random_uuid(),
  service_request_id uuid not null
    references public.service_requests(id) on delete cascade,
  channel text not null check (channel in ('whatsapp', 'email')),
  attempt_number integer not null check (attempt_number > 0),
  provider text not null check (char_length(btrim(provider)) between 1 and 80),
  status text not null check (status in ('pending', 'sent', 'failed')),
  destination_masked text,
  provider_message_id text,
  safe_error_code text,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (service_request_id, channel, attempt_number),
  check (status <> 'sent' or sent_at is not null)
);

alter table public.customer_notification_attempts enable row level security;
revoke all on table public.customer_notification_attempts
  from public, anon, authenticated;
grant select, insert, update on table public.customer_notification_attempts to service_role;

-- This draft intentionally has no browser-facing policies or public RPC.
-- Provider calls, retry behavior, and retention policy need approval before migration.

commit;
