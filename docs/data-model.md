# Data model (issue #1)

Schema: [`supabase/migrations/20270101210000_initial_schema.sql`](../supabase/migrations/20270101210000_initial_schema.sql).
Setup steps: [`docs/supabase-setup.md`](supabase-setup.md).

## Tables

- **`players`** — people who can appear in a match. A player does not need
  an account: guests and occasional players exist in the group. Names are
  unique case-insensitively. Players are deactivated (`is_active`), never
  deleted from the app, so history cannot be orphaned.
- **`group_members`** — Supabase Auth users (email-link accounts, issue #2)
  allowed into the shared ranking. Each member optionally links to their
  `players` row and has a role: `member` or `admin`.
- **`matches`** — one match: `played_on` date (defaults to today, editable),
  `winning_pair` (1 or 2), optional score in games for both pairs (the
  winner must lead, checked in the database), notes, and who recorded it.
- **`match_players`** — the four seats of a match: pair 1 slots 1–2 and
  pair 2 slots 1–2. The same player cannot occupy two seats, and a deferred
  trigger rejects any transaction that leaves a match with other than
  exactly four players.
- **`match_corrections`** — append-only audit log. Before a match is edited
  or deleted (issue #5) the app stores a JSON snapshot of how it was, who
  corrected it and why. Rows cannot be updated or deleted through the API.

## View

- **`standings`** — per player: matches, wins, losses, win percentage.
  Recent streak is computed in the app from match history (issue #4), since
  it depends on ordering. The view uses `security_invoker`, so it obeys the
  caller's row-level security.

## Security (row-level security)

- **Anonymous clients: nothing.** No policies exist for the `anon` role, so
  an unauthenticated request cannot read or insert matches. This is the
  acceptance test of issue #1.
- **Authenticated non-members: nothing.** Every policy requires a row in
  `group_members` for `auth.uid()`.
- **Members** read everything, add players, and record, edit or delete
  matches (with an audit row for corrections). A match can only be recorded
  as yourself (`recorded_by = auth.uid()`).
- **Admins** additionally manage `group_members` (invite/remove/promote).
- The first admin is bootstrapped once from the Supabase SQL editor, which
  runs outside RLS — see the setup doc. The `service_role` key is never used
  by the app and never enters this repo.

## Recording a match (one transaction)

```sql
insert into public.matches (played_on, winning_pair, recorded_by)
values (current_date, 1, auth.uid())
returning id;
-- then four rows into public.match_players with that match_id:
-- (pair_number, slot, player_id) = (1,1,A), (1,2,B), (2,1,C), (2,2,D)
```

From the client this is two inserts; if the seats fail, the deferred trigger
rolls the match back with them.
