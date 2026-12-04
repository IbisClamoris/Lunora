-- Lunora Cloud sync foundation
-- Apply only after reviewing the project and enabling authenticated sign-in.
create table if not exists public.sync_records (
  owner_id uuid not null references auth.users(id) on delete cascade,
  entity_type text not null check (length(entity_type) between 1 and 80),
  record_id text not null check (length(record_id) between 1 and 200),
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object'),
  client_updated_at timestamptz not null,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  revision bigint not null default 1 check (revision > 0),
  device_id text,
  primary key (owner_id, entity_type, record_id)
);

create index if not exists sync_records_owner_updated_idx
  on public.sync_records (owner_id, updated_at);

create index if not exists sync_records_owner_entity_updated_idx
  on public.sync_records (owner_id, entity_type, updated_at);

alter table public.sync_records enable row level security;

-- RLS controls which rows a signed-in client can access; SQL grants control
-- which operations the authenticated role may attempt at all.
grant select, insert, update, delete on public.sync_records to authenticated;

drop policy if exists "Users can read their own sync records" on public.sync_records;
create policy "Users can read their own sync records"
  on public.sync_records for select
  to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists "Users can insert their own sync records" on public.sync_records;
create policy "Users can insert their own sync records"
  on public.sync_records for insert
  to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "Users can update their own sync records" on public.sync_records;
create policy "Users can update their own sync records"
  on public.sync_records for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists "Users can delete their own sync records" on public.sync_records;
create policy "Users can delete their own sync records"
  on public.sync_records for delete
  to authenticated
  using (owner_id = (select auth.uid()));

create or replace function public.lunora_sync_records_before_update()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.owner_id <> old.owner_id
     or new.entity_type <> old.entity_type
     or new.record_id <> old.record_id then
    raise exception 'Sync record identity is immutable';
  end if;
  new.updated_at := now();
  new.revision := old.revision + 1;
  return new;
end;
$$;

drop trigger if exists lunora_sync_records_before_update on public.sync_records;
create trigger lunora_sync_records_before_update
  before update on public.sync_records
  for each row execute function public.lunora_sync_records_before_update();

-- Tombstones are retained for 90 days minimum by the client cleanup policy.
-- Never physically delete a record as part of ordinary device synchronization.
