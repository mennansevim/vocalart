-- SINAV-YAYIN-01 (user request 2027-01-01): a member's mock exam result,
-- published to one of their choirs.
--
-- Publishing is the member's own tap and withdrawing deletes the row. Only
-- what the choir sees is sent: the overall percentage, the way it was worked
-- out (model_version; results of another way are not compared) and when the
-- exam was taken. No section percentages, vocal range, notes, answers or
-- sound. It is an automatic trial measurement on the phone, never a jury's
-- or a school's mark; the server only checks that it is plausible.
--
-- The conductor reads every row; a singer reads their own, and the others'
-- only once their own is published (as with range_results). The newest
-- publication replaces the one before, also when it is lower. A minor whose
-- parent's consent is missing or withdrawn cannot publish, but can always
-- withdraw. The rules mirror lib/choir/domain/choir_access.dart
-- (canShareExam, canSeeExam).
--
-- Not deployed: applying this to the remote project is a separate, explicit
-- step (AGENTS.md). Until then the app is built without EXAM_BOARD_SERVER.

create table exam_results (
  choir_id uuid not null references choirs (id) on delete cascade,
  member_id uuid not null references auth.users (id) on delete cascade,
  overall smallint not null check (overall between 0 and 100),
  model_version text not null check (length(model_version) between 1 and 20),
  taken_at timestamptz not null,
  shared_at timestamptz not null default now(),
  primary key (choir_id, member_id)
);
alter table exam_results enable row level security;
revoke all on exam_results from public, anon, authenticated;
grant select on exam_results to authenticated;

-- Reads the table without RLS, so the read policy can ask about my own row
-- without recursing into itself.
create function _shared_exam(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from exam_results
                  where choir_id = c and member_id = auth.uid());
$$;

create policy exam_results_read on exam_results for select using (
  is_conductor(choir_id)
  or member_id = auth.uid()
  or (is_member(choir_id) and _shared_exam(choir_id))
);

create function share_exam(c uuid, percent int, model text,
                           taken timestamptz) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_member(c) then
    raise exception 'only a member publishes a result';
  end if;
  if not account_consent_ok(auth.uid()) then
    raise exception 'parental_consent_required';
  end if;
  if taken is null or taken > now() + interval '5 minutes' then
    raise exception 'taken in the future';
  end if;
  insert into exam_results (choir_id, member_id, overall, model_version,
                            taken_at)
    values (c, auth.uid(), percent, model, taken)
  on conflict (choir_id, member_id) do update
    set overall = excluded.overall, model_version = excluded.model_version,
        taken_at = excluded.taken_at, shared_at = now();
end $$;

create function unshare_exam(c uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from exam_results where choir_id = c and member_id = auth.uid();
end $$;

-- Someone who leaves or is removed takes their result along.
create function _exam_member_cleanup() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from exam_results
   where choir_id = old.choir_id and member_id = old.user_id;
  return old;
end $$;
create trigger members_exam_cleanup after delete on members
  for each row execute function _exam_member_cleanup();

-- The choir's change counter (20261222120100_choir_works.sql).
create trigger exam_results_version after insert or update or delete on exam_results
  for each row execute function _choir_changed();

revoke execute on function share_exam, unshare_exam, _shared_exam,
  _exam_member_cleanup from public, anon, authenticated;
grant execute on function share_exam, unshare_exam, _shared_exam
  to authenticated;
