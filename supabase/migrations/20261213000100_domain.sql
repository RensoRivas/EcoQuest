-- DRAFT FOR REVIEW ONLY. Not applied. Requires Supabase PostgreSQL >= 15.
-- Run once, in order, by the database owner after approval and staging tests.
begin;
create schema ecoquest;
create schema ecoquest_private;
revoke all on schema ecoquest, ecoquest_private from public, anon, authenticated, service_role;
alter default privileges in schema ecoquest revoke all on tables from public, anon, authenticated, service_role;
alter default privileges in schema ecoquest revoke execute on functions from public, anon, authenticated, service_role;
alter default privileges in schema ecoquest_private revoke all on tables from public, anon, authenticated, service_role;
alter default privileges in schema ecoquest_private revoke execute on functions from public, anon, authenticated, service_role;
create extension if not exists btree_gist with schema extensions;
-- Resolve GiST default operator classes even if the extension already existed
-- in another schema. This affects DDL parsing only, not RPC search_path.
do $extension_path$
declare extension_schema text;
begin
  select n.nspname into strict extension_schema from pg_catalog.pg_extension e
    join pg_catalog.pg_namespace n on n.oid=e.extnamespace where e.extname='btree_gist';
  perform pg_catalog.set_config('search_path',pg_catalog.format('pg_catalog,%I',extension_schema),true);
end $extension_path$;

create type ecoquest.app_role as enum ('citizen', 'admin');
create type ecoquest.account_status as enum ('active', 'suspended');
create type ecoquest.collection_status as enum ('pending', 'confirmed', 'onTheWay', 'completed', 'cancelled');
create type ecoquest.photo_state as enum ('pending', 'ready', 'retired');
create type ecoquest.entry_kind as enum ('collection_credit', 'redemption_debit', 'legacy_credit', 'legacy_debit');

create table ecoquest.profiles (
  id uuid primary key references auth.users(id) on delete restrict,
  display_name text not null check (display_name ~ '[^[:space:]]' and length(btrim(display_name)) between 1 and 100),
  avatar_photo_id uuid,
  status ecoquest.account_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table ecoquest.user_roles (
  user_id uuid primary key references ecoquest.profiles(id) on delete restrict,
  role ecoquest.app_role not null default 'citizen'
);
create table ecoquest.photo_assets (
  id uuid primary key default gen_random_uuid(),
  bucket_id text not null check (bucket_id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards')),
  object_path text not null,
  uploaded_by uuid not null references ecoquest.profiles(id),
  mime_type text not null check (mime_type in ('image/jpeg','image/png','image/webp')),
  state ecoquest.photo_state not null default 'pending',
  created_at timestamptz not null default now(),
  ready_at timestamptz,
  retired_at timestamptz,
  unique (bucket_id, object_path),
  check (object_path = uploaded_by::text || '/' || id::text || case mime_type
    when 'image/jpeg' then '.jpg' when 'image/png' then '.png' else '.webp' end),
  check ((state = 'pending' and ready_at is null and retired_at is null)
    or (state = 'ready' and ready_at is not null and retired_at is null)
    or (state = 'retired' and retired_at is not null))
);
alter table ecoquest.profiles add constraint profiles_avatar_fk foreign key (avatar_photo_id) references ecoquest.photo_assets(id);
create index profiles_avatar_idx on ecoquest.profiles(avatar_photo_id);
create index photo_uploader_idx on ecoquest.photo_assets(uploaded_by);

-- Atomic materials differ from the combined filters used by Ecopoint today.
create table ecoquest.waste_materials (
  code text primary key check (code in ('plastic','paper','cardboard','glass','metal','organic')),
  name text not null check (name ~ '[^[:space:]]')
);
create table ecoquest.material_groups (
  code text primary key,
  name text not null check (name ~ '[^[:space:]]')
);
create table ecoquest.material_group_members (
  group_code text not null references ecoquest.material_groups(code),
  material_code text not null references ecoquest.waste_materials(code),
  primary key (group_code, material_code)
);
create table ecoquest.collection_materials (
  material_code text primary key references ecoquest.waste_materials(code),
  description text not null check (description ~ '[^[:space:]]'),
  points_per_kg numeric not null check (points_per_kg between 0 and 10000),
  check (material_code in ('plastic','paper','cardboard','glass','metal'))
);
create table ecoquest.collection_recommendations (
  material_code text not null references ecoquest.collection_materials(material_code),
  position integer not null check (position >= 0),
  body text not null check (body ~ '[^[:space:]]'),
  primary key (material_code, position)
);
create table ecoquest.ecopoints (
  id uuid primary key default gen_random_uuid(),
  name text not null check (name ~ '[^[:space:]]'),
  address text not null check (address ~ '[^[:space:]]'),
  latitude numeric not null check (latitude between -90 and 90),
  longitude numeric not null check (longitude between -180 and 180),
  opening_hours text not null check (opening_hours ~ '[^[:space:]]'),
  description text not null check (description ~ '[^[:space:]]'),
  active boolean not null default true,
  demonstrative boolean not null default false,
  revision bigint not null default 0 check (revision >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table ecoquest.ecopoint_acceptance (
  ecopoint_id uuid not null references ecoquest.ecopoints(id) on delete cascade,
  group_code text not null references ecoquest.material_groups(code),
  -- Informational ONLY: this does not create a financial credit.
  informational_points_per_kg numeric check (informational_points_per_kg >= 0 and informational_points_per_kg < 'Infinity'::numeric),
  primary key (ecopoint_id, group_code)
);
create table ecoquest.ecopoint_hours (
  ecopoint_id uuid not null references ecoquest.ecopoints(id) on delete cascade,
  iso_weekday integer not null check (iso_weekday between 1 and 7),
  display_hours text not null,
  primary key (ecopoint_id, iso_weekday)
);
create table ecoquest.ecopoint_recommendations (
  ecopoint_id uuid not null references ecoquest.ecopoints(id) on delete cascade,
  position integer not null check (position >= 0),
  body text not null,
  primary key (ecopoint_id, position)
);
create table ecoquest.ecopoint_photos (
  ecopoint_id uuid not null references ecoquest.ecopoints(id) on delete cascade,
  photo_id uuid not null unique references ecoquest.photo_assets(id),
  position integer not null default 0 check (position >= 0),
  primary key (ecopoint_id, position)
);
create table ecoquest.favorites (
  user_id uuid not null references ecoquest.profiles(id),
  ecopoint_id uuid not null references ecoquest.ecopoints(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, ecopoint_id)
);
create index favorites_ecopoint_idx on ecoquest.favorites(ecopoint_id);

create table ecoquest.guide_education (
  singleton boolean primary key default true check (singleton),
  title text not null check (title ~ '[^[:space:]]'),
  description text not null check (description ~ '[^[:space:]]'),
  revision bigint not null default 0 check (revision >= 0)
);
create table ecoquest.guide_categories (
  material_code text primary key references ecoquest.collection_materials(material_code),
  name text not null check (name ~ '[^[:space:]]'),
  summary text not null check (summary ~ '[^[:space:]]'),
  description text not null check (description ~ '[^[:space:]]'),
  revision bigint not null default 0 check (revision >= 0)
);
create table ecoquest.guide_accepted_waste (
  id uuid primary key default gen_random_uuid(),
  material_code text not null references ecoquest.guide_categories(material_code),
  position integer not null check (position >= 0),
  name text not null check (name ~ '[^[:space:]]'),
  description text not null check (description ~ '[^[:space:]]'),
  classification text not null default '',
  unique (material_code, position)
);
create table ecoquest.guide_warnings (
  id uuid primary key default gen_random_uuid(),
  material_code text not null references ecoquest.guide_categories(material_code),
  position integer not null check (position >= 0),
  body text not null check (body ~ '[^[:space:]]'),
  unique (material_code, position)
);

create table ecoquest.collection_sectors (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (name ~ '[^[:space:]]')
);
create table ecoquest.collection_slots (
  id uuid primary key default gen_random_uuid(),
  sector_id uuid not null references ecoquest.collection_sectors(id),
  service_date date not null,
  start_minute integer not null check (start_minute between 0 and 1439),
  end_minute integer not null check (end_minute between 1 and 1440),
  capacity integer not null check (capacity between 0 and 1000),
  enabled boolean not null default true,
  check (start_minute < end_minute),
  unique (sector_id, service_date, start_minute, end_minute),
  exclude using gist (sector_id with =, service_date with =,
    int4range(start_minute, end_minute, '[)') with &&) where (enabled)
);
create index slots_date_idx on ecoquest.collection_slots(service_date, sector_id);
create table ecoquest.collection_requests (
  id uuid primary key default gen_random_uuid(),
  sequence_no bigint generated always as identity unique,
  code text generated always as ('REC-' || lpad(sequence_no::text, greatest(6,length(sequence_no::text)), '0')) stored unique,
  user_id uuid not null references ecoquest.profiles(id),
  material_code text not null references ecoquest.collection_materials(material_code),
  slot_id uuid not null references ecoquest.collection_slots(id),
  operation_id text not null check (operation_id ~ '[^[:space:]]' and length(btrim(operation_id)) between 1 and 200),
  address text not null check (length(btrim(address)) between 5 and 300),
  address_key text generated always as (lower(regexp_replace(btrim(address), '\s+', ' ', 'g'))) stored,
  latitude numeric check (latitude between -90 and 90),
  longitude numeric check (longitude between -180 and 180),
  status ecoquest.collection_status not null default 'pending',
  cancellation_reason text,
  created_at timestamptz not null default now(),
  -- Immutable audit snapshots, intentionally not kept in sync with master data.
  owner_name_snapshot text not null,
  scheduled_date date not null,
  sector_name_snapshot text not null,
  slot_capacity_snapshot integer not null check (slot_capacity_snapshot between 0 and 1000),
  slot_enabled_snapshot boolean not null,
  legacy_code text,
  check ((latitude is null) = (longitude is null)),
  check ((status = 'cancelled' and cancellation_reason is not null and cancellation_reason ~ '[^[:space:]]' and length(btrim(cancellation_reason)) between 1 and 1000)
    or (status <> 'cancelled' and cancellation_reason is null)),
  unique (user_id, operation_id)
);
create unique index no_duplicate_active_request on ecoquest.collection_requests
  (user_id, material_code, address_key, scheduled_date) where (status <> 'cancelled');
create index requests_slot_idx on ecoquest.collection_requests(slot_id, status);
create index requests_owner_history_idx on ecoquest.collection_requests(user_id, created_at desc);
create index requests_admin_filters_idx on ecoquest.collection_requests(status, scheduled_date, material_code);
create table ecoquest.collection_status_events (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references ecoquest.collection_requests(id),
  previous_status ecoquest.collection_status,
  next_status ecoquest.collection_status not null,
  reason text,
  actor_id uuid references ecoquest.profiles(id),
  created_at timestamptz not null default now()
);
create index status_events_request_idx on ecoquest.collection_status_events(request_id, created_at);
create table ecoquest.collection_activities (
  request_id uuid primary key references ecoquest.collection_requests(id),
  weight_kg numeric not null check (weight_kg > 0 and weight_kg <= 10000),
  applied_rate numeric not null check (applied_rate between 0 and 10000),
  awarded_points bigint generated always as (round(weight_kg * applied_rate)::bigint) stored,
  validated_by uuid references ecoquest.profiles(id),
  validated_at timestamptz not null default now(),
  legacy boolean not null default false,
  check (legacy or validated_by is not null)
);

create table ecoquest.gamification_settings (
  singleton boolean primary key default true check (singleton),
  motivation text not null check (motivation ~ '[^[:space:]]'),
  validation_message text not null check (validation_message ~ '[^[:space:]]'),
  revision bigint not null default 0 check (revision >= 0)
);
create table ecoquest.points_steps (
  position integer primary key check (position between 1 and 3),
  title text not null check (title ~ '[^[:space:]]'),
  description text not null check (description ~ '[^[:space:]]')
);
create table ecoquest.gamification_levels (
  id uuid primary key default gen_random_uuid(),
  name text not null check (name ~ '[^[:space:]]'),
  minimum_points bigint not null unique check (minimum_points between 0 and 100000000)
);
create table ecoquest.reward_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (name ~ '[^[:space:]]' and length(btrim(name)) between 1 and 80)
);
create table ecoquest.rewards (
  id uuid primary key default gen_random_uuid(),
  name text not null check (name ~ '[^[:space:]]' and length(btrim(name)) between 1 and 120),
  description text not null check (description ~ '[^[:space:]]' and length(btrim(description)) between 1 and 1000),
  category_id uuid not null references ecoquest.reward_categories(id),
  cost bigint not null check (cost between 1 and 100000000),
  stock integer not null check (stock between 0 and 1000000),
  photo_id uuid not null references ecoquest.photo_assets(id),
  active boolean not null default true,
  demonstrative boolean not null default true,
  revision bigint not null default 0 check (revision >= 0),
  created_at timestamptz not null default now()
);
create index rewards_photo_idx on ecoquest.rewards(photo_id);
create index rewards_category_idx on ecoquest.rewards(category_id);
create table ecoquest.reward_redemptions (
  id uuid primary key default gen_random_uuid(),
  sequence_no bigint generated always as identity unique,
  code text generated always as ('CAN-' || lpad(sequence_no::text, greatest(6,length(sequence_no::text)), '0')) stored unique,
  user_id uuid not null references ecoquest.profiles(id),
  reward_id uuid references ecoquest.rewards(id),
  operation_id text check (operation_id ~ '[^[:space:]]' and length(btrim(operation_id)) between 1 and 200),
  points_spent bigint not null check (points_spent between 1 and 100000000),
  title_snapshot text not null check (title_snapshot ~ '[^[:space:]]'),
  owner_name_snapshot text not null,
  photo_snapshot_id uuid references ecoquest.photo_assets(id),
  created_at timestamptz not null default now(),
  delivered_at timestamptz,
  delivered_by uuid references ecoquest.profiles(id),
  legacy boolean not null default false,
  legacy_code text,
  check (legacy or (reward_id is not null and operation_id is not null and photo_snapshot_id is not null)),
  check ((delivered_at is null and delivered_by is null)
    or (delivered_at is not null and (delivered_by is not null or legacy))),
  check (delivered_at is null or delivered_at >= created_at),
  unique (user_id, operation_id)
);
create index redemptions_history_idx on ecoquest.reward_redemptions(user_id, created_at desc);
create index redemptions_reward_idx on ecoquest.reward_redemptions(reward_id);
create index redemptions_photo_idx on ecoquest.reward_redemptions(photo_snapshot_id);
-- Account rows are lock targets, NOT editable balances. The ledger is the source.
create table ecoquest.point_accounts (
  user_id uuid primary key references ecoquest.profiles(id),
  opened_at timestamptz not null default now()
);
create table ecoquest.point_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references ecoquest.point_accounts(user_id),
  kind ecoquest.entry_kind not null,
  delta bigint not null check (delta between -100000000 and 100000000),
  request_id uuid unique references ecoquest.collection_activities(request_id),
  redemption_id uuid unique references ecoquest.reward_redemptions(id),
  description text not null,
  created_at timestamptz not null default now(),
  check ((kind = 'collection_credit' and delta >= 0 and request_id is not null and redemption_id is null)
    or (kind = 'redemption_debit' and delta < 0 and redemption_id is not null and request_id is null)
    or (kind = 'legacy_credit' and delta > 0 and request_id is null and redemption_id is null)
    or (kind = 'legacy_debit' and delta < 0 and request_id is null and redemption_id is null))
);
create index entries_account_idx on ecoquest.point_entries(user_id, created_at desc);

-- Import provenance is inaccessible from Data API, even for application admins.
create table ecoquest_private.import_batches (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null,
  source_fingerprint text not null check (source_fingerprint ~ '^[0-9a-fA-F]{64}$'),
  reviewed_by text not null,
  created_at timestamptz not null default now(),
  notes text not null default '',
  unique (source_id, source_fingerprint),
  unique (id, source_id)
);
create table ecoquest_private.legacy_id_map (
  source_id uuid not null,
  batch_id uuid not null,
  entity text not null,
  local_id text not null,
  remote_id uuid not null,
  primary key (source_id, entity, local_id),
  foreign key (batch_id,source_id) references ecoquest_private.import_batches(id,source_id)
);
create table ecoquest_private.role_audit (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  previous_role ecoquest.app_role,
  next_role ecoquest.app_role not null,
  database_actor text not null,
  occurred_at timestamptz not null default now()
);

-- Fail closed in the SAME transaction as table creation, regardless of dashboard defaults.
do $rls$
declare t record;
begin
  for t in select schemaname, tablename from pg_catalog.pg_tables
    where schemaname in ('ecoquest','ecoquest_private')
  loop
    execute format('alter table %I.%I enable row level security', t.schemaname, t.tablename);
    execute format('revoke all on table %I.%I from public, anon, authenticated, service_role', t.schemaname, t.tablename);
  end loop;
end $rls$;
revoke all on all sequences in schema ecoquest from public, anon, authenticated, service_role;
commit;
