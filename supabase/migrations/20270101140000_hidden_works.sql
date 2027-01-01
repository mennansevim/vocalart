-- KORO-GIZLI-01 (user request 2027-01-01): a work only the conductor sees,
-- until they open it to the choir.
--
-- "hidden": true in the body of a work, a reference or a resource keeps the
-- row from everyone but the conductor, and the file behind it too. Nothing
-- hidden before means open: what choirs have today stays as it is.
--
-- Hiding a work hides its files, except one that an open work lists or an
-- assignment uses. Opening it opens its files. A file taken off a hidden
-- work, or left when that work is deleted, stays hidden. An assignment opens
-- the works it names, and a work in an assignment cannot be hidden.
--
-- Not deployed: applying this to the remote project is a separate, explicit
-- step (AGENTS.md). Until then the app is built without HIDDEN_WORKS_SERVER.

create function _is_hidden(body jsonb) returns boolean
language sql immutable set search_path = public as $$
  select coalesce(body -> 'hidden' = 'true'::jsonb, false)
$$;

-- ---------------------------------------------------------------- reading

drop policy choir_items_read on choir_items;
create policy choir_items_read on choir_items for select using (
  is_conductor(choir_id) or (is_member(choir_id) and not _is_hidden(body))
);

create index choir_items_media on choir_items (media_id)
  where media_id is not null;

-- A repertoire file is there for the choir once a row they may read has it.
-- An upload that no row names yet is the conductor's alone.
create function _repertoire_open(m uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from choir_items i
                 where i.media_id = m and not _is_hidden(i.body))
$$;

drop policy media_read on media;
create policy media_read on media for select using (
  is_member(choir_id)
  and (kind <> 'repertoire' or owner_id = auth.uid()
       or is_conductor(choir_id) or _repertoire_open(id))
);

-- As before, except for repertoire.
create or replace function can_read_media(m uuid) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare
  row media;
begin
  select * into row from media where id = m and status = 'ready';
  if not found or not is_member(row.choir_id) then return false; end if;
  if row.owner_id = auth.uid() then return true; end if;
  case row.kind
    when 'repertoire' then
      return is_conductor(row.choir_id) or _repertoire_open(m);
    when 'take' then
      return exists (select 1 from submissions s
                     where s.recording_file_id = m::text and can_listen(s.id));
    when 'voice_note' then
      return exists (select 1 from feedback f
                     where f.voice_note_file_id = m::text
                       and can_read_feedback(f.submission_id));
  end case;
  return false;
end $$;

-- ---------------------------------------------------------------- writing

-- Whether [f], a file row, is one of [work]'s.
create function _lists_file(work jsonb, f choir_items) returns boolean
language sql immutable set search_path = public as $$
  select case f.kind when 'reference' then coalesce(work -> 'midiIds' ? f.id, false)
                     when 'resource' then coalesce(work -> 'resourceIds' ? f.id, false)
                     else false end
$$;

create function _open_files(c uuid, work jsonb) returns void
language sql security definer set search_path = public as $$
  update choir_items f set body = f.body || '{"hidden": false}', updated_at = now()
   where f.choir_id = c and _lists_file(work, f) and _is_hidden(f.body)
$$;

create function _hide_files(c uuid, work jsonb) returns void
language sql security definer set search_path = public as $$
  update choir_items f set body = f.body || '{"hidden": true}', updated_at = now()
   where f.choir_id = c and _lists_file(work, f) and not _is_hidden(f.body)
     and not exists (select 1 from choir_items w
                     where w.choir_id = c and w.kind = 'work'
                       and not _is_hidden(w.body) and _lists_file(w.body, f))
     and not exists (select 1 from choir_items a,
                            jsonb_array_elements(a.body -> 'pieces') p
                     where f.kind = 'reference'
                       and a.choir_id = c and a.kind = 'assignment'
                       and p ->> 'midiReferenceId' = f.id)
$$;

-- put_item as before, plus the mark above.
create or replace function put_item(c uuid, k item_kind, item_id text, item jsonb,
                                    m uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  was jsonb;
  shut boolean;
begin
  if not is_conductor(c) then raise exception 'only the conductor edits'; end if;
  if item ->> 'id' is distinct from item_id
     or item ->> 'choirId' is distinct from c::text then
    raise exception 'item does not match';
  end if;
  -- Their contents are defined with the phases that bring them (F3, F4).
  if k in ('season', 'plan', 'announcement') then
    raise exception 'kind is not open yet';
  end if;
  if m is not null and not _own_ready_media(c, m::text, 'repertoire') then
    raise exception 'no such file';
  end if;
  -- An assignment may only point at this choir's repertoire.
  if k = 'assignment' and exists (
       select 1 from jsonb_array_elements(item -> 'pieces') p
        where p ->> 'midiReferenceId' is not null
          and not exists (select 1 from choir_items r
                          where r.choir_id = c and r.kind = 'reference'
                            and r.id = p ->> 'midiReferenceId')) then
    raise exception 'unknown reference';
  end if;
  if k = 'event' and (
       length(trim(coalesce(item ->> 'title', ''))) not between 1 and 80
       or coalesce(item ->> 'kind', '') not in ('rehearsal', 'concert')
       or item ->> 'startsAt' is null
       or length(coalesce(item ->> 'place', '')) > 120
       or length(coalesce(item ->> 'note', '')) > 500) then
    raise exception 'event is incomplete';
  end if;
  if k = 'work' then
    if length(trim(coalesce(item ->> 'title', ''))) not between 1 and 120
       or length(trim(coalesce(item ->> 'folder', ''))) not between 1 and 80
       or length(coalesce(item ->> 'composer', '')) > 120
       or jsonb_typeof(item -> 'midiIds') is distinct from 'array'
       or jsonb_typeof(item -> 'resourceIds') is distinct from 'array' then
      raise exception 'work is incomplete';
    end if;
    if exists (
         select 1 from jsonb_array_elements_text(item -> 'midiIds') f
          where not exists (select 1 from choir_items r
                            where r.choir_id = c and r.kind = 'reference'
                              and r.id = f)) then
      raise exception 'unknown reference';
    end if;
  end if;
  if k in ('work', 'reference', 'resource')
     and coalesce(jsonb_typeof(item -> 'hidden'), 'boolean') <> 'boolean' then
    raise exception 'hidden is yes or no';
  end if;

  if k = 'assignment' then
    -- Held until this is done, so the work cannot go or be hidden meanwhile.
    perform 1 from choir_items w
      where w.choir_id = c and w.kind = 'work'
        and w.id in (select p ->> 'workId'
                       from jsonb_array_elements(item -> 'pieces') p)
      for update;
    if exists (
         select 1 from jsonb_array_elements(item -> 'pieces') p
          where p ->> 'workId' is not null
            and not exists (select 1 from choir_items w
                            where w.choir_id = c and w.kind = 'work'
                              and w.id = p ->> 'workId')) then
      raise exception 'unknown work';
    end if;
  end if;

  -- submit_take shares this lock: no take slips in between check and write.
  select body into was from choir_items
   where choir_id = c and kind = k and id = item_id for update;
  if found then
    if k = 'work' and was ->> 'folder' is distinct from item ->> 'folder' then
      raise exception 'work folder is fixed';
    end if;
    if k = 'assignment' and _breaks_takes(c, was, item) then
      raise exception 'assignment has takes';
    end if;
  end if;

  -- An app that does not know the mark leaves it as it is. A file's mark
  -- follows its works: only a new file brings its own.
  if k in ('work', 'reference', 'resource') then
    shut := coalesce(case when k = 'work' or was is null
                          then (item ->> 'hidden')::boolean end,
                     (was ->> 'hidden')::boolean, false);
    if k = 'work' and shut and exists (
         select 1 from choir_items a, jsonb_array_elements(a.body -> 'pieces') p
          where a.choir_id = c and a.kind = 'assignment'
            and p ->> 'workId' = item_id) then
      raise exception 'work is in use';
    end if;
    item := item || jsonb_build_object('hidden', shut);
  end if;

  insert into choir_items (choir_id, kind, id, body, media_id, updated_by)
    values (c, k, item_id, item, m, auth.uid())
  on conflict (choir_id, kind, id) do update
    set body = excluded.body, media_id = excluded.media_id,
        updated_by = excluded.updated_by, updated_at = now();

  if k = 'work' then
    if shut then perform _hide_files(c, item); else perform _open_files(c, item); end if;
  elsif k = 'assignment' then
    -- What the choir is asked to sing, the choir may see.
    for was in
      update choir_items w set body = w.body || '{"hidden": false}', updated_at = now()
       where w.choir_id = c and w.kind = 'work' and _is_hidden(w.body)
         and w.id in (select p ->> 'workId'
                        from jsonb_array_elements(item -> 'pieces') p)
      returning w.body
    loop
      perform _open_files(c, was);
    end loop;
    update choir_items r set body = r.body || '{"hidden": false}', updated_at = now()
     where r.choir_id = c and r.kind = 'reference' and _is_hidden(r.body)
       and r.id in (select p ->> 'midiReferenceId'
                      from jsonb_array_elements(item -> 'pieces') p);
  end if;
end $$;

-- The policies run these as the reader.
revoke execute on function _is_hidden, _repertoire_open, _lists_file,
  _open_files, _hide_files from public, anon, authenticated;
grant execute on function _is_hidden, _repertoire_open to authenticated;
