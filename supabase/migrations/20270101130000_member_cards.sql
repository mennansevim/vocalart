-- KORO-KIMLIK-01 (user request 2027-01-01): a singer's own birthday and
-- picture, for one of their choirs.
--
-- The singer writes them and may change or take them back at any time. They
-- are read by that singer and by the choir's conductor, by nobody else: not
-- by other singers and not by section leaders. The app says so before
-- anything is sent. The birth year is optional and is never filled in from
-- account_age, which was asked for another purpose.
--
-- The picture is a small square PNG the phone cut out (no original, place or
-- date). It lies in a table, not in the choir's Drive: there it would be in
-- someone else's account, and would outlive the membership.
--
-- Minors: a parent agreed to the data named in the text they were shown. The
-- text before 2027-01-01 names neither birthday nor picture, so it does not
-- cover them (_card_consent_ok). Taking back is always allowed.
--
-- Not deployed: applying this to the remote project is a separate, explicit
-- step (AGENTS.md). Until then the app is built without MEMBER_CARD_SERVER.

create table member_cards (
  choir_id uuid not null,
  member_id uuid not null,
  birth_day smallint,
  birth_month smallint,
  birth_year smallint check (birth_year >= 1900),
  -- A new picture gets a new id, so a phone knows when to fetch it.
  photo_id uuid unique,
  updated_at timestamptz not null default now(),
  primary key (choir_id, member_id),
  -- Leaving, being removed, and deleting the choir or the account.
  foreign key (choir_id, member_id)
    references members (choir_id, user_id) on delete cascade,
  check ((birth_day is null) = (birth_month is null)),
  check (birth_year is null or birth_day is not null),
  check (birth_day is not null or photo_id is not null)
);
alter table member_cards enable row level security;
revoke all on member_cards from public, anon, authenticated;
grant select on member_cards to authenticated;
create policy member_cards_read on member_cards for select using (
  is_conductor(choir_id)
  or (member_id = auth.uid() and is_member(choir_id))
);

-- Apart, so that reading the cards does not carry every picture. Read only
-- through member_photo().
create table member_photos (
  photo_id uuid primary key
    references member_cards (photo_id) on delete cascade
    deferrable initially deferred,
  png bytea not null check (octet_length(png) between 1 and 1048576)
);
alter table member_photos enable row level security;
revoke all on member_photos from public, anon, authenticated;

create function _card_consent_ok(u uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select _age_of(a.birth_year) >= 18
            or (a.status = 'confirmed' and a.consent_version >= '2027-01-01')
       from account_age a where a.user_id = u),
    false);
$$;

-- Replaces my card in one step. d and m go together, y is optional. photo is
-- a PNG in base64; without one, keep_photo says whether the old one stays.
-- Nothing left is the same as taking the card back.
create function save_member_card(c uuid, d int, m int, y int, photo text,
                                 keep_photo boolean) returns void
language plpgsql security definer set search_path = public as $$
declare
  me members;
  born date;
  bytes bytea;
  old_photo uuid;
  new_photo uuid;
begin
  me := my_member(c);
  if me.user_id is null or me.role <> 'singer' then
    raise exception 'only a singer has a card';
  end if;
  if not account_consent_ok(auth.uid()) then
    raise exception 'parental_consent_required';
  end if;
  if not _card_consent_ok(auth.uid()) then
    raise exception 'parent_text_outdated';
  end if;
  if d is not null or m is not null or y is not null then
    -- 2000 is a leap year: 29 February without a year is a birthday.
    begin
      born := make_date(coalesce(y, 2000), m, d);
    exception when others then
      born := null;
    end;
    if born is null or y < 1900 or (y is not null and born > current_date) then
      raise exception 'not a birthday';
    end if;
  end if;
  if photo is not null then
    if length(photo) > 1500000 then raise exception 'picture too large'; end if;
    begin
      bytes := decode(photo, 'base64');
    exception when others then
      raise exception 'not a picture';
    end;
    if substring(bytes from 1 for 8) <> '\x89504e470d0a1a0a'::bytea then
      raise exception 'not a picture';
    end if;
    if octet_length(bytes) > 1048576 then
      raise exception 'picture too large';
    end if;
  end if;

  select photo_id into old_photo from member_cards
   where choir_id = c and member_id = auth.uid() for update;
  new_photo := case when bytes is not null then gen_random_uuid()
                    when keep_photo then old_photo end;
  if born is null and new_photo is null then
    delete from member_cards where choir_id = c and member_id = auth.uid();
    return;
  end if;
  if old_photo is distinct from new_photo then
    delete from member_photos where photo_id = old_photo;
  end if;
  insert into member_cards (choir_id, member_id, birth_day, birth_month,
                            birth_year, photo_id)
    values (c, auth.uid(), d, m, y, new_photo)
  on conflict (choir_id, member_id) do update
    set birth_day = excluded.birth_day, birth_month = excluded.birth_month,
        birth_year = excluded.birth_year, photo_id = excluded.photo_id,
        updated_at = now();
  if bytes is not null then
    insert into member_photos (photo_id, png) values (new_photo, bytes);
  end if;
end $$;

-- No consent is asked for: taking back is always possible.
create function delete_member_card(c uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from member_cards where choir_id = c and member_id = auth.uid();
end $$;

-- The picture in base64, for the same two people as the card; null for
-- anyone else and for a picture that is gone.
create function member_photo(c uuid, photo uuid) returns text
language sql stable security definer set search_path = public as $$
  select translate(encode(p.png, 'base64'), E'\n', '')
    from member_cards k join member_photos p using (photo_id)
   where k.choir_id = c and k.photo_id = photo
     and (is_conductor(c) or (k.member_id = auth.uid() and is_member(c)));
$$;

-- The choir's change counter (20261222120100_choir_works.sql).
create trigger member_cards_version after insert or update or delete on member_cards
  for each row execute function _choir_changed();

revoke execute on function _card_consent_ok, save_member_card,
  delete_member_card, member_photo from public, anon, authenticated;
grant execute on function save_member_card, delete_member_card, member_photo
  to authenticated;
