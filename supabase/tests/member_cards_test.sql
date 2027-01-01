-- KORO-KIMLIK-01 a singer's own birthday and picture. Run: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
select plan(33);

-- Choir 1 = sef1, ece (soprano, leads), aylin (alto), deniz (tenor, minor).
-- Choir 2 = sef2.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'sef1@t'),
  ('00000000-0000-0000-0000-000000000003', 'ece@t'),
  ('00000000-0000-0000-0000-000000000005', 'aylin@t'),
  ('00000000-0000-0000-0000-000000000007', 'deniz@t'),
  ('00000000-0000-0000-0000-000000000011', 'sef2@t');
insert into account_age (user_id, birth_year, status, consent_version)
  select id,
         case when email = 'deniz@t'
              then extract(year from now())::int - 15 else 1990 end,
         case when email = 'deniz@t' then 'confirmed' else 'not_required' end,
         case when email = 'deniz@t' then '2026-11-16' end
    from auth.users on conflict do nothing;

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
  select count(*)::int from member_cards
$$;
-- The eight bytes every PNG starts with, and one more.
create function pg_temp.png(n int) returns text language sql as $$
  select encode('\x89504e470d0a1a0a'::bytea || decode(lpad(to_hex(n), 2, '0'), 'hex'), 'base64')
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
select pg_temp.as_admin();
update members set leads_part = true where display_name = 'Ece';
select pg_temp.as_user(11);
insert into ids values ('c2', create_choir('Koro İki', 'Şef İki'));

-- ---------------------------------------------------------------- save
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, null, false) $$,
  'only a singer has a card', 'an outsider has no card');
select pg_temp.as_user(1);
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, null, false) $$,
  'only a singer has a card', 'nor has the conductor');
select pg_temp.as_user(5);
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 31, 2, null, null, false) $$,
  'not a birthday', 'there is no 31 February');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 29, 2, 1999, null, false) $$,
  'not a birthday', 'nor a 29 February in 1999');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), null, null, 1999, null, false) $$,
  'not a birthday', 'a year alone is no birthday');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, extract(year from now())::int + 1, null, false) $$,
  'not a birthday', 'nobody is born next year');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, encode('<html>not a png', 'base64'), false) $$,
  'not a picture', 'only a PNG is taken');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, '***', false) $$,
  'not a picture', 'and only as base64');
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, repeat('A', 1500001), false) $$,
  'picture too large', 'a large picture is refused');
select lives_ok(
  $$ select save_member_card(pg_temp.c1(), 29, 2, null, pg_temp.png(1), false) $$,
  'a singer saves a birthday without a year, and a picture');
select is(pg_temp.visible(), 1, 'she sees her own card');
insert into ids select 'p1', photo_id::text from member_cards;
select is(member_photo(pg_temp.c1(), (select v::uuid from ids where k = 'p1')),
  pg_temp.png(1), 'and gets her own picture back');

-- ---------------------------------------------------------------- minors
select pg_temp.as_user(7);
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, null, false) $$,
  'parent_text_outdated', 'the older parental text does not cover this');
select pg_temp.as_admin();
update account_age set consent_version = '2027-01-01' where status = 'confirmed';
select pg_temp.as_user(7);
select lives_ok(
  $$ select save_member_card(pg_temp.c1(), 1, 1, null, null, false) $$,
  'the newer one does');
select pg_temp.as_admin();
update account_age set status = 'revoked' where consent_version is not null;
select pg_temp.as_user(7);
select throws_ok(
  $$ select save_member_card(pg_temp.c1(), 2, 1, null, null, false) $$,
  'parental_consent_required', 'without the parent nothing is saved');
select delete_member_card(pg_temp.c1());
select is(pg_temp.visible(), 0, 'but it can be taken back');

-- ---------------------------------------------------------------- read
select pg_temp.as_user(3);
select is(pg_temp.visible(), 0, 'a section leader sees no one''s card');
select is(member_photo(pg_temp.c1(), (select v::uuid from ids where k = 'p1')),
  null, 'nor a picture');
select pg_temp.as_user(11);
select is(pg_temp.visible(), 0, 'nor does another choir''s conductor');
select is(member_photo(pg_temp.c1(), (select v::uuid from ids where k = 'p1')),
  null, 'who gets no picture either');
select pg_temp.as_user(1);
select is(pg_temp.visible(), 1, 'the conductor sees the card');
select is(member_photo(pg_temp.c1(), (select v::uuid from ids where k = 'p1')),
  pg_temp.png(1), 'and the picture');
select throws_ok(
  $$ select * from member_photos $$,
  '42501', null, 'pictures are not listed');
select throws_ok(
  $$ update member_cards set birth_day = 2 $$,
  '42501', null, 'the conductor changes nothing');

-- ---------------------------------------------------------------- change
select pg_temp.as_user(5);
select save_member_card(pg_temp.c1(), 14, 3, 1998, null, true);
select is((select photo_id::text from member_cards),
  (select v from ids where k = 'p1'), 'the picture stays when asked to');
select is((select birth_year::int from member_cards), 1998, 'the year is added');
select save_member_card(pg_temp.c1(), 14, 3, 1998, pg_temp.png(2), false);
select isnt((select photo_id::text from member_cards),
  (select v from ids where k = 'p1'), 'a new picture has a new id');
select pg_temp.as_admin();
select is((select count(*)::int from member_photos), 1, 'the old one is gone');
select pg_temp.as_user(5);
select save_member_card(pg_temp.c1(), 14, 3, 1998, null, false);
select pg_temp.as_admin();
select is((select count(*)::int from member_photos), 0,
  'the picture can go alone');
select pg_temp.as_user(5);
select save_member_card(pg_temp.c1(), null, null, null, null, false);
select is(pg_temp.visible(), 0, 'an empty card is no card');

-- ---------------------------------------------------------------- leave
select save_member_card(pg_temp.c1(), 14, 3, null, pg_temp.png(3), false);
select pg_temp.as_user(1);
insert into ids select 'n', n::text from choir_versions;
select remove_member(pg_temp.c1(), '00000000-0000-0000-0000-000000000005');
select is(pg_temp.visible(), 0, 'a removed singer takes the card along');
select ok((select n from choir_versions) > (select v::int from ids where k = 'n'),
  'and the conductor''s phone learns of it');
select pg_temp.as_admin();
select is((select count(*)::int from member_photos), 0, 'with the picture');

select * from finish();
rollback;
