-- Scenariusz: administrator, opiekun, 2FA, publikacja, kod, student bez konta.
\set ON_ERROR_STOP 1
insert into auth.users values ('00000000-0000-0000-0000-00000000000a', 'admin@x.pl');
insert into auth.users values ('00000000-0000-0000-0000-00000000000b', 'opiekun@x.pl');
select email, approved, is_admin from public.editors order by email;

create function pg_temp.as_user(u text, aal text default 'aal1') returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', u, 'aal', aal)::text, false), null::void $$;

-- opiekun niezatwierdzony nie może tworzyć kierunku
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
set role authenticated;
do $$ begin perform public.create_program('IS', 'IS1'); raise exception 'BŁĄD: powinno odmówić'; exception when others then
  if sqlerrm like 'BŁĄD%' then raise; end if; raise notice 'OK odmowa: %', sqlerrm; end $$;
reset role;

-- admin zatwierdza
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
set role authenticated;
update public.editors set approved = true where email = 'opiekun@x.pl';
reset role;

-- opiekun tworzy kierunek i publikuje
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
set role authenticated;
create temp table p as select * from public.create_program('Informatyka stosowana', 'is1');
grant select on p to anon;
select code ~ '^IS1-[2-9A-HJKMNP-Z]{4}$' as code_format_ok from p;
select public.publish_plan((select id from p), '{"schema":2,"groups":[]}') as v1;
select public.publish_plan((select id from p), '{"schema":2,"groups":[]}') as v2;
reset role;

-- student bez konta
select set_config('request.jwt.claims', '', false);
set role anon;
select public.plan_version((select lower(replace(code, '-', '')) from p)) as student_version;
select (public.get_plan((select code from p)) ->> 'version') as get_plan_version;
select public.plan_version('XX-0000') is null as bad_code_null;
do $$ begin perform 1 from public.programs; if found then raise exception 'BŁĄD: anon widzi programs'; end if;
  exception when insufficient_privilege then raise notice 'OK: anon nie ma dostępu do programs'; end $$;
reset role;

-- 2FA: po włączeniu sesja aal1 nie może publikować, aal2 może
insert into auth.mfa_factors (user_id, status) values ('00000000-0000-0000-0000-00000000000b', 'verified');
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b', 'aal1');
set role authenticated;
do $$ begin perform public.publish_plan((select id from public.programs limit 1), '{"schema":2,"groups":[]}'); raise exception 'BŁĄD: aal1 opublikował'; exception when others then
  if sqlerrm like 'BŁĄD%' then raise; end if; raise notice 'OK odmowa bez 2FA: %', sqlerrm; end $$;
reset role;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b', 'aal2');
set role authenticated;
select public.publish_plan((select id from public.programs limit 1), '{"schema":2,"groups":[]}') as v3_with_aal2;
-- zmiana kodu unieważnia stary
create temp table old as select code from public.programs limit 1;
grant select on old to anon;
select public.rotate_code((select id from public.programs limit 1)) <> (select code from old) as rotated;
reset role;
set role anon;
select public.plan_version((select code from old)) is null as old_code_dead;
reset role;
-- zapytania, które robi aplikacja po zalogowaniu (jak w Supabase: bez domyślnych grantów)
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b', 'aal2');
set role authenticated;
select count(*) = 1 as own_profile from public.editors;
select count(*) >= 1 as own_programs from public.programs;
select count(*) >= 1 as own_plans from public.plans;
select count(*) >= 1 as editor_list from public.program_editor_list((select id from public.programs limit 1));
reset role;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
set role authenticated;
select count(*) = 2 as admin_sees_all from public.editors;
update public.editors set require_mfa = false where email = 'opiekun@x.pl';
reset role;

\echo FLOW_OK
