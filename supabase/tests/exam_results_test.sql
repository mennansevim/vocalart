-- SINAV-YAYIN-01 published mock exam results. Run: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

-- Choir 1 = sef1, ece (soprano), aylin (alto), deniz (tenor). Choir 2 = sef2.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'sef1@t'),
  ('00000000-0000-0000-0000-000000000003', 'ece@t'),
  ('00000000-0000-0000-0000-000000000005', 'aylin@t'),
  ('00000000-0000-0000-0000-000000000007', 'deniz@t'),
  ('00000000-0000-0000-0000-000000000011', 'sef2@t');
-- CONSENT-01: choir create/join needs a declared adult (or parent consent).
insert into account_age (user_id, birth_year, status)
  select id, 1990, 'not_required' from auth.users on conflict do nothing;

create function pg_temp.as_user(n int) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims',
           json_build_object('sub', '00000000-0000-0000-0000-0000000000'
             || lpad(n::text, 2, '0'), 'role', 'authenticated')::text, true);
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('role', 'postgres', true);
$$;
create temp table ids (k text primary key, v text);
grant all on ids to authenticated;
create function pg_temp.c1() returns uuid language sql as $$
  select v::uuid from ids where k = 'c1'
$$;
create function pg_temp.visible() returns int language sql as $$
  select count(*)::int from exam_results
$$;

select pg_temp.as_user(1);
insert into ids values ('c1', create_choir('Koro Bir', 'Şef Bir'));
insert into ids values ('inv1', create_invite(pg_temp.c1()));
select pg_temp.as_user(3);
insert into ids values ('r3', request_join((select v from ids where k = 'inv1'), 'Ece', 'soprano'));
select pg_temp.as_user(5);
insert into ids values ('r5', request_join((select v from ids where k = 'inv1'), 'Aylin', 'alto'));
select pg_temp.as_user(7);
insert into ids values ('r7', request_join((select v from ids where k = 'inv1'), 'Deniz', 'tenor'));
select pg_temp.as_user(1);
select decide_join((select v::uuid from ids where k = k2), true)
  from (values ('r3'), ('r5'), ('r7')) v(k2);
select pg_temp.as_user(11);
insert into ids values ('c2', create_choir('Koro İki', 'Şef İki'));

create function pg_temp.version() returns bigint language sql security definer as $$
  select n from public.choir_versions where choir_id = pg_temp.c1()
$$;

-- -------------------------------------------------------------- publish
select pg_temp.as_user(11);
select throws_ok(
  $$ select share_exam(pg_temp.c1(), 80, 'jury-1', now()) $$,
  'only a member publishes a result', 'an outsider cannot publish');
select pg_temp.as_user(3);
select throws_ok(
  $$ select share_exam(pg_temp.c1(), 101, 'jury-1', now()) $$,
  null, 'a percentage is at most 100');
select throws_ok(
  $$ select share_exam(pg_temp.c1(), null, 'jury-1', now()) $$,
  null, 'an exam without a percentage cannot be published');
select throws_ok(
  $$ select share_exam(pg_temp.c1(), 80, 'jury-1', now() + interval '1 day') $$,
  'taken in the future', 'a result from the future is refused');
select throws_ok(
  $$ insert into exam_results values (pg_temp.c1(), auth.uid(), 99, 'jury-1', now()) $$,
  null, 'the table is not written directly');
insert into ids values ('v', pg_temp.version()::text);
select lives_ok(
  $$ select share_exam(pg_temp.c1(), 78, 'jury-1', now()) $$,
  'a member publishes their result');
select cmp_ok(pg_temp.version(), '>', (select v::bigint from ids where k = 'v'),
  'the choir counter moves, so others read it');
select is(pg_temp.visible(), 1, 'the publisher sees their own row');
select share_exam(pg_temp.c1(), 60, 'jury-1', now());
select is((select overall::int from exam_results), 60,
  'the newest publication replaces the one before, also when lower');

-- ---------------------------------------------------------------- read
select pg_temp.as_user(5);
select is(pg_temp.visible(), 0, 'a singer who has not published sees nothing');
select lives_ok(
  $$ select share_exam(pg_temp.c1(), 86, 'jury-1', now()) $$,
  'the second singer publishes');
select is(pg_temp.visible(), 2, 'having published, she sees the others');
select pg_temp.as_user(1);
select is(pg_temp.visible(), 2, 'the conductor sees every published result');
select lives_ok(
  $$ select share_exam(pg_temp.c1(), 70, 'jury-1', now()) $$,
  'the conductor is a member too');
select unshare_exam(pg_temp.c1());
select pg_temp.as_user(11);
select is(pg_temp.visible(), 0, 'another choir sees nothing');
select set_config('role', 'anon', true);
select throws_ok($$ select * from exam_results $$, null,
  'nobody reads without signing in');

-- ------------------------------------------------------------- consent
select pg_temp.as_admin();
update account_age set birth_year = extract(year from now())::int - 15,
  status = 'revoked'
 where user_id = '00000000-0000-0000-0000-000000000003';
select pg_temp.as_user(3);
select throws_ok(
  $$ select share_exam(pg_temp.c1(), 90, 'jury-1', now()) $$,
  'parental_consent_required', 'without consent a minor cannot publish');
select lives_ok($$ select unshare_exam(pg_temp.c1()) $$,
  'but can always withdraw');

-- ------------------------------------------------------------ withdraw
select pg_temp.as_user(1);
select is(pg_temp.visible(), 1, 'withdrawing deletes the row');
select remove_member(pg_temp.c1(), '00000000-0000-0000-0000-000000000005');
select is(pg_temp.visible(), 0, 'a removed singer takes their result along');
select pg_temp.as_user(5);
select throws_ok(
  $$ select share_exam(pg_temp.c1(), 86, 'jury-1', now()) $$,
  'only a member publishes a result', 'and cannot publish any more');

select * from finish();
rollback;
