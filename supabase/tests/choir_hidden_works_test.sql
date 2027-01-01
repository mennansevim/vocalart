-- KORO-GIZLI-01: a work only the conductor sees, and its files.
-- Run: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
select plan(36);

-- Choir 1 = sef1, ece (soprano, leads her part). Choir 2 = sef2.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'sef1@t'),
  ('00000000-0000-0000-0000-000000000003', 'ece@t'),
  ('00000000-0000-0000-0000-000000000011', 'sef2@t');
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
create function pg_temp.m(n int) returns uuid language sql as $$
  select ('20000000-0000-0000-0000-00000000000' || n)::uuid
$$;
create function pg_temp.put(k item_kind, id text, extra jsonb, m uuid default null)
returns void language sql as $$
  select put_item(pg_temp.c1(), k, id,
    jsonb_build_object('id', id, 'choirId', pg_temp.c1()::text) || extra, m)
$$;
create function pg_temp.work(id text, extra jsonb) returns void language sql as $$
  select pg_temp.put('work', id, jsonb_build_object('title', id, 'folder', id,
    'midiIds', '[]'::jsonb, 'resourceIds', '[]'::jsonb) || extra)
$$;
create function pg_temp.sees(i text) returns boolean language sql as $$
  select exists (select 1 from choir_items where id = i)
$$;

select pg_temp.as_user(1);
insert into ids values ('c1', create_choir('Koro Bir', 'Şef Bir'));
insert into ids values ('inv', create_invite(pg_temp.c1()));
select pg_temp.as_user(3);
insert into ids values ('r', request_join((select v from ids where k = 'inv'), 'Ece', 'soprano'));
select pg_temp.as_user(1);
select decide_join((select v::uuid from ids where k = 'r'), true);
select set_section_leader(pg_temp.c1(), '00000000-0000-0000-0000-000000000003', true);
select pg_temp.as_user(11);
select create_choir('Koro İki', 'Şef İki');
select pg_temp.as_admin();
insert into media (id, choir_id, kind, owner_id, ext, mime, size_bytes, status, drive_file_id)
  select pg_temp.m(n), pg_temp.c1(), 'repertoire',
         '00000000-0000-0000-0000-000000000001', 'mid', 'audio/midi', 10, 'ready', 'd' || n
    from generate_series(1, 4) n;

-- ---------------------------------------------------------------- hidden
select pg_temp.as_user(3);
select ok(not can_read_media(pg_temp.m(1)), 'a file no row names yet is not for the choir');
select is((select count(*)::int from media), 0, 'nor is there a sign of it');

select pg_temp.as_user(1);
select pg_temp.put('reference', 'f1', '{"hidden": true}', pg_temp.m(1));
select pg_temp.put('resource', 's1', '{}', pg_temp.m(2));
select pg_temp.as_user(3);
select ok(not pg_temp.sees('f1'), 'a file added hidden is hidden at once');
select ok(pg_temp.sees('s1') and can_read_media(pg_temp.m(2)), 'a file without the mark is open');

select pg_temp.as_user(1);
select pg_temp.work('w1', '{"hidden": true, "midiIds": ["f1"], "resourceIds": ["s1"]}');
select ok(pg_temp.sees('w1') and pg_temp.sees('f1') and pg_temp.sees('s1'),
          'the conductor sees the hidden work and its files');
select ok(can_read_media(pg_temp.m(1)), 'and opens them');
select pg_temp.as_user(3);
select ok(not pg_temp.sees('w1'), 'a section leader does not see the work');
select ok(not pg_temp.sees('s1'), 'its score went with it');
select ok(not can_read_media(pg_temp.m(1)) and not can_read_media(pg_temp.m(2)),
          'nor can they fetch its files');
select is((select count(*)::int from media), 0, 'nor see that they exist');
select throws_ok($$ select pg_temp.work('w1', '{"hidden": false}') $$,
  'only the conductor edits', 'a singer cannot open it');
select throws_ok($$ select _open_files(pg_temp.c1(), '{"midiIds": ["f1"]}') $$,
  '42501', null, 'not by the inner function either');
select pg_temp.as_user(11);
select ok(not pg_temp.sees('w1') and not can_read_media(pg_temp.m(1)),
          'another choir sees nothing');

-- ---------------------------------------------------------------- the mark
select pg_temp.as_user(1);
select pg_temp.work('w1', '{"title": "Yeni ad", "midiIds": ["f1"], "resourceIds": ["s1"]}');
select is((select body -> 'hidden' from choir_items where id = 'w1'), 'true'::jsonb,
          'an app that does not know the mark does not open the work');
select pg_temp.put('reference', 'f1', '{"hidden": false}', pg_temp.m(1));
select is((select body -> 'hidden' from choir_items where id = 'f1'), 'true'::jsonb,
          'a file is not opened on its own');
select throws_ok($$ select pg_temp.work('w1', '{"hidden": "no"}') $$,
  'hidden is yes or no', 'the mark is a yes or a no');
select pg_temp.work('w2', '{}');
select pg_temp.as_user(3);
select ok(pg_temp.sees('w2'), 'a work of an older app is open, as before');

-- ---------------------------------------------------------------- shared files
select pg_temp.as_user(1);
select pg_temp.put('resource', 's3', '{}', pg_temp.m(3));
select pg_temp.work('w2', '{"resourceIds": ["s3"]}');
select pg_temp.work('w3', '{"hidden": true, "resourceIds": ["s3"]}');
select pg_temp.as_user(3);
select ok(pg_temp.sees('s3') and can_read_media(pg_temp.m(3)),
          'a file an open work has stays open');
select ok(not pg_temp.sees('w3'), 'while the hidden work is hidden');

-- ---------------------------------------------------------------- opening
select pg_temp.as_user(1);
select pg_temp.work('w1', '{"hidden": false, "midiIds": ["f1"], "resourceIds": ["s1"]}');
select pg_temp.as_user(3);
select ok(pg_temp.sees('w1'), 'opened, the choir sees the work');
select ok(pg_temp.sees('f1') and pg_temp.sees('s1'), 'and its files');
select ok(can_read_media(pg_temp.m(1)) and can_read_media(pg_temp.m(2)), 'and opens them');
select is((select count(*)::int from media), 3, 'three files, the fourth has no row');
select pg_temp.as_user(1);
select pg_temp.work('w1', '{"hidden": true, "midiIds": ["f1"], "resourceIds": ["s1"]}');
select pg_temp.as_user(3);
select ok(not pg_temp.sees('w1') and not pg_temp.sees('f1') and not can_read_media(pg_temp.m(1)),
          'hidden again, all of it goes');

-- ---------------------------------------------------------------- leaving a work
select pg_temp.as_user(1);
select pg_temp.work('w1', '{"hidden": true, "midiIds": ["f1"]}');
select pg_temp.as_user(3);
select ok(not pg_temp.sees('s1'), 'a file taken off a hidden work stays hidden');
select pg_temp.as_user(1);
select delete_item(pg_temp.c1(), 'work', 'w1');
select pg_temp.as_user(3);
select ok(not pg_temp.sees('f1'), 'so does one whose hidden work is deleted');
select pg_temp.as_user(1);
select pg_temp.work('w2', '{"resourceIds": ["s3", "s1"]}');
select pg_temp.as_user(3);
select ok(pg_temp.sees('s1'), 'an open work opens what it takes on');

-- ---------------------------------------------------------------- assignments
select pg_temp.as_user(1);
select pg_temp.put('reference', 'f4', '{"hidden": true}', pg_temp.m(4));
select pg_temp.work('w4', '{"hidden": true, "midiIds": ["f1", "f4"]}');
select throws_ok($$ select pg_temp.put('assignment', 'a0',
  '{"pieces": [{"id": "p", "workId": "yok"}]}') $$, 'unknown work',
  'a refused assignment');
select pg_temp.as_user(3);
select ok(not pg_temp.sees('w4'), 'opens nothing');
select pg_temp.as_user(1);
select lives_ok($$ select pg_temp.put('assignment', 'a1',
  '{"pieces": [{"id": "p", "workId": "w4", "midiReferenceId": "f4"}]}') $$,
  'an assignment names a hidden work');
select pg_temp.as_user(3);
select ok(pg_temp.sees('a1') and pg_temp.sees('w4'), 'which opens it');
select ok(pg_temp.sees('f1') and can_read_media(pg_temp.m(4)), 'with all its files');
select pg_temp.as_user(1);
select throws_ok($$ select pg_temp.work('w4', '{"hidden": true}') $$,
  'work is in use', 'a work in an assignment cannot be hidden');
select lives_ok($$ select pg_temp.work('w4', '{"midiIds": ["f1"]}') $$,
  'but it can be changed');
select pg_temp.work('w5', '{"hidden": true, "midiIds": ["f4"]}');
select pg_temp.as_user(3);
select ok(pg_temp.sees('f4'), 'a file an assignment uses is not hidden by another work');
select ok(not pg_temp.sees('w5'), 'only that work is');

select * from finish();
rollback;
