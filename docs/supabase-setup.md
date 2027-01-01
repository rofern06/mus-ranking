# Supabase setup (one-time, done by the project owner)

The app code never contains keys. The owner creates the Supabase project and
shares only the two public values (project URL + anon key) through a secure
channel; the `service_role` key and the database password stay with the
owner and are never needed by the app or by this repo.

## 1. Create the project

1. Go to https://supabase.com and sign in (GitHub login works).
2. **New project**: name `mus-ranking`, region closest to the group
   (e.g. West EU / Ireland or Central EU / Frankfurt), free plan.
3. Set a database password and save it in your password manager. It is not
   needed for the app; do not paste it into chat or into this repo.

## 2. Create the schema

1. In the project, open **SQL Editor → New query**.
2. Paste the whole content of
   `supabase/migrations/20270101210000_initial_schema.sql` and run it.
3. Check **Table Editor**: `players`, `group_members`, `matches`,
   `match_players`, `match_corrections` exist, each with RLS enabled.

## 3. Enable email-link auth

1. **Authentication → Providers → Email**: enable it, and enable
   "Email link" / magic link sign-in. Disable password sign-ups if the
   dashboard offers the toggle, so accounts are email-link only.
2. **Authentication → URL Configuration**: set the Site URL to the app URL
   once the app is deployed (issue #2/#3); add `http://localhost:5173` as a
   redirect URL for local development.

## 4. Bootstrap the first admin (you)

1. Sign in to the app once with your email link (or create your user under
   **Authentication → Users → Add user** with your email).
2. In the SQL editor, run (replace the email):

```sql
insert into public.players (display_name) values ('rober')
returning id;

insert into public.group_members (user_id, player_id, role)
select u.id, p.id, 'admin'
from auth.users u, public.players p
where u.email = 'YOUR-EMAIL@example.com'
  and lower(p.display_name) = 'rober';
```

3. Add the rest of the group the same way (player row + member row with
   role `member`), or from the app once issue #2 lands. Each person signs
   in with the email their member row points to.

## 5. Hand over the public configuration

From **Project Settings → API**, share through a secure channel (not in
this public repo, not in an issue):

- **Project URL** — `https://<project-ref>.supabase.co`
- **anon public key** — safe for browsers *because* RLS blocks everything
  for non-members, but still kept out of git; it goes in `.env` locally and
  in the hosting provider's environment variables (see `.env.example`).

Never share: `service_role` key, database password, or JWT secret. If one
of those ever leaks, rotate it in Project Settings before anything else.

## 6. Verify the acceptance test of issue #1

With only the anon key and no login, this must return an error or an empty
result, and the insert must be rejected:

```bash
curl "$VITE_SUPABASE_URL/rest/v1/matches" \
  -H "apikey: $VITE_SUPABASE_ANON_KEY" \
  -H "Authorization: Bearer $VITE_SUPABASE_ANON_KEY"
```
