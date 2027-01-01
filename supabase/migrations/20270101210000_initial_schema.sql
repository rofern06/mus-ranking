-- Mus Ranking — initial data model (issue #1)
-- Supabase / PostgreSQL. Apply once in the Supabase SQL editor or with
-- `supabase db push`. No secrets belong in this file or in the repo.
--
-- Model:
--   players          people who can appear in a match (not necessarily users)
--   group_members    Supabase Auth users allowed into the shared ranking,
--                    optionally linked to their player row; role member/admin
--   matches          one mus match: date, winning pair, optional score
--   match_players    the four seats: pair 1 (slots 1-2), pair 2 (slots 1-2)
--   match_corrections append-only audit log for edits/deletes (issue #5)
--
-- Security: row-level security everywhere. Anonymous clients get nothing.
-- Authenticated group members can read everything and record/correct
-- matches. Only admins manage membership. Bootstrapping the first admin is
-- done from the SQL editor (see docs/supabase-setup.md), never from the app.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- players
create table public.players (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Case-insensitive uniqueness so "rober" and "Rober" cannot both exist.
create unique index players_display_name_unique
  on public.players (lower(trim(display_name)));

-- ----------------------------------------------------------- group members
create table public.group_members (
  user_id uuid primary key references auth.users (id) on delete cascade,
  player_id uuid unique references public.players (id) on delete set null,
  role text not null default 'member' check (role in ('member', 'admin')),
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------- matches
create table public.matches (
  id uuid primary key default gen_random_uuid(),
  played_on date not null default current_date,
  winning_pair smallint not null check (winning_pair in (1, 2)),
  -- Optional score in games ("vacas"); both or neither, winner must lead.
  score_pair1 smallint check (score_pair1 between 0 and 99),
  score_pair2 smallint check (score_pair2 between 0 and 99),
  notes text check (notes is null or char_length(notes) <= 500),
  recorded_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint matches_score_both_or_neither check (
    (score_pair1 is null) = (score_pair2 is null)
  ),
  constraint matches_score_winner_leads check (
    score_pair1 is null
    or (winning_pair = 1 and score_pair1 > score_pair2)
    or (winning_pair = 2 and score_pair2 > score_pair1)
  )
);

create index matches_played_on_idx on public.matches (played_on desc, created_at desc);

-- ------------------------------------------------------------ match seats
create table public.match_players (
  match_id uuid not null references public.matches (id) on delete cascade,
  pair_number smallint not null check (pair_number in (1, 2)),
  slot smallint not null check (slot in (1, 2)),
  player_id uuid not null references public.players (id) on delete restrict,
  primary key (match_id, pair_number, slot),
  unique (match_id, player_id)
);

create index match_players_player_idx on public.match_players (player_id);

-- A match is only valid with exactly four seats (2 pairs x 2 players).
-- Enforced with a deferred constraint trigger so the four rows can be
-- inserted in one transaction in any order.
create or replace function public.check_match_has_four_players()
returns trigger
language plpgsql
as $$
declare
  target_match uuid := coalesce(new.match_id, old.match_id);
  seat_count integer;
begin
  -- Deleting the whole match cascades here; nothing left to validate.
  if not exists (select 1 from public.matches where id = target_match) then
    return null;
  end if;
  select count(*) into seat_count
    from public.match_players where match_id = target_match;
  if seat_count <> 4 then
    raise exception 'match % must have exactly 4 players, has %', target_match, seat_count;
  end if;
  return null;
end;
$$;

create constraint trigger match_players_exactly_four
  after insert or update or delete on public.match_players
  deferrable initially deferred
  for each row execute function public.check_match_has_four_players();

-- ------------------------------------------------------- corrections audit
create table public.match_corrections (
  id uuid primary key default gen_random_uuid(),
  match_id uuid references public.matches (id) on delete set null,
  action text not null check (action in ('edit', 'delete')),
  -- Snapshot of the match (and seats) before the change, for recovery.
  before jsonb not null,
  reason text check (reason is null or char_length(reason) <= 500),
  corrected_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create index match_corrections_match_idx on public.match_corrections (match_id, created_at desc);

-- ------------------------------------------------------------- updated_at
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger players_touch_updated_at
  before update on public.players
  for each row execute function public.touch_updated_at();

create trigger matches_touch_updated_at
  before update on public.matches
  for each row execute function public.touch_updated_at();

-- ------------------------------------------------------------ RLS helpers
-- security definer so policies can consult group_members without recursing
-- into that table's own policies.
create or replace function public.is_group_member()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.group_members where user_id = auth.uid()
  );
$$;

create or replace function public.is_group_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.group_members
    where user_id = auth.uid() and role = 'admin'
  );
$$;

revoke all on function public.is_group_member() from public;
revoke all on function public.is_group_admin() from public;
grant execute on function public.is_group_member() to authenticated;
grant execute on function public.is_group_admin() to authenticated;

-- -------------------------------------------------------------------- RLS
alter table public.players enable row level security;
alter table public.group_members enable row level security;
alter table public.matches enable row level security;
alter table public.match_players enable row level security;
alter table public.match_corrections enable row level security;

-- No policies for the anon role anywhere: anonymous clients read/write
-- nothing. Everything below is for authenticated group members only.

-- players: members read and add; admins or the linked user may rename;
-- nobody deletes a player through the app (deactivate with is_active).
create policy players_select_member on public.players
  for select to authenticated using (public.is_group_member());
create policy players_insert_member on public.players
  for insert to authenticated with check (public.is_group_member());
create policy players_update_admin_or_self on public.players
  for update to authenticated
  using (
    public.is_group_admin()
    or exists (
      select 1 from public.group_members
      where user_id = auth.uid() and player_id = players.id
    )
  )
  with check (
    public.is_group_admin()
    or exists (
      select 1 from public.group_members
      where user_id = auth.uid() and player_id = players.id
    )
  );

-- group_members: members see who is in; only admins add/remove/promote.
create policy group_members_select_member on public.group_members
  for select to authenticated using (public.is_group_member());
create policy group_members_write_admin on public.group_members
  for all to authenticated
  using (public.is_group_admin())
  with check (public.is_group_admin());

-- matches: members read, record, correct and delete (audit row expected
-- in match_corrections, enforced by the app flow in issue #5).
create policy matches_select_member on public.matches
  for select to authenticated using (public.is_group_member());
create policy matches_insert_member on public.matches
  for insert to authenticated
  with check (public.is_group_member() and recorded_by = auth.uid());
create policy matches_update_member on public.matches
  for update to authenticated
  using (public.is_group_member())
  with check (public.is_group_member());
create policy matches_delete_member on public.matches
  for delete to authenticated using (public.is_group_member());

-- match_players: same membership rule as matches.
create policy match_players_select_member on public.match_players
  for select to authenticated using (public.is_group_member());
create policy match_players_write_member on public.match_players
  for all to authenticated
  using (public.is_group_member())
  with check (public.is_group_member());

-- match_corrections: append-only for members; no update/delete policies.
create policy match_corrections_select_member on public.match_corrections
  for select to authenticated using (public.is_group_member());
create policy match_corrections_insert_member on public.match_corrections
  for insert to authenticated
  with check (public.is_group_member() and corrected_by = auth.uid());

-- ------------------------------------------------------------- standings
-- security_invoker: the view obeys the caller's RLS, so non-members and
-- anonymous clients still see nothing through it.
create view public.standings
with (security_invoker = true) as
select
  p.id as player_id,
  p.display_name,
  count(mp.match_id)::integer as matches_played,
  count(mp.match_id) filter (where mp.pair_number = m.winning_pair)::integer as wins,
  count(mp.match_id) filter (where mp.pair_number <> m.winning_pair)::integer as losses,
  case
    when count(mp.match_id) = 0 then null
    else round(
      100.0 * count(mp.match_id) filter (where mp.pair_number = m.winning_pair)
      / count(mp.match_id), 1)
  end as win_percentage
from public.players p
left join public.match_players mp on mp.player_id = p.id
left join public.matches m on m.id = mp.match_id
group by p.id, p.display_name;
