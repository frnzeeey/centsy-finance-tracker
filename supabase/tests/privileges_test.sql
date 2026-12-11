-- Security review (M7.2, ADR-063): a sweep of the whole database rather
-- than one migration, so a function or table added later without its
-- revokes, RLS or search_path fails here.
--   * anon can run none of Centsy's functions;
--   * signed-in users can run exactly the listed entry points;
--   * every security definer function pins its search_path;
--   * every Centsy table has RLS on and no client role privileges;
--   * the API's schema holds no tables, and the backups bucket is private.
-- Run with: npx supabase test db   (needs `npx supabase start`)
begin;
-- As postgres, here and after each switch below: the hosted test login
-- (supabase test db --remote) is a member that does not inherit its rights,
-- and "reset role" would return to it. Locally the session is postgres
-- already (M7.6).
set local role postgres;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

-- Centsy's own functions: in its schemas or public, not part of an
-- extension (pgTAP and the like).
create temp view centsy_functions as
select p.oid, n.nspname, p.proname, p.prosecdef, p.proconfig,
       p.oid::regprocedure::text as signature
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public', 'centsy_sync', 'centsy_billing', 'centsy_storage')
  and p.prokind = 'f'
  and not exists (
    select 1 from pg_depend d
    where d.classid = 'pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e');

select ok((select count(*) from centsy_functions) >= 18,
  'the sweep finds Centsy''s functions');

select is(
  array(select signature from centsy_functions
        where has_function_privilege('anon', oid, 'execute') order by 1),
  '{}'::text[],
  'anon can run none of Centsy''s functions');

select set_eq(
  $$ select signature from centsy_functions
     where has_function_privilege('authenticated', oid, 'execute') $$,
  array[
    'centsy_billing.cloud_allowed()',
    'centsy_storage.account_exists()',
    'centsy_storage.backup_count()',
    'centsy_storage.space_refusal()',
    'backup_quota()',
    'delete_account()',
    'entitlement_claims()',
    'sync_digest(jsonb)',
    'sync_pull(bigint,integer)',
    'sync_push(uuid,integer,jsonb)'],
  'signed-in users can run exactly the app''s entry points');

select is(
  array(select signature from centsy_functions
        where prosecdef
          and not exists (select 1 from unnest(coalesce(proconfig, '{}')) c
                          where c like 'search_path=%')
        order by 1),
  '{}'::text[],
  'every security definer function pins its search_path');

-- Tables.
select is(
  array(select format('%I.%I', n.nspname, c.relname)
        from pg_class c join pg_namespace n on n.oid = c.relnamespace
        where n.nspname like 'centsy\_%' and c.relkind in ('r', 'p')
          and not c.relrowsecurity
        order by 1),
  '{}'::text[],
  'every Centsy table has row level security on');

select is(
  array(select format('%s on %I.%I', r, n.nspname, c.relname)
        from pg_class c join pg_namespace n on n.oid = c.relnamespace,
             unnest(array['anon', 'authenticated']) r
        where n.nspname like 'centsy\_%' and c.relkind in ('r', 'p', 'v', 'm')
          and (has_table_privilege(r, c.oid, 'select')
               or has_table_privilege(r, c.oid, 'insert')
               or has_table_privilege(r, c.oid, 'update')
               or has_table_privilege(r, c.oid, 'delete'))
        order by 1),
  '{}'::text[],
  'no client role can touch a Centsy table directly');

select is(
  array(select c.relname::text
        from pg_class c join pg_namespace n on n.oid = c.relnamespace
        where n.nspname = 'public' and c.relkind in ('r', 'p', 'v', 'm', 'f')
          and not exists (
            select 1 from pg_depend d
            where d.classid = 'pg_class'::regclass and d.objid = c.oid
              and d.deptype = 'e')
        order by 1),
  '{}'::text[],
  'the schema the API serves holds no tables or views');

select ok(
  not has_schema_privilege('anon', 'centsy_sync', 'usage')
  and not has_schema_privilege('authenticated', 'centsy_sync', 'usage'),
  'no client role can use the sync schema');

-- Storage.
select is(
  (select public from storage.buckets where id = 'backups'),
  false,
  'the backups bucket is private');

select is(
  array(select policyname::text from pg_policies
        where schemaname = 'storage' and tablename = 'objects'
          and qual is distinct from null and qual not like '%auth.uid()%'
          and with_check is null
        order by 1),
  '{}'::text[],
  'every storage read or delete policy is keyed to the signed-in user');

select * from finish();
rollback;
