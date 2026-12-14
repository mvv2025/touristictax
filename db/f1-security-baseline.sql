-- F1 security baseline: REFERENCE SQL, not yet applied or certified.
-- Apply only to an isolated, empty Supabase development project after review.
begin;
create schema tt_private;
revoke all on schema tt_private from public, anon, authenticated;
grant usage on schema tt_private to authenticated;

create table public.tt_tenants (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (length(display_name) between 1 and 200),
  created_at timestamptz not null default now()
);
create table tt_private.memberships (
  tenant_id uuid not null references public.tt_tenants(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete restrict,
  role text not null check (role in ('client','advisor','reviewer')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (tenant_id,user_id)
);
create index tt_memberships_user on tt_private.memberships(user_id,tenant_id) where active;
alter table tt_private.memberships enable row level security;
alter table tt_private.memberships force row level security;
revoke all on tt_private.memberships from public, anon, authenticated;

-- Only the user's current assignment is consulted; never editable JWT user metadata.
-- SECURITY DEFINER is restricted to the private lookup, with a fixed search_path.
create function tt_private.has_access(p_tenant uuid, p_roles text[])
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.uid()) is not null
    and (select auth.jwt()->>'aal') = 'aal2'
    and coalesce((select auth.jwt()->>'is_anonymous'),'false') = 'false'
    and exists (
      select 1 from tt_private.memberships m
      where m.tenant_id = p_tenant and m.user_id = (select auth.uid())
        and m.active and m.role = any(p_roles)
    ),false);
$$;
revoke all on function tt_private.has_access(uuid,text[]) from public, anon, authenticated;
grant execute on function tt_private.has_access(uuid,text[]) to authenticated;

create table public.tt_properties (
  tenant_id uuid not null references public.tt_tenants(id),
  id uuid not null default gen_random_uuid(),
  label text not null check(length(label) between 1 and 200),
  territory_code text not null check(length(territory_code) between 1 and 32),
  created_at timestamptz not null default now(),
  primary key(tenant_id,id)
);
create table public.tt_fiscal_cases (
  tenant_id uuid not null references public.tt_tenants(id),
  id uuid not null default gen_random_uuid(),
  property_id uuid,
  title text not null check(length(title) between 1 and 200),
  tax_period text not null check(length(tax_period) between 1 and 32),
  status text not null default 'pending' check(status in ('pending','preparing','review','authorization','ready','submitted','receipt_recorded')),
  created_at timestamptz not null default now(),
  primary key(tenant_id,id),
  foreign key(tenant_id,property_id) references public.tt_properties(tenant_id,id)
);
create index tt_cases_property on public.tt_fiscal_cases(tenant_id,property_id);
create table public.tt_ledger_entries (
  tenant_id uuid not null references public.tt_tenants(id),
  id uuid not null default gen_random_uuid(),
  property_id uuid not null,
  booked_on date not null,
  direction text not null check(direction in ('income','expense')),
  amount_minor bigint not null check(amount_minor > 0),
  currency text not null default 'EUR' check(currency = 'EUR'),
  created_at timestamptz not null default now(),
  primary key(tenant_id,id),
  foreign key(tenant_id,property_id) references public.tt_properties(tenant_id,id)
);
create index tt_ledger_property on public.tt_ledger_entries(tenant_id,property_id,booked_on);
create table public.tt_documents (
  tenant_id uuid not null references public.tt_tenants(id),
  id uuid not null default gen_random_uuid(),
  case_id uuid,
  property_id uuid,
  category text not null check(category in ('invoice','settlement','tax_return','receipt','other')),
  scan_status text not null default 'pending' check(scan_status in ('pending','clean','rejected')),
  created_at timestamptz not null default now(),
  primary key(tenant_id,id),
  foreign key(tenant_id,case_id) references public.tt_fiscal_cases(tenant_id,id),
  foreign key(tenant_id,property_id) references public.tt_properties(tenant_id,id)
);
create index tt_documents_case on public.tt_documents(tenant_id,case_id);
create index tt_documents_property on public.tt_documents(tenant_id,property_id);

-- All browser access requires AAL2 and a live, tenant-specific assignment.
-- No client/API writes in F1: explicitly withhold INSERT/UPDATE/DELETE.
do $$
declare t text;
begin
  foreach t in array array['tt_tenants','tt_properties','tt_fiscal_cases','tt_ledger_entries','tt_documents'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('alter table public.%I force row level security',t);
    execute format('revoke all on public.%I from public, anon, authenticated',t);
    execute format('grant select on public.%I to authenticated',t);
  end loop;
end $$;
create policy tt_tenant_read on public.tt_tenants for select to authenticated
using (tt_private.has_access(id,array['client','advisor','reviewer']));
create policy tt_property_read on public.tt_properties for select to authenticated
using (tt_private.has_access(tenant_id,array['client','advisor','reviewer']));
create policy tt_case_read on public.tt_fiscal_cases for select to authenticated
using (tt_private.has_access(tenant_id,array['client','advisor','reviewer']));
create policy tt_ledger_read on public.tt_ledger_entries for select to authenticated
using (tt_private.has_access(tenant_id,array['client','advisor','reviewer']));
create policy tt_document_read on public.tt_documents for select to authenticated
using (scan_status='clean' and tt_private.has_access(tenant_id,array['client','advisor','reviewer']));

-- Storage is deny-by-default even for authenticated users. Future server-mediated
-- downloads must validate live membership + AAL2 + clean scan + exact object key.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values
 ('tt-quarantine','tt-quarantine',false,20971520,array['application/pdf','image/jpeg','image/png']),
 ('tt-vault','tt-vault',false,20971520,array['application/pdf','image/jpeg','image/png']);
-- Restrictive policies also block any permissive policy accidentally added later.
create policy tt_storage_deny_read on storage.objects as restrictive for select to anon,authenticated
using (bucket_id not in ('tt-quarantine','tt-vault'));
create policy tt_storage_deny_insert on storage.objects as restrictive for insert to anon,authenticated
with check (bucket_id not in ('tt-quarantine','tt-vault'));
create policy tt_storage_deny_update on storage.objects as restrictive for update to anon,authenticated
using (bucket_id not in ('tt-quarantine','tt-vault'))
with check (bucket_id not in ('tt-quarantine','tt-vault'));
create policy tt_storage_deny_delete on storage.objects as restrictive for delete to anon,authenticated
using (bucket_id not in ('tt-quarantine','tt-vault'));

-- Private append-only mutation metadata, deliberately excluding document contents,
-- tax identifiers, financial values, free text, and raw JWTs.
create table tt_private.audit_events (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  actor_id uuid,
  entity text not null,
  action text not null check(action in ('INSERT','UPDATE','DELETE')),
  occurred_at timestamptz not null default clock_timestamp()
);
alter table tt_private.audit_events enable row level security;
alter table tt_private.audit_events force row level security;
revoke all on tt_private.audit_events from public,anon,authenticated;
create function tt_private.audit_mutation() returns trigger
language plpgsql security definer set search_path = '' as $$
declare tenant uuid;
begin
  if TG_TABLE_NAME='tt_tenants' then
    if TG_OP='DELETE' then tenant:=OLD.id; else tenant:=NEW.id; end if;
  else
    if TG_OP='DELETE' then tenant:=OLD.tenant_id; else tenant:=NEW.tenant_id; end if;
  end if;
  insert into tt_private.audit_events(tenant_id,actor_id,entity,action)
  values(tenant,auth.uid(),TG_TABLE_SCHEMA||'.'||TG_TABLE_NAME,TG_OP);
  if TG_OP='DELETE' then return OLD; end if;
  return NEW;
end $$;
revoke all on function tt_private.audit_mutation() from public,anon,authenticated;
do $$
declare t text;
begin
  foreach t in array array['tt_tenants','tt_properties','tt_fiscal_cases','tt_ledger_entries','tt_documents'] loop
    execute format('create trigger tt_audit after insert or update or delete on public.%I for each row execute function tt_private.audit_mutation()',t);
  end loop;
end $$;
create trigger tt_audit after insert or update or delete on tt_private.memberships
for each row execute function tt_private.audit_mutation();
commit;
