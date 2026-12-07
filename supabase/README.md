# Hexglass community database (Supabase)

Hosted Postgres for the parts of Hexglass that cross machines: profiles,
creator-owned comps, one guide per comp, likes, bookmarks and reports. Match
data and stats stay in the local SQLite database.

## Security model

- The app ships only the project URL and the publishable (anon) key. The
  service-role key bypasses every rule below; it is for the dashboard and
  maintenance scripts only and must never be committed or bundled.
- Row level security is on for every table. A signed-in user can write only
  rows they own.
- Like and bookmark totals, `is_curated` and `is_hidden` are not writable by
  clients (column-level grants). Totals are kept by triggers.
- Unlisted comps never appear in table reads. They are opened one at a time
  by id through `shared_comp` / `shared_comp_guide` (share links).
- Likes and bookmarks are private rows; only per-comp totals are public.
- Reports are insert-only for clients. Moderators read them in the dashboard
  and hide a comp by setting `is_hidden`.
- Limits: 20 new comps per day and 200 in total per account; one like, one
  bookmark and one report per user per comp; no liking your own comp.
- Sign-in is passwordless (Discord, or a one-time code by email), handled by
  Supabase Auth. Hexglass stores no passwords.

## Apply

```sh
supabase link --project-ref <project-ref>
supabase db push
```

Or paste `migrations/*.sql` in order into the dashboard SQL editor.

## Test

```sh
supabase/tests/run.sh
```

Needs Docker. It applies the migrations to a throwaway Postgres with a small
stand-in for Supabase's `auth` schema and roles, then checks the access rules
as an anonymous visitor, an owner and another signed-in user.
