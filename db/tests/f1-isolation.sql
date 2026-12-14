-- Run ONLY against disposable development DB, as migration owner/postgres.
-- Rollback fixtures and simulated identities. No real data.
begin;
insert into auth.users(id) values ('aaaaaaaa-0000-4000-8000-000000000001'),('bbbbbbbb-0000-4000-8000-000000000002'),('cccccccc-0000-4000-8000-000000000003');
insert into public.tt_tenants(id,display_name) values ('10000000-0000-4000-8000-000000000001','Test A'),('20000000-0000-4000-8000-000000000002','Test B');
insert into tt_private.memberships(tenant_id,user_id,role) values
 ('10000000-0000-4000-8000-000000000001','aaaaaaaa-0000-4000-8000-000000000001','client'),
 ('20000000-0000-4000-8000-000000000002','bbbbbbbb-0000-4000-8000-000000000002','client'),
 ('10000000-0000-4000-8000-000000000001','cccccccc-0000-4000-8000-000000000003','advisor');
insert into public.tt_properties(tenant_id,id,label,territory_code) values
 ('10000000-0000-4000-8000-000000000001','11000000-0000-4000-8000-000000000001','A','TEST'),
 ('20000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000002','B','TEST');
insert into public.tt_fiscal_cases(tenant_id,property_id,title,tax_period) values
 ('10000000-0000-4000-8000-000000000001','11000000-0000-4000-8000-000000000001','Test case A','TEST'),
 ('20000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000002','Test case B','TEST');
insert into public.tt_ledger_entries(tenant_id,property_id,booked_on,direction,amount_minor) values
 ('10000000-0000-4000-8000-000000000001','11000000-0000-4000-8000-000000000001',current_date,'income',100),
 ('20000000-0000-4000-8000-000000000002','22000000-0000-4000-8000-000000000002',current_date,'expense',100);
insert into public.tt_documents(tenant_id,category,scan_status) values
 ('10000000-0000-4000-8000-000000000001','invoice','clean'),
 ('10000000-0000-4000-8000-000000000001','invoice','pending'),
 ('20000000-0000-4000-8000-000000000002','receipt','clean');
do $$ begin
  begin
    insert into public.tt_fiscal_cases(tenant_id,property_id,title,tax_period)
    values ('10000000-0000-4000-8000-000000000001','22000000-0000-4000-8000-000000000002','Invalid','TEST');
    raise exception 'cross-tenant foreign key accepted';
  exception when foreign_key_violation then null; end;
  if not exists(select 1 from tt_private.audit_events where entity='public.tt_documents') then
    raise exception 'missing audit event'; end if;
  if exists(select 1 from storage.buckets where id in ('tt-vault','tt-quarantine') and public) then
    raise exception 'public bucket'; end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims','{"sub":"aaaaaaaa-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}',true);
do $$ declare t text; n bigint; begin
  foreach t in array array['tt_tenants','tt_properties','tt_fiscal_cases','tt_ledger_entries','tt_documents'] loop
    execute format('select count(*) from public.%I',t) into n;
    if n<>1 then raise exception 'tenant A isolation or document filtering failed: %',t; end if;
    if has_table_privilege(current_user,'public.'||t,'INSERT') or has_table_privilege(current_user,'public.'||t,'UPDATE') or has_table_privilege(current_user,'public.'||t,'DELETE') then raise exception 'write grant: %',t; end if;
  end loop;
  if exists(select 1 from public.tt_properties where tenant_id='20000000-0000-4000-8000-000000000002') then raise exception 'tenant B visible'; end if;
  begin
    perform 1 from tt_private.memberships;
    raise exception 'membership access allowed';
  exception when insufficient_privilege then null; end;
  begin
    perform 1 from tt_private.audit_events;
    raise exception 'audit access allowed';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims','{"sub":"aaaaaaaa-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}',true);
do $$ begin if exists(select 1 from public.tt_tenants) then raise exception 'AAL1 bypass'; end if; end $$;
select set_config('request.jwt.claims','{"sub":"aaaaaaaa-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2","is_anonymous":true}',true);
do $$ begin if exists(select 1 from public.tt_tenants) then raise exception 'anonymous JWT bypass'; end if; end $$;
select set_config('request.jwt.claims','{"sub":"bbbbbbbb-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}',true);
do $$ begin if (select count(*) from public.tt_properties)<>1 or not exists(select 1 from public.tt_properties where label='B') then raise exception 'tenant B isolation failed'; end if; end $$;
select set_config('request.jwt.claims','{"sub":"cccccccc-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}',true);
do $$ begin if (select count(*) from public.tt_properties)<>1 or not exists(select 1 from public.tt_properties where label='A') then raise exception 'advisor assignment failed'; end if; end $$;
reset role;
update tt_private.memberships set active=false where user_id='cccccccc-0000-4000-8000-000000000003';
set local role authenticated;
do $$ begin if exists(select 1 from public.tt_properties) then raise exception 'revoked advisor retains access'; end if; end $$;
reset role;
set local role anon;
do $$ begin
  begin
    perform 1 from public.tt_tenants;
    raise exception 'anon SELECT permitted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
