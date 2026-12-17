SET local check_function_bodies = off;

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON SEQUENCES FROM "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON FUNCTIONS FROM "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" REVOKE ALL ON TABLES FROM "service_role";

CREATE TABLE "public"."addresses" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "cp"                 character varying(5)     NOT NULL,
  "state"              text                     NOT NULL,
  "municipality"       text                     NOT NULL,
  "neighborhood"       text                     NOT NULL,
  "street_number"      text                     NOT NULL,
  "references_text"    text                     NOT NULL,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "addresses_cp_check" CHECK (((cp)::text ~ '^[0-9]{5}$'::text)),
  CONSTRAINT "addresses_municipality_length" CHECK (((char_length(TRIM(BOTH FROM municipality)) >= 1) AND (char_length(TRIM(BOTH FROM municipality)) <= 100))),
  CONSTRAINT "addresses_neighborhood_length" CHECK (((char_length(TRIM(BOTH FROM neighborhood)) >= 1) AND (char_length(TRIM(BOTH FROM neighborhood)) <= 150))),
  CONSTRAINT "addresses_pkey" PRIMARY KEY (id),
  CONSTRAINT "addresses_references_length" CHECK (((char_length(TRIM(BOTH FROM references_text)) >= 1) AND (char_length(TRIM(BOTH FROM references_text)) <= 1000))),
  CONSTRAINT "addresses_service_request_id_key" UNIQUE (service_request_id),
  CONSTRAINT "addresses_state_length" CHECK (((char_length(TRIM(BOTH FROM state)) >= 1) AND (char_length(TRIM(BOTH FROM state)) <= 100))),
  CONSTRAINT "addresses_street_number_length" CHECK (((char_length(TRIM(BOTH FROM street_number)) >= 1) AND (char_length(TRIM(BOTH FROM street_number)) <= 200)))
);

ALTER TABLE "public"."addresses"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."commercial_details" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "commercial_type"    text                     NOT NULL,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "commercial_details_pkey" PRIMARY KEY (id),
  CONSTRAINT "commercial_details_service_request_id_key" UNIQUE (service_request_id),
  CONSTRAINT "commercial_type_check" CHECK ((commercial_type = ANY (ARRAY['local'::text, 'oficina'::text, 'bodega'::text, 'otro'::text])))
);

ALTER TABLE "public"."commercial_details"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."customer_tracking_tokens" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "token_hash"         text                     NOT NULL,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "expires_at"         timestamp with time zone NOT NULL,
  "revoked_at"         timestamp with time zone,
  CONSTRAINT "customer_tracking_tokens_check" CHECK ((expires_at > created_at)),
  CONSTRAINT "customer_tracking_tokens_pkey" PRIMARY KEY (id),
  CONSTRAINT "customer_tracking_tokens_service_request_id_key" UNIQUE (service_request_id),
  CONSTRAINT "customer_tracking_tokens_token_hash_check" CHECK ((token_hash ~ '^[0-9a-f]{64}$'::text)),
  CONSTRAINT "customer_tracking_tokens_token_hash_key" UNIQUE (token_hash)
);

ALTER TABLE "public"."customer_tracking_tokens"
  ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE "public"."customer_tracking_tokens" FROM "anon", "authenticated";

CREATE TABLE "public"."customers" (
  "id"               uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "first_name"       text                     NOT NULL,
  "last_name"        text                     NOT NULL,
  "email"            text,
  "phone"            text                     NOT NULL,
  "created_at"       timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"       timestamp with time zone NOT NULL DEFAULT now(),
  "phone_normalized" text                     GENERATED ALWAYS AS (regexp_replace(phone, '\D'::text, ''::text, 'g'::text)) STORED,
  CONSTRAINT "customers_email_length" CHECK (((email IS NULL) OR ((char_length(TRIM(BOTH FROM email)) >= 3) AND (char_length(TRIM(BOTH FROM email)) <= 255)))),
  CONSTRAINT "customers_first_name_length" CHECK (((char_length(TRIM(BOTH FROM first_name)) >= 1) AND (char_length(TRIM(BOTH FROM first_name)) <= 100))),
  CONSTRAINT "customers_last_name_length" CHECK (((char_length(TRIM(BOTH FROM last_name)) >= 1) AND (char_length(TRIM(BOTH FROM last_name)) <= 100))),
  CONSTRAINT "customers_phone_length" CHECK (((char_length(TRIM(BOTH FROM phone)) >= 7) AND (char_length(TRIM(BOTH FROM phone)) <= 30))),
  CONSTRAINT "customers_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."customers"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."domestic_details" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "door_locked"        text,
  "has_available_key"  text,
  "lock_damaged"       text,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "domestic_details_pkey" PRIMARY KEY (id),
  CONSTRAINT "domestic_details_service_request_id_key" UNIQUE (service_request_id),
  CONSTRAINT "domestic_door_locked_check" CHECK (((door_locked IS NULL) OR (door_locked = ANY (ARRAY['si'::text, 'no'::text, 'no_se'::text])))),
  CONSTRAINT "domestic_has_available_key_check" CHECK (((has_available_key IS NULL) OR (has_available_key = ANY (ARRAY['si'::text, 'no'::text])))),
  CONSTRAINT "domestic_lock_damaged_check" CHECK (((lock_damaged IS NULL) OR (lock_damaged = ANY (ARRAY['si'::text, 'no'::text, 'no_se'::text]))))
);

ALTER TABLE "public"."domestic_details"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."locksmith_service_areas" (
  "locksmith_id"    uuid                     NOT NULL,
  "service_area_id" uuid                     NOT NULL,
  "created_at"      timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "locksmith_service_areas_pkey" PRIMARY KEY (locksmith_id, service_area_id)
);

ALTER TABLE "public"."locksmith_service_areas"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."locksmith_service_types" (
  "locksmith_id" uuid                     NOT NULL,
  "service_type" text                     NOT NULL,
  "created_at"   timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "locksmith_service_types_pkey" PRIMARY KEY (locksmith_id, service_type),
  CONSTRAINT "locksmith_service_types_service_type_check" CHECK ((service_type = ANY (ARRAY['domestico'::text, 'automotriz'::text, 'comercial'::text])))
);

ALTER TABLE "public"."locksmith_service_types"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."locksmiths" (
  "id"            uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "user_id"       uuid                     NOT NULL,
  "first_name"    text                     NOT NULL,
  "last_name"     text                     NOT NULL,
  "phone"         text                     NOT NULL,
  "business_name" text,
  "status"        text                     NOT NULL DEFAULT 'active'::text,
  "created_at"    timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"    timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "locksmiths_business_name_length"
    CHECK (((business_name IS NULL) OR ((char_length(TRIM(BOTH FROM business_name)) >= 1) AND (char_length(TRIM(BOTH FROM business_name)) <= 150)))),
  CONSTRAINT "locksmiths_first_name_length" CHECK (((char_length(TRIM(BOTH FROM first_name)) >= 1) AND (char_length(TRIM(BOTH FROM first_name)) <= 100))),
  CONSTRAINT "locksmiths_last_name_length" CHECK (((char_length(TRIM(BOTH FROM last_name)) >= 1) AND (char_length(TRIM(BOTH FROM last_name)) <= 100))),
  CONSTRAINT "locksmiths_phone_length" CHECK (((char_length(TRIM(BOTH FROM phone)) >= 7) AND (char_length(TRIM(BOTH FROM phone)) <= 30))),
  CONSTRAINT "locksmiths_pkey" PRIMARY KEY (id),
  CONSTRAINT "locksmiths_status_check" CHECK ((status = ANY (ARRAY['active'::text, 'inactive'::text, 'suspended'::text]))),
  CONSTRAINT "locksmiths_user_id_key" UNIQUE (user_id)
);

ALTER TABLE "public"."locksmiths"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."service_areas" (
  "id"         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "state"      text                     NOT NULL,
  "city"       text                     NOT NULL,
  "is_active"  boolean                  NOT NULL DEFAULT false,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "service_areas_city_length" CHECK (((char_length(TRIM(BOTH FROM city)) >= 1) AND (char_length(TRIM(BOTH FROM city)) <= 150))),
  CONSTRAINT "service_areas_pkey" PRIMARY KEY (id),
  CONSTRAINT "service_areas_state_length" CHECK (((char_length(TRIM(BOTH FROM state)) >= 1) AND (char_length(TRIM(BOTH FROM state)) <= 100))),
  CONSTRAINT "service_areas_unique_location" UNIQUE (state, city)
);

ALTER TABLE "public"."service_areas"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."service_assignments" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "locksmith_id"       uuid                     NOT NULL,
  "status"             text                     NOT NULL DEFAULT 'assigned'::text,
  "accepted_at"        timestamp with time zone NOT NULL DEFAULT now(),
  "completed_at"       timestamp with time zone,
  "cancelled_at"       timestamp with time zone,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "service_assignments_pkey" PRIMARY KEY (id),
  CONSTRAINT "service_assignments_status_check" CHECK ((status = ANY (ARRAY['assigned'::text, 'in_progress'::text, 'completed'::text, 'cancelled'::text])))
);

ALTER TABLE "public"."service_assignments"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."service_photos" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "storage_path"       text                     NOT NULL,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "service_photos_pkey" PRIMARY KEY (id),
  CONSTRAINT "service_photos_storage_path_length" CHECK (((char_length(TRIM(BOTH FROM storage_path)) >= 1) AND (char_length(TRIM(BOTH FROM storage_path)) <= 500)))
);

ALTER TABLE "public"."service_photos"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."service_request_issues" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "category"           text                     NOT NULL,
  "details"            text                     NOT NULL,
  "status"             text                     NOT NULL DEFAULT 'open'::text,
  "reported_at"        timestamp with time zone NOT NULL DEFAULT now(),
  "resolved_at"        timestamp with time zone,
  "resolution_notes"   text,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "reviewed_by"        uuid,
  "review_started_at"  timestamp with time zone,
  "resolved_by"        uuid,
  "resolution_action"  text,
  CONSTRAINT "service_request_issues_category_check"
    CHECK ((category = ANY (ARRAY['incomplete_work'::text, 'issue_persists'::text, 'damage'::text, 'price_disagreement'::text, 'other'::text]))),
  CONSTRAINT "service_request_issues_details_check" CHECK (((char_length(btrim(details)) >= 10) AND (char_length(btrim(details)) <= 2000))),
  CONSTRAINT "service_request_issues_pkey" PRIMARY KEY (id),
  CONSTRAINT "service_request_issues_resolution_action_check"
    CHECK (((resolution_action IS NULL) OR (resolution_action = ANY (ARRAY['complete_service'::text, 'reopen_service'::text, 'return_to_confirmation'::text, 'dismiss'::text])))),
  CONSTRAINT "service_request_issues_status_check" CHECK ((status = ANY (ARRAY['open'::text, 'in_review'::text, 'resolved'::text, 'dismissed'::text])))
);

ALTER TABLE "public"."service_request_issues"
  ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE "public"."service_request_issues" FROM "anon", "authenticated";

CREATE TABLE "public"."service_requests" (
  "id"                    uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"           uuid                     NOT NULL,
  "service_type"          text                     NOT NULL,
  "service_needed"        text                     NOT NULL,
  "wants_additional_key"  boolean                  NOT NULL DEFAULT false,
  "urgency"               text                     NOT NULL DEFAULT 'ahora'::text,
  "schedule_date"         timestamp with time zone,
  "description"           text                     NOT NULL,
  "legal_consent"         boolean                  NOT NULL DEFAULT false,
  "status"                text                     NOT NULL DEFAULT 'pending'::text,
  "created_at"            timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"            timestamp with time zone NOT NULL DEFAULT now(),
  "customer_confirmed_at" timestamp with time zone,
  "completion_source"     text,
  CONSTRAINT "service_requests_additional_key_check" CHECK (((wants_additional_key = false) OR (service_needed = 'apertura'::text))),
  CONSTRAINT "service_requests_completion_source_check"
    CHECK (((completion_source IS NULL) OR (completion_source = ANY (ARRAY['customer'::text, 'auto_timeout'::text, 'admin'::text])))),
  CONSTRAINT "service_requests_description_length" CHECK (((char_length(TRIM(BOTH FROM description)) >= 1) AND (char_length(TRIM(BOTH FROM description)) <= 5000))),
  CONSTRAINT "service_requests_legal_consent_check" CHECK ((legal_consent = true)),
  CONSTRAINT "service_requests_pkey" PRIMARY KEY (id),
  CONSTRAINT "service_requests_schedule_check" CHECK ((((urgency = 'programar'::text) AND (schedule_date IS
    NOT NULL)) OR ((urgency <> 'programar'::text) AND (schedule_date IS NULL)))),
  CONSTRAINT "service_requests_service_combination_check"
    CHECK
    ((((service_type = 'automotriz'::text) AND (service_needed = ANY (ARRAY['apertura'::text, 'llave'::text, 'programacion'::text, 'otro'::text]))) OR ((service_type = ANY
    (ARRAY['domestico'::text, 'comercial'::text])) AND (service_needed = ANY (ARRAY['apertura'::text, 'llave'::text, 'cambio'::text, 'reparacion'::text, 'otro'::text]))))),
  CONSTRAINT "service_requests_service_needed_check"
    CHECK ((service_needed = ANY (ARRAY['apertura'::text, 'llave'::text, 'programacion'::text, 'cambio'::text, 'reparacion'::text, 'otro'::text]))),
  CONSTRAINT "service_requests_service_type_check" CHECK ((service_type = ANY (ARRAY['automotriz'::text, 'domestico'::text, 'comercial'::text]))),
  CONSTRAINT "service_requests_status_check"
    CHECK
    ((status = ANY (ARRAY['pending'::text, 'notified'::text, 'accepted'::text, 'assigned'::text, 'in_progress'::text, 'awaiting_customer_confirmation'::text, 'completed'::text,
    'cancelled'::text, 'disputed'::text]))),
  CONSTRAINT "service_requests_urgency_check" CHECK ((urgency = ANY (ARRAY['ahora'::text, 'hoy'::text, 'programar'::text])))
);

ALTER TABLE "public"."service_requests"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."vehicle_details" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "service_request_id" uuid                     NOT NULL,
  "brand"              text                     NOT NULL,
  "model"              text                     NOT NULL,
  "year"               integer                  NOT NULL,
  "has_key"            text                     NOT NULL,
  "vehicle_status"     text,
  "key_type"           text,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "vehicle_brand_length" CHECK (((char_length(TRIM(BOTH FROM brand)) >= 1) AND (char_length(TRIM(BOTH FROM brand)) <= 100))),
  CONSTRAINT "vehicle_details_pkey" PRIMARY KEY (id),
  CONSTRAINT "vehicle_details_service_request_id_key" UNIQUE (service_request_id),
  CONSTRAINT "vehicle_has_key_check" CHECK ((has_key = ANY (ARRAY['si'::text, 'no'::text, 'danada'::text, 'dentro'::text]))),
  CONSTRAINT "vehicle_key_type_check" CHECK (((key_type IS NULL) OR (key_type = ANY (ARRAY['tradicional'::text, 'presencia'::text])))),
  CONSTRAINT "vehicle_model_length" CHECK (((char_length(TRIM(BOTH FROM model)) >= 1) AND (char_length(TRIM(BOTH FROM model)) <= 100))),
  CONSTRAINT "vehicle_status_check" CHECK (((vehicle_status IS NULL) OR (vehicle_status = ANY (ARRAY['abierto'::text, 'cerrado'::text, 'no_aplica'::text])))),
  CONSTRAINT "vehicle_year_check" CHECK (((year >= 1950) AND (year <= 2035)))
);

ALTER TABLE "public"."vehicle_details"
  ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.accept_service_request (
  p_request_id uuid
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_locksmith_id uuid;
  v_request public.service_requests%rowtype;
  v_assignment_id uuid;
begin
  if v_user_id is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;

  select l.id
  into v_locksmith_id
  from public.locksmiths l
  where l.user_id = v_user_id
    and l.status = 'active'
  limit 1;

  if v_locksmith_id is null then
    raise exception 'LOCKSMITH_NOT_ACTIVE' using errcode = '42501';
  end if;

  -- Bloqueamos la solicitud para que solo un cerrajero pueda ganarla.
  select *
  into v_request
  from public.service_requests sr
  where sr.id = p_request_id
  for update;

  if not found then
    raise exception 'REQUEST_NOT_FOUND' using errcode = 'P0002';
  end if;

  if v_request.status not in ('pending', 'notified') then
    raise exception 'REQUEST_ALREADY_TAKEN' using errcode = 'P0001';
  end if;

  -- Un cerrajero ocupado no puede aceptar otro trabajo.
  if exists (
    select 1
    from public.service_assignments sa
    where sa.locksmith_id = v_locksmith_id
      and sa.status in ('assigned', 'in_progress')
  ) then
    raise exception 'LOCKSMITH_HAS_ACTIVE_JOB' using errcode = 'P0001';
  end if;

  -- La rama debe seguir coincidiendo.
  if not exists (
    select 1
    from public.locksmith_service_types lst
    where lst.locksmith_id = v_locksmith_id
      and lst.service_type = v_request.service_type
  ) then
    raise exception 'SERVICE_TYPE_NOT_ALLOWED' using errcode = '42501';
  end if;

  -- La zona debe seguir coincidiendo.
  if not exists (
    select 1
    from public.addresses a
    join public.locksmith_service_areas lsa
      on lsa.locksmith_id = v_locksmith_id
    join public.service_areas sa
      on sa.id = lsa.service_area_id
    where a.service_request_id = v_request.id
      and sa.is_active = true
      and lower(trim(sa.state)) = lower(trim(a.state))
      and (
        (
          lower(trim(sa.state)) = 'ciudad de méxico'
          and lower(trim(sa.city)) = 'ciudad de méxico'
        )
        or
        (
          lower(trim(sa.state)) <> 'ciudad de méxico'
          and lower(trim(sa.city)) = lower(trim(a.municipality))
        )
      )
  ) then
    raise exception 'SERVICE_AREA_NOT_ALLOWED' using errcode = '42501';
  end if;

  insert into public.service_assignments (
    service_request_id,
    locksmith_id,
    status,
    accepted_at
  )
  values (
    v_request.id,
    v_locksmith_id,
    'assigned',
    now()
  )
  returning id into v_assignment_id;

  update public.service_requests
  set
    status = 'assigned',
    updated_at = now()
  where id = v_request.id;

  return jsonb_build_object(
    'success', true,
    'assignment_id', v_assignment_id,
    'service_request_id', v_request.id,
    'status', 'assigned'
  );

exception
  when unique_violation then
    raise exception 'LOCKSMITH_HAS_ACTIVE_JOB_OR_REQUEST_ALREADY_TAKEN' using errcode = 'P0001';
end;
$function$;

REVOKE ALL ON FUNCTION "public"."accept_service_request"(uuid) FROM PUBLIC, "anon", "service_role";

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
$function$;

REVOKE ALL ON FUNCTION "public"."admin_manage_service_request_issue"(uuid, uuid, text, text, text) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.auto_complete_stale_requests (
  p_hours integer DEFAULT 24
)
  RETURNS integer
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
declare
  v_updated integer;
begin
  if p_hours <= 0 then
    raise exception 'INVALID_HOURS' using errcode = '22023';
  end if;

  update public.service_requests sr
  set
    status = 'completed',
    updated_at = now()
  where sr.status = 'awaiting_customer_confirmation'
    and exists (
      select 1
      from public.service_assignments sa
      where sa.service_request_id = sr.id
        and sa.status = 'completed'
        and sa.completed_at is not null
        and sa.completed_at <= now() - make_interval(hours => p_hours)
    );

  get diagnostics v_updated = row_count;
  return v_updated;
end;
$function$;

REVOKE ALL ON FUNCTION "public"."auto_complete_stale_requests"(integer) FROM PUBLIC, "anon", "authenticated", "service_role";

CREATE OR REPLACE FUNCTION public.confirm_customer_tracking_by_hash (
  p_token_hash text
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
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
$function$;

REVOKE ALL ON FUNCTION "public"."confirm_customer_tracking_by_hash"(text) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.create_service_request (
  p_customer   jsonb,
  p_service    jsonb,
  p_vehicle    jsonb DEFAULT NULL::jsonb,
  p_domestic   jsonb DEFAULT NULL::jsonb,
  p_commercial jsonb DEFAULT NULL::jsonb,
  p_address    jsonb DEFAULT NULL::jsonb
)
  RETURNS jsonb
  LANGUAGE plpgsql
  AS $function$
declare
  v_customer_id uuid;
  v_request_id uuid;
  v_service_type text;
  v_service_needed text;
  v_urgency text;
begin

  ----------------------------------------------------------------
  -- 1. Datos básicos del servicio
  ----------------------------------------------------------------

  v_service_type := trim(p_service->>'serviceType');
  v_service_needed := trim(p_service->>'serviceNeeded');
  v_urgency := coalesce(trim(p_service->>'urgency'), 'ahora');

  if v_service_type is null or v_service_type = '' then
    raise exception 'serviceType es obligatorio';
  end if;

  if v_service_needed is null or v_service_needed = '' then
    raise exception 'serviceNeeded es obligatorio';
  end if;


  ----------------------------------------------------------------
  -- 2. Crear o actualizar cliente por teléfono
  ----------------------------------------------------------------

  select id
  into v_customer_id
  from public.customers
  where phone_normalized =
        regexp_replace(trim(p_customer->>'phone'), '\D', '', 'g')
  limit 1;

  if v_customer_id is null then

    insert into public.customers (
      first_name,
      last_name,
      email,
      phone
    )
    values (
      trim(p_customer->>'firstName'),
      trim(p_customer->>'lastName'),
      nullif(trim(p_customer->>'email'), ''),
      trim(p_customer->>'phone')
    )
    returning id into v_customer_id;

  else

    update public.customers
    set
      first_name = trim(p_customer->>'firstName'),
      last_name = trim(p_customer->>'lastName'),
      email = nullif(trim(p_customer->>'email'), ''),
      phone = trim(p_customer->>'phone'),
      updated_at = now()
    where id = v_customer_id;

  end if;


  ----------------------------------------------------------------
  -- 3. Crear solicitud principal
  ----------------------------------------------------------------

  insert into public.service_requests (
    customer_id,
    service_type,
    service_needed,
    wants_additional_key,
    urgency,
    schedule_date,
    description,
    legal_consent,
    status
  )
  values (
    v_customer_id,
    v_service_type,
    v_service_needed,
    coalesce((p_service->>'wantsAdditionalKey')::boolean, false),
    v_urgency,
    case
      when nullif(trim(p_service->>'scheduleDate'), '') is null
        then null
      else (p_service->>'scheduleDate')::timestamptz
    end,
    trim(p_service->>'description'),
    true,
    'pending'
  )
  returning id into v_request_id;


  ----------------------------------------------------------------
  -- 4. Detalles automotrices
  ----------------------------------------------------------------

  if v_service_type = 'automotriz' then

    if p_vehicle is null then
      raise exception 'Los datos del vehículo son obligatorios para una solicitud automotriz';
    end if;

    insert into public.vehicle_details (
      service_request_id,
      brand,
      model,
      year,
      has_key,
      vehicle_status,
      key_type
    )
    values (
      v_request_id,
      trim(p_vehicle->>'vehicleBrand'),
      trim(p_vehicle->>'vehicleModel'),
      (p_vehicle->>'vehicleYear')::integer,
      trim(p_vehicle->>'hasKey'),

      case
        when v_service_needed = 'apertura'
          then 'cerrado'
        else nullif(trim(p_vehicle->>'vehicleStatus'), '')
      end,

      nullif(trim(p_vehicle->>'keyType'), '')
    );

  end if;


  ----------------------------------------------------------------
  -- 5. Detalles domésticos
  ----------------------------------------------------------------

  if v_service_type = 'domestico' then

    if p_domestic is null then
      raise exception 'Los datos domésticos son obligatorios para una solicitud doméstica';
    end if;

    insert into public.domestic_details (
      service_request_id,
      door_locked,
      has_available_key,
      lock_damaged
    )
    values (
      v_request_id,
      nullif(trim(p_domestic->>'doorLocked'), ''),
      nullif(trim(p_domestic->>'hasAvailableKey'), ''),
      nullif(trim(p_domestic->>'lockDamaged'), '')
    );

  end if;


  ----------------------------------------------------------------
  -- 6. Detalles comerciales
  ----------------------------------------------------------------

  if v_service_type = 'comercial' then

    if p_commercial is null then
      raise exception 'Los datos comerciales son obligatorios para una solicitud comercial';
    end if;

    insert into public.commercial_details (
      service_request_id,
      commercial_type
    )
    values (
      v_request_id,
      trim(p_commercial->>'commercialType')
    );

  end if;


  ----------------------------------------------------------------
  -- 7. Dirección
  ----------------------------------------------------------------

  if p_address is null then
    raise exception 'La dirección es obligatoria';
  end if;

  insert into public.addresses (
    service_request_id,
    cp,
    state,
    municipality,
    neighborhood,
    street_number,
    references_text
  )
  values (
    v_request_id,
    trim(p_address->>'cp'),
    trim(p_address->>'estado'),
    trim(p_address->>'alcaldia'),
    trim(p_address->>'colonia'),
    trim(p_address->>'calleNumero'),
    trim(p_address->>'referencias')
  );


  ----------------------------------------------------------------
  -- 8. Resultado
  ----------------------------------------------------------------

  return jsonb_build_object(
    'success', true,
    'customer_id', v_customer_id,
    'service_request_id', v_request_id
  );

end;
$function$;

REVOKE ALL ON FUNCTION "public"."create_service_request"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.create_service_request_with_tracking (
  p_customer   jsonb,
  p_service    jsonb,
  p_vehicle    jsonb,
  p_domestic   jsonb,
  p_commercial jsonb,
  p_address    jsonb,
  p_token_hash text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SET search_path TO ''
  AS $function$
declare
  v_request jsonb;
  v_request_id uuid;
begin
  if p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'TRACKING_TOKEN_HASH_INVALID' using errcode = '22023';
  end if;

  v_request := public.create_service_request(
    p_customer,
    p_service,
    p_vehicle,
    p_domestic,
    p_commercial,
    p_address
  );

  v_request_id := nullif(v_request ->> 'service_request_id', '')::uuid;
  if v_request_id is null then
    raise exception 'SERVICE_REQUEST_ID_MISSING' using errcode = 'P0001';
  end if;

  insert into public.customer_tracking_tokens (
    service_request_id,
    token_hash,
    expires_at
  ) values (
    v_request_id,
    p_token_hash,
    now() + interval '30 days'
  );

  return v_request;
end;
$function$;

REVOKE ALL ON FUNCTION "public"."create_service_request_with_tracking"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb, text) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.get_customer_tracking_request_by_hash (
  p_token_hash text
)
  RETURNS TABLE (
    status                  text,
    service_type            text,
    service_needed          text,
    state                   text,
    municipality            text,
    vehicle_brand           text,
    vehicle_model           text,
    vehicle_year            integer,
    key_type                text,
    locksmith_first_name    text,
    locksmith_last_name     text,
    locksmith_business_name text
  )
  LANGUAGE sql
  STABLE
  SET search_path TO ''
  AS $function$
  select
    sr.status,
    sr.service_type,
    sr.service_needed,
    a.state,
    a.municipality,
    vd.brand,
    vd.model,
    vd.year,
    vd.key_type,
    l.first_name,
    l.last_name,
    l.business_name
  from public.customer_tracking_tokens ct
  join public.service_requests sr
    on sr.id = ct.service_request_id
  join public.addresses a
    on a.service_request_id = sr.id
  left join public.vehicle_details vd
    on vd.service_request_id = sr.id
  left join lateral (
    select sa2.locksmith_id
    from public.service_assignments sa2
    where sa2.service_request_id = sr.id
      and sa2.status in ('assigned', 'in_progress', 'completed')
    order by sa2.accepted_at desc nulls last, sa2.created_at desc
    limit 1
  ) sa on true
  left join public.locksmiths l
    on l.id = sa.locksmith_id
  where ct.token_hash = p_token_hash
    and ct.revoked_at is null
    and ct.expires_at > now()
    and p_token_hash ~ '^[0-9a-f]{64}$'
  limit 1;
$function$;

REVOKE ALL ON FUNCTION "public"."get_customer_tracking_request_by_hash"(text) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.get_my_assigned_request (
  p_request_id uuid
)
  RETURNS TABLE (
    service_request_id         uuid,
    assignment_id              uuid,
    assignment_status          text,
    service_type               text,
    service_needed             text,
    wants_additional_key       boolean,
    urgency                    text,
    schedule_date              timestamp with time zone,
    description                text,
    request_status             text,
    request_created_at         timestamp with time zone,
    first_name                 text,
    last_name                  text,
    email                      text,
    phone                      text,
    cp                         text,
    state                      text,
    municipality               text,
    neighborhood               text,
    street_number              text,
    references_text            text,
    vehicle_brand              text,
    vehicle_model              text,
    vehicle_year               integer,
    vehicle_has_key            text,
    vehicle_status             text,
    key_type                   text,
    domestic_door_locked       text,
    domestic_has_available_key text,
    domestic_lock_damaged      text,
    commercial_type            text,
    photo_count                bigint
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
  select
    sr.id, sa.id, sa.status,
    sr.service_type, sr.service_needed, sr.wants_additional_key, sr.urgency, sr.schedule_date,
    sr.description, sr.status, sr.created_at,
    c.first_name, c.last_name, c.email, c.phone,
    a.cp, a.state, a.municipality, a.neighborhood, a.street_number, a.references_text,
    vd.brand, vd.model, vd.year, vd.has_key, vd.vehicle_status, vd.key_type,
    dd.door_locked, dd.has_available_key, dd.lock_damaged,
    cd.commercial_type,
    (select count(*) from public.service_photos sp where sp.service_request_id=sr.id)
  from public.service_assignments sa
  join public.service_requests sr on sr.id=sa.service_request_id
  join public.customers c on c.id=sr.customer_id
  join public.addresses a on a.service_request_id=sr.id
  left join public.vehicle_details vd on vd.service_request_id=sr.id
  left join public.domestic_details dd on dd.service_request_id=sr.id
  left join public.commercial_details cd on cd.service_request_id=sr.id
  where sa.service_request_id=p_request_id
    and sa.locksmith_id=(select l.id from public.locksmiths l where l.user_id=(select auth.uid()) and l.status='active' limit 1)
    and sa.status in ('assigned','in_progress','completed')
  limit 1;
$function$;

REVOKE ALL ON FUNCTION "public"."get_my_assigned_request"(uuid) FROM PUBLIC, "anon", "service_role";

CREATE OR REPLACE FUNCTION public.get_my_assigned_requests()
  RETURNS TABLE (
    service_request_id         uuid,
    assignment_id              uuid,
    assignment_status          text,
    assigned_at                timestamp with time zone,
    completed_at               timestamp with time zone,
    cancelled_at               timestamp with time zone,
    service_type               text,
    service_needed             text,
    wants_additional_key       boolean,
    urgency                    text,
    schedule_date              timestamp with time zone,
    description                text,
    request_status             text,
    request_created_at         timestamp with time zone,
    first_name                 text,
    last_name                  text,
    email                      text,
    phone                      text,
    cp                         text,
    state                      text,
    municipality               text,
    neighborhood               text,
    street_number              text,
    references_text            text,
    vehicle_brand              text,
    vehicle_model              text,
    vehicle_year               integer,
    vehicle_has_key            text,
    vehicle_status             text,
    key_type                   text,
    domestic_door_locked       text,
    domestic_has_available_key text,
    domestic_lock_damaged      text,
    commercial_type            text,
    photo_count                bigint
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
  select
    sr.id as service_request_id,
    sa.id as assignment_id,
    sa.status as assignment_status,
    sa.accepted_at as assigned_at,
    sa.completed_at,
    sa.cancelled_at,

    sr.service_type,
    sr.service_needed,
    sr.wants_additional_key,
    sr.urgency,
    sr.schedule_date,
    sr.description,
    sr.status as request_status,
    sr.created_at as request_created_at,

    c.first_name,
    c.last_name,
    c.email,
    c.phone,

    a.cp,
    a.state,
    a.municipality,
    a.neighborhood,
    a.street_number,
    a.references_text,

    vd.brand,
    vd.model,
    vd.year,
    vd.has_key,
    vd.vehicle_status,
    vd.key_type,

    dd.door_locked,
    dd.has_available_key,
    dd.lock_damaged,

    cd.commercial_type,

    (
      select count(*)
      from public.service_photos sp
      where sp.service_request_id = sr.id
    ) as photo_count

  from public.service_assignments sa
  join public.service_requests sr
    on sr.id = sa.service_request_id
  join public.locksmiths l
    on l.id = sa.locksmith_id
  join public.customers c
    on c.id = sr.customer_id
  join public.addresses a
    on a.service_request_id = sr.id
  left join public.vehicle_details vd
    on vd.service_request_id = sr.id
  left join public.domestic_details dd
    on dd.service_request_id = sr.id
  left join public.commercial_details cd
    on cd.service_request_id = sr.id

  where l.user_id = (select auth.uid())

  order by
    case sa.status
      when 'assigned' then 1
      when 'in_progress' then 2
      when 'completed' then 3
      when 'cancelled' then 4
      else 5
    end,
    sa.accepted_at desc;
$function$;

REVOKE ALL ON FUNCTION "public"."get_my_assigned_requests"() FROM PUBLIC, "anon", "service_role";

CREATE OR REPLACE FUNCTION public.get_my_matching_requests()
  RETURNS TABLE (
    service_request_id         uuid,
    created_at                 timestamp with time zone,
    service_type               text,
    service_needed             text,
    wants_additional_key       boolean,
    urgency                    text,
    schedule_date              timestamp with time zone,
    description                text,
    status                     text,
    state                      text,
    municipality               text,
    vehicle_brand              text,
    vehicle_model              text,
    vehicle_year               integer,
    vehicle_has_key            text,
    vehicle_status             text,
    key_type                   text,
    domestic_door_locked       text,
    domestic_has_available_key text,
    domestic_lock_damaged      text,
    commercial_type            text,
    photo_count                bigint
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
  select
    sr.id as service_request_id,
    sr.created_at,
    sr.service_type,
    sr.service_needed,
    sr.wants_additional_key,
    sr.urgency,
    sr.schedule_date,
    sr.description,
    sr.status,
    a.state,
    a.municipality,
    vd.brand as vehicle_brand,
    vd.model as vehicle_model,
    vd.year as vehicle_year,
    vd.has_key as vehicle_has_key,
    vd.vehicle_status,
    vd.key_type,
    dd.door_locked as domestic_door_locked,
    dd.has_available_key as domestic_has_available_key,
    dd.lock_damaged as domestic_lock_damaged,
    cd.commercial_type,
    (
      select count(*)
      from public.service_photos sp
      where sp.service_request_id = sr.id
    ) as photo_count
  from public.service_requests sr
  inner join public.addresses a on a.service_request_id = sr.id
  inner join public.locksmiths l
    on l.user_id = (select auth.uid())
   and l.status = 'active'
  left join public.vehicle_details vd on vd.service_request_id = sr.id
  left join public.domestic_details dd on dd.service_request_id = sr.id
  left join public.commercial_details cd on cd.service_request_id = sr.id
  where sr.status in ('pending', 'notified')
    and exists (
      select 1
      from public.locksmith_service_types lst
      where lst.locksmith_id = l.id
        and lst.service_type = sr.service_type
    )
    and exists (
      select 1
      from public.locksmith_service_areas lsa
      inner join public.service_areas sa on sa.id = lsa.service_area_id
      where lsa.locksmith_id = l.id
        and sa.is_active = true
        and public.normalize_state(sa.state) = public.normalize_state(a.state)
        and (
          (
            public.normalize_state(sa.state) = 'Ciudad de México'
            and lower(trim(sa.city)) = 'ciudad de méxico'
          )
          or (
            public.normalize_state(sa.state) <> 'Ciudad de México'
            and lower(trim(sa.city)) = lower(trim(a.municipality))
          )
        )
    )
  order by
    case sr.urgency
      when 'ahora' then 1
      when 'hoy' then 2
      when 'programar' then 3
      else 4
    end,
    sr.created_at desc;
$function$;

REVOKE ALL ON FUNCTION "public"."get_my_matching_requests"() FROM PUBLIC, "anon", "service_role";

CREATE OR REPLACE FUNCTION public.normalize_state (
  s text
)
  RETURNS text
  LANGUAGE sql
  IMMUTABLE
  AS $function$
  select case
    when lower(trim(s)) in (
      'distrito federal',
      'df',
      'cdmx',
      'ciudad de mexico',
      'ciudad de méxico'
    ) then 'Ciudad de México'
    else trim(s)
  end
$function$;

REVOKE ALL ON FUNCTION "public"."normalize_state"(text) FROM "anon", "authenticated", "service_role";

CREATE OR REPLACE FUNCTION public.report_customer_tracking_problem_by_hash (
  p_token_hash text,
  p_category   text,
  p_details    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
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
$function$;

REVOKE ALL ON FUNCTION "public"."report_customer_tracking_problem_by_hash"(text, text, text) FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.rls_auto_enable()
  RETURNS event_trigger
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'pg_catalog'
  AS $function$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$;

REVOKE ALL ON FUNCTION "public"."rls_auto_enable"() FROM "anon", "authenticated", "service_role";

CREATE OR REPLACE FUNCTION public.set_updated_at()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$;

REVOKE ALL ON FUNCTION "public"."set_updated_at"() FROM "anon", "authenticated", "service_role";

CREATE OR REPLACE FUNCTION public.update_my_assignment_status (
  p_request_id uuid,
  p_action     text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_locksmith_id uuid;
  v_assignment public.service_assignments%rowtype;
  v_request public.service_requests%rowtype;
  v_new_assignment_status text;
  v_new_request_status text;
begin
  if v_user_id is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;

  if p_action not in ('in_progress', 'completed', 'cancelled') then
    raise exception 'INVALID_ACTION' using errcode = '22023';
  end if;

  select l.id
  into v_locksmith_id
  from public.locksmiths l
  where l.user_id = v_user_id
    and l.status = 'active'
  limit 1;

  if v_locksmith_id is null then
    raise exception 'LOCKSMITH_NOT_ACTIVE' using errcode = '42501';
  end if;

  -- Bloqueamos la solicitud para evitar cambios simultáneos.
  select *
  into v_request
  from public.service_requests sr
  where sr.id = p_request_id
  for update;

  if not found then
    raise exception 'REQUEST_NOT_FOUND' using errcode = 'P0002';
  end if;

  -- Solo buscamos la asignación ACTIVA más reciente de este cerrajero.
  -- Esto permite conservar historial después de cancelaciones.
  select *
  into v_assignment
  from public.service_assignments sa
  where sa.service_request_id = p_request_id
    and sa.locksmith_id = v_locksmith_id
    and sa.status in ('assigned', 'in_progress')
  order by sa.created_at desc
  limit 1
  for update;

  if not found then
    raise exception 'ASSIGNMENT_NOT_FOUND' using errcode = 'P0002';
  end if;

  -- =======================================================
  -- assigned -> in_progress
  -- =======================================================
  if p_action = 'in_progress' then
    if v_assignment.status <> 'assigned'
       or v_request.status <> 'assigned' then
      raise exception 'INVALID_STATE_TRANSITION' using errcode = 'P0001';
    end if;

    v_new_assignment_status := 'in_progress';
    v_new_request_status := 'in_progress';

    update public.service_assignments
    set status = v_new_assignment_status
    where id = v_assignment.id;

  -- =======================================================
  -- in_progress -> awaiting_customer_confirmation
  -- =======================================================
  elsif p_action = 'completed' then
    if v_assignment.status <> 'in_progress'
       or v_request.status <> 'in_progress' then
      raise exception 'INVALID_STATE_TRANSITION' using errcode = 'P0001';
    end if;

    v_new_assignment_status := 'completed';
    v_new_request_status := 'awaiting_customer_confirmation';

    update public.service_assignments
    set
      status = v_new_assignment_status,
      completed_at = coalesce(completed_at, now())
    where id = v_assignment.id;

  -- =======================================================
  -- assigned/in_progress -> cancelled
  -- =======================================================
  else
    if v_assignment.status not in ('assigned', 'in_progress')
       or v_request.status not in ('assigned', 'in_progress') then
      raise exception 'INVALID_STATE_TRANSITION' using errcode = 'P0001';
    end if;

    v_new_assignment_status := 'cancelled';
    -- La solicitud vuelve exactamente al estado que ya utiliza
    -- get_my_matching_requests(). No existe un estado intermedio.
    v_new_request_status := 'pending';

    update public.service_assignments
    set
      status = v_new_assignment_status,
      cancelled_at = coalesce(cancelled_at, now())
    where id = v_assignment.id;
  end if;

  update public.service_requests
  set
    status = v_new_request_status,
    updated_at = now()
  where id = v_request.id;

  return jsonb_build_object(
    'success', true,
    'assignment_id', v_assignment.id,
    'service_request_id', v_request.id,
    'assignment_status', v_new_assignment_status,
    'request_status', v_new_request_status
  );
end;
$function$;

REVOKE ALL ON FUNCTION "public"."update_my_assignment_status"(uuid, text) FROM PUBLIC, "anon", "service_role";

ALTER TABLE "public"."locksmith_service_areas"
  ADD CONSTRAINT "locksmith_service_areas_locksmith_id_fkey" FOREIGN KEY (locksmith_id) REFERENCES public.locksmiths(id) ON DELETE CASCADE;

ALTER TABLE "public"."locksmith_service_types"
  ADD CONSTRAINT "locksmith_service_types_locksmith_id_fkey" FOREIGN KEY (locksmith_id) REFERENCES public.locksmiths(id) ON DELETE CASCADE;

ALTER TABLE "public"."locksmiths"
  ADD CONSTRAINT "locksmiths_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."locksmith_service_areas"
  ADD CONSTRAINT "locksmith_service_areas_service_area_id_fkey" FOREIGN KEY (service_area_id) REFERENCES public.service_areas(id) ON DELETE CASCADE;

ALTER TABLE "public"."service_assignments"
  ADD CONSTRAINT "service_assignments_locksmith_id_fkey" FOREIGN KEY (locksmith_id) REFERENCES public.locksmiths(id) ON DELETE CASCADE;

ALTER TABLE "public"."service_request_issues"
  ADD CONSTRAINT "service_request_issues_resolved_by_fkey" FOREIGN KEY (resolved_by) REFERENCES auth.users(id);

ALTER TABLE "public"."service_request_issues"
  ADD CONSTRAINT "service_request_issues_reviewed_by_fkey" FOREIGN KEY (reviewed_by) REFERENCES auth.users(id);

ALTER TABLE "public"."service_requests"
  ADD CONSTRAINT "service_requests_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.customers(id) ON DELETE RESTRICT;

ALTER TABLE "public"."addresses"
  ADD CONSTRAINT "addresses_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."commercial_details"
  ADD CONSTRAINT "commercial_details_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."customer_tracking_tokens"
  ADD CONSTRAINT "customer_tracking_tokens_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."domestic_details"
  ADD CONSTRAINT "domestic_details_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."service_assignments"
  ADD CONSTRAINT "service_assignments_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."service_photos"
  ADD CONSTRAINT "service_photos_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."service_request_issues"
  ADD CONSTRAINT "service_request_issues_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

ALTER TABLE "public"."vehicle_details"
  ADD CONSTRAINT "vehicle_details_service_request_id_fkey" FOREIGN KEY (service_request_id) REFERENCES public.service_requests(id) ON DELETE CASCADE;

CREATE UNIQUE INDEX customers_phone_normalized_unique ON public.customers USING btree (phone_normalized);

CREATE INDEX idx_addresses_cp ON public.addresses USING btree (cp);

CREATE INDEX idx_locksmith_service_areas_area ON public.locksmith_service_areas USING btree (service_area_id);

CREATE INDEX idx_locksmith_service_types_service_type ON public.locksmith_service_types USING btree (service_type);

CREATE INDEX idx_locksmiths_status ON public.locksmiths USING btree (status);

CREATE INDEX idx_service_areas_state_city ON public.service_areas USING btree (state, city);

CREATE INDEX idx_service_assignments_locksmith ON public.service_assignments USING btree (locksmith_id);

CREATE INDEX idx_service_assignments_status ON public.service_assignments USING btree (status);

CREATE INDEX idx_service_photos_request_id ON public.service_photos USING btree (service_request_id);

CREATE INDEX idx_service_request_issues_status_reported ON public.service_request_issues USING btree (status, reported_at DESC);

CREATE INDEX idx_service_requests_created_at ON public.service_requests USING btree (created_at DESC);

CREATE INDEX idx_service_requests_customer_id ON public.service_requests USING btree (customer_id);

CREATE INDEX idx_service_requests_service_needed ON public.service_requests USING btree (service_needed);

CREATE INDEX idx_service_requests_service_type ON public.service_requests USING btree (service_type);

CREATE INDEX idx_service_requests_status ON public.service_requests USING btree (status);

CREATE INDEX idx_service_requests_urgency ON public.service_requests USING btree (urgency);

CREATE UNIQUE INDEX one_active_job_per_locksmith ON public.service_assignments USING btree (locksmith_id)
  WHERE (status = ANY (ARRAY['assigned'::text, 'in_progress'::text]));

CREATE UNIQUE INDEX service_request_issues_one_active_per_request_idx ON public.service_request_issues USING btree (service_request_id)
  WHERE (status = ANY (ARRAY['open'::text, 'in_review'::text]));

CREATE TRIGGER trg_addresses_updated_at
  BEFORE UPDATE ON public.addresses
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_commercial_details_updated_at
  BEFORE UPDATE ON public.commercial_details
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_customers_updated_at
  BEFORE UPDATE ON public.customers
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_domestic_details_updated_at
  BEFORE UPDATE ON public.domestic_details
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER locksmiths_set_updated_at
  BEFORE UPDATE ON public.locksmiths
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER service_assignments_set_updated_at
  BEFORE UPDATE ON public.service_assignments
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER service_request_issues_set_updated_at
  BEFORE UPDATE ON public.service_request_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_service_requests_updated_at
  BEFORE UPDATE ON public.service_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_vehicle_details_updated_at
  BEFORE UPDATE ON public.vehicle_details
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE POLICY "cerrajero_lee_su_perfil" ON "public"."locksmiths"
  FOR SELECT
  TO "authenticated"
  USING ((user_id = auth.uid()));

CREATE POLICY "locksmiths_can_read_own_profile" ON "public"."locksmiths"
  FOR SELECT
  TO "authenticated"
  USING ((user_id = auth.uid()));

CREATE POLICY "cerrajero crea su asignacion" ON "public"."service_assignments"
  FOR INSERT
  TO "authenticated"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM public.locksmiths l
  WHERE ((l.id = service_assignments.locksmith_id) AND (l.user_id = auth.uid())))));

CREATE POLICY "cerrajero ve sus asignaciones" ON "public"."service_assignments"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.locksmiths l
  WHERE ((l.id = service_assignments.locksmith_id) AND (l.user_id = auth.uid())))));

CREATE POLICY "locksmiths_can_read_own_assignments" ON "public"."service_assignments"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.locksmiths l
  WHERE ((l.id = service_assignments.locksmith_id) AND (l.user_id = auth.uid())))));

CREATE EVENT TRIGGER "ensure_rls"
  ON ddl_command_end
  WHEN TAG IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
  EXECUTE FUNCTION "public"."rls_auto_enable"();

GRANT EXECUTE ON FUNCTION "public"."accept_service_request"(uuid) TO "authenticated";

REVOKE ALL ON FUNCTION "public"."accept_service_request"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."accept_service_request"(uuid) TO "postgres";

REVOKE ALL ON FUNCTION "public"."admin_manage_service_request_issue"(uuid, uuid, text, text, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_manage_service_request_issue"(uuid, uuid, text, text, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_manage_service_request_issue"(uuid, uuid, text, text, text) TO "service_role";

REVOKE ALL ON FUNCTION "public"."auto_complete_stale_requests"(integer) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."auto_complete_stale_requests"(integer) TO "postgres";

REVOKE ALL ON FUNCTION "public"."confirm_customer_tracking_by_hash"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."confirm_customer_tracking_by_hash"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."confirm_customer_tracking_by_hash"(text) TO "service_role";

REVOKE ALL ON FUNCTION "public"."create_service_request"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."create_service_request"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."create_service_request"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) TO "service_role";

REVOKE ALL ON FUNCTION "public"."create_service_request_with_tracking"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."create_service_request_with_tracking"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."create_service_request_with_tracking"(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb, text) TO "service_role";

REVOKE ALL ON FUNCTION "public"."get_customer_tracking_request_by_hash"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_customer_tracking_request_by_hash"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_customer_tracking_request_by_hash"(text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."get_my_assigned_request"(uuid) TO "authenticated";

REVOKE ALL ON FUNCTION "public"."get_my_assigned_request"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_my_assigned_request"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_my_assigned_requests"() TO "authenticated";

REVOKE ALL ON FUNCTION "public"."get_my_assigned_requests"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_my_assigned_requests"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_my_matching_requests"() TO "authenticated";

REVOKE ALL ON FUNCTION "public"."get_my_matching_requests"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_my_matching_requests"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_state"(text) TO PUBLIC;

REVOKE ALL ON FUNCTION "public"."normalize_state"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_state"(text) TO "postgres";

REVOKE ALL ON FUNCTION "public"."report_customer_tracking_problem_by_hash"(text, text, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."report_customer_tracking_problem_by_hash"(text, text, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."report_customer_tracking_problem_by_hash"(text, text, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."rls_auto_enable"() TO PUBLIC;

REVOKE ALL ON FUNCTION "public"."rls_auto_enable"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."rls_auto_enable"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_updated_at"() TO PUBLIC;

REVOKE ALL ON FUNCTION "public"."set_updated_at"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_updated_at"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."update_my_assignment_status"(uuid, text) TO "authenticated";

REVOKE ALL ON FUNCTION "public"."update_my_assignment_status"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."update_my_assignment_status"(uuid, text) TO "postgres";

REVOKE ALL ON SCHEMA "public" FROM "service_role";

GRANT CREATE, USAGE ON SCHEMA "public" TO "service_role";

REVOKE ALL ON TABLE "public"."addresses" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."addresses" TO "anon";

REVOKE ALL ON TABLE "public"."addresses" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."addresses" TO "authenticated";

REVOKE ALL ON TABLE "public"."addresses" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."addresses" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."addresses" TO "service_role";

REVOKE ALL ON TABLE "public"."commercial_details" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."commercial_details" TO "anon";

REVOKE ALL ON TABLE "public"."commercial_details" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."commercial_details" TO "authenticated";

REVOKE ALL ON TABLE "public"."commercial_details" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."commercial_details" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."commercial_details" TO "service_role";

REVOKE ALL ON TABLE "public"."customer_tracking_tokens" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customer_tracking_tokens" TO "postgres";

REVOKE ALL ON TABLE "public"."customer_tracking_tokens" FROM "service_role";

GRANT INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."customer_tracking_tokens" TO "service_role";

REVOKE ALL ON TABLE "public"."customers" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."customers" TO "anon";

REVOKE ALL ON TABLE "public"."customers" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."customers" TO "authenticated";

REVOKE ALL ON TABLE "public"."customers" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customers" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customers" TO "service_role";

REVOKE ALL ON TABLE "public"."domestic_details" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."domestic_details" TO "anon";

REVOKE ALL ON TABLE "public"."domestic_details" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."domestic_details" TO "authenticated";

REVOKE ALL ON TABLE "public"."domestic_details" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."domestic_details" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."domestic_details" TO "service_role";

REVOKE ALL ON TABLE "public"."locksmith_service_areas" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."locksmith_service_areas" TO "anon";

REVOKE ALL ON TABLE "public"."locksmith_service_areas" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."locksmith_service_areas" TO "authenticated";

REVOKE ALL ON TABLE "public"."locksmith_service_areas" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmith_service_areas" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmith_service_areas" TO "service_role";

REVOKE ALL ON TABLE "public"."locksmith_service_types" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."locksmith_service_types" TO "anon";

REVOKE ALL ON TABLE "public"."locksmith_service_types" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."locksmith_service_types" TO "authenticated";

REVOKE ALL ON TABLE "public"."locksmith_service_types" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmith_service_types" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmith_service_types" TO "service_role";

REVOKE ALL ON TABLE "public"."locksmiths" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."locksmiths" TO "anon";

REVOKE ALL ON TABLE "public"."locksmiths" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."locksmiths" TO "authenticated";

REVOKE ALL ON TABLE "public"."locksmiths" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmiths" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."locksmiths" TO "service_role";

REVOKE ALL ON TABLE "public"."service_areas" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."service_areas" TO "anon";

REVOKE ALL ON TABLE "public"."service_areas" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."service_areas" TO "authenticated";

REVOKE ALL ON TABLE "public"."service_areas" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_areas" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_areas" TO "service_role";

REVOKE ALL ON TABLE "public"."service_assignments" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."service_assignments" TO "anon";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_assignments" TO "authenticated";

REVOKE ALL ON TABLE "public"."service_assignments" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_assignments" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_assignments" TO "service_role";

REVOKE ALL ON TABLE "public"."service_photos" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."service_photos" TO "anon";

REVOKE ALL ON TABLE "public"."service_photos" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE "public"."service_photos" TO "authenticated";

REVOKE ALL ON TABLE "public"."service_photos" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_photos" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_photos" TO "service_role";

REVOKE ALL ON TABLE "public"."service_request_issues" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_request_issues" TO "postgres";

REVOKE ALL ON TABLE "public"."service_request_issues" FROM "service_role";

GRANT INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_request_issues" TO "service_role";

REVOKE ALL ON TABLE "public"."service_requests" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."service_requests" TO "anon";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_requests" TO "authenticated";

REVOKE ALL ON TABLE "public"."service_requests" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_requests" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."service_requests" TO "service_role";

REVOKE ALL ON TABLE "public"."vehicle_details" FROM "anon";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."vehicle_details" TO "anon";

REVOKE ALL ON TABLE "public"."vehicle_details" FROM "authenticated";

GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLE "public"."vehicle_details" TO "authenticated";

REVOKE ALL ON TABLE "public"."vehicle_details" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."vehicle_details" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."vehicle_details" TO "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "anon";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "authenticated";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT MAINTAIN, REFERENCES, TRIGGER, TRUNCATE ON TABLES TO "service_role";

