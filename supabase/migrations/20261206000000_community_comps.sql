-- Hexglass community schema: profiles, creator-owned comps, one guide per
-- comp, likes, bookmarks and reports.
--
-- Security model
--   * Clients use the publishable (anon) key only. Every table has row level
--     security on; the service-role key is never shipped in the app.
--   * A signed-in user can write only rows they own. Counters, moderation
--     state and the curated flag are not writable by clients (column grants).
--   * Likes and bookmarks are private rows; only the per-comp totals are
--     public, maintained by triggers.

create extension if not exists citext with schema extensions;

-- ── Profiles ────────────────────────────────────────────────────────────────

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  handle extensions.citext not null unique
    check (handle::text ~ '^[A-Za-z0-9_]{3,24}$'),
  display_name text not null check (char_length(display_name) between 1 and 40),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "profiles are public" on public.profiles
  for select using (true);

create policy "users update their own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant update (handle, display_name) on public.profiles to authenticated;

-- Every new auth user gets a profile with a unique placeholder handle.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  -- Random suffix; retry on the rare handle collision so sign-up never fails.
  loop
    begin
      insert into public.profiles (id, handle, display_name)
      values (
        new.id,
        'player_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
        'New player'
      );
      return new;
    exception when unique_violation then
      if exists (select 1 from public.profiles where id = new.id) then
        return new;
      end if;
    end;
  end loop;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Accounts that signed up before this migration get a profile too.
insert into public.profiles (id, handle, display_name)
select u.id, 'player_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12), 'New player'
from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id);

-- ── Comps ───────────────────────────────────────────────────────────────────

create table public.comps (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 3 and 60),
  set_number int not null check (set_number between 1 and 99),
  patch text not null check (patch ~ '^[0-9]{1,2}\.[0-9]{1,2}$'),
  archetype text not null check (
    archetype in ('slow_roll_5', 'slow_roll_6', 'slow_roll_7', 'fast_8', 'fast_9', 'vertical', 'flex')
  ),
  primary_trait_id text not null check (char_length(primary_trait_id) between 1 and 64),
  primary_carry_id text not null check (char_length(primary_carry_id) between 1 and 64),
  -- [{"unit_id","role","star_target","item_ids":[..]}], the creator's picks.
  units jsonb not null check (
    jsonb_typeof(units) = 'array'
    and jsonb_array_length(units) between 1 and 12
    and pg_column_size(units) <= 8192
  ),
  -- [{"trait_id","active_units"}]
  traits jsonb not null default '[]'::jsonb check (
    jsonb_typeof(traits) = 'array'
    and jsonb_array_length(traits) <= 16
    and pg_column_size(traits) <= 2048
  ),
  -- Units a board must field to count as a game of this comp.
  core_unit_ids text[] not null check (cardinality(core_unit_ids) between 1 and 12),
  -- Derived from `units` by trigger; indexed for "comps with this unit".
  unit_ids text[] not null default '{}',
  visibility text not null default 'public'
    check (visibility in ('public', 'unlisted', 'private')),
  -- Not client-writable (see column grants).
  is_curated boolean not null default false,
  is_hidden boolean not null default false,
  like_count int not null default 0 check (like_count >= 0),
  bookmark_count int not null default 0 check (bookmark_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index comps_owner_idx on public.comps (owner_id);
create index comps_unit_ids_idx on public.comps using gin (unit_ids);
create index comps_browse_idx on public.comps (like_count desc, created_at desc)
  where visibility = 'public' and not is_hidden;
create index comps_patch_idx on public.comps (set_number, patch);

alter table public.comps enable row level security;

-- Table reads return public comps and your own. Unlisted comps cannot be
-- listed; they are fetched one at a time by id through `shared_comp`.
create policy "visible comps are readable" on public.comps
  for select using (
    (visibility = 'public' and not is_hidden)
    or owner_id = (select auth.uid())
  );

create policy "users create their own comps" on public.comps
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "users update their own comps" on public.comps
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "users delete their own comps" on public.comps
  for delete to authenticated
  using (owner_id = (select auth.uid()));

revoke all on public.comps from anon, authenticated;
grant select on public.comps to anon, authenticated;
grant delete on public.comps to authenticated;
grant insert (
  name, set_number, patch, archetype, primary_trait_id, primary_carry_id,
  units, traits, core_unit_ids, visibility
) on public.comps to authenticated;
grant update (
  name, set_number, patch, archetype, primary_trait_id, primary_carry_id,
  units, traits, core_unit_ids, visibility
) on public.comps to authenticated;

-- Validates each unit entry, derives `unit_ids`, checks that core units are
-- on the board, stamps `updated_at`, and rate-limits creation.
create function public.comps_before_write() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  entry jsonb;
  ids text[] := '{}';
  recent int;
  total int;
begin
  for entry in select value from jsonb_array_elements(new.units) loop
    if jsonb_typeof(entry) <> 'object'
      or jsonb_typeof(entry -> 'unit_id') is distinct from 'string'
      or char_length(entry ->> 'unit_id') not between 1 and 64
      or coalesce(entry ->> 'role', '') not in ('', 'carry', 'tank', 'support')
      or jsonb_typeof(coalesce(entry -> 'star_target', '0'::jsonb)) <> 'number'
      or coalesce((entry ->> 'star_target')::numeric, 0) not in (0, 1, 2, 3)
      or jsonb_typeof(coalesce(entry -> 'item_ids', '[]'::jsonb)) <> 'array'
      or jsonb_array_length(coalesce(entry -> 'item_ids', '[]'::jsonb)) > 3
    then
      raise exception 'invalid unit entry' using errcode = '22023';
    end if;
    if exists (
      select 1 from jsonb_array_elements(coalesce(entry -> 'item_ids', '[]'::jsonb)) as i(v)
      where jsonb_typeof(i.v) <> 'string' or char_length(i.v #>> '{}') not between 1 and 64
    ) then
      raise exception 'invalid item id' using errcode = '22023';
    end if;
    if (entry ->> 'unit_id') = any (ids) then
      raise exception 'duplicate unit' using errcode = '22023';
    end if;
    ids := ids || (entry ->> 'unit_id');
  end loop;

  if not (new.core_unit_ids <@ ids) then
    raise exception 'core units must be on the board' using errcode = '22023';
  end if;
  if not (new.primary_carry_id = any (ids)) then
    raise exception 'primary carry must be on the board' using errcode = '22023';
  end if;

  new.unit_ids := ids;
  new.name := btrim(new.name);

  if tg_op = 'INSERT' then
    select count(*) filter (where created_at > now() - interval '1 day'), count(*)
      into recent, total
      from public.comps where owner_id = new.owner_id;
    if recent >= 20 or total >= 200 then
      raise exception 'comp limit reached' using errcode = '54000';
    end if;
  else
    new.updated_at := now();
  end if;
  return new;
end;
$$;

create trigger comps_before_write
  before insert or update on public.comps
  for each row execute function public.comps_before_write();

-- True when the caller may open this comp given its id: public and unlisted
-- comps that are not hidden, and the caller's own. Used by the share-link
-- functions and by the like / bookmark / report rules.
create function public.comp_is_readable(target uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.comps c
    where c.id = target
      and (
        (c.visibility in ('public', 'unlisted') and not c.is_hidden)
        or c.owner_id = (select auth.uid())
      )
  );
$$;

-- Share links: one comp by id, including unlisted ones.
create function public.shared_comp(target uuid) returns setof public.comps
language sql stable security definer set search_path = ''
as $$
  select c.* from public.comps c
  where c.id = target and public.comp_is_readable(target);
$$;

revoke all on function public.comp_is_readable(uuid) from public;
revoke all on function public.shared_comp(uuid) from public;
grant execute on function public.comp_is_readable(uuid) to anon, authenticated;
grant execute on function public.shared_comp(uuid) to anon, authenticated;

-- ── Guides: one per comp ────────────────────────────────────────────────────

create table public.comp_guides (
  comp_id uuid primary key references public.comps (id) on delete cascade,
  tempo_window text not null default '' check (char_length(tempo_window) <= 200),
  item_holder text not null default '' check (char_length(item_holder) <= 200),
  starting_board text[] not null default '{}',
  item_priority text[] not null default '{}',
  tips text[] not null default '{}',
  unlock_notes text[] not null default '{}',
  opener_tips text[] not null default '{}',
  holder_chains text[] not null default '{}',
  max_cap_tips text[] not null default '{}',
  -- The comp's patch when the guide was last edited, to flag stale guides.
  written_for_patch text not null default '',
  updated_at timestamptz not null default now(),
  check (
    cardinality(starting_board) <= 12 and cardinality(item_priority) <= 12
    and cardinality(tips) <= 12 and cardinality(unlock_notes) <= 12
    and cardinality(opener_tips) <= 12 and cardinality(holder_chains) <= 12
    and cardinality(max_cap_tips) <= 12
  ),
  check (
    char_length(array_to_string(
      starting_board || item_priority || tips || unlock_notes
        || opener_tips || holder_chains || max_cap_tips, ''
    )) <= 6000
  )
);

alter table public.comp_guides enable row level security;

create policy "guides follow their comp" on public.comp_guides
  for select using (
    exists (select 1 from public.comps c where c.id = comp_id)
  );

create policy "owners write their comp's guide" on public.comp_guides
  for insert to authenticated
  with check (
    exists (
      select 1 from public.comps c
      where c.id = comp_id and c.owner_id = (select auth.uid())
    )
  );

create policy "owners edit their comp's guide" on public.comp_guides
  for update to authenticated
  using (
    exists (
      select 1 from public.comps c
      where c.id = comp_id and c.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.comps c
      where c.id = comp_id and c.owner_id = (select auth.uid())
    )
  );

create policy "owners delete their comp's guide" on public.comp_guides
  for delete to authenticated
  using (
    exists (
      select 1 from public.comps c
      where c.id = comp_id and c.owner_id = (select auth.uid())
    )
  );

revoke all on public.comp_guides from anon, authenticated;
grant select on public.comp_guides to anon, authenticated;
grant insert, delete on public.comp_guides to authenticated;
grant update (
  tempo_window, item_holder, starting_board, item_priority, tips,
  unlock_notes, opener_tips, holder_chains, max_cap_tips, written_for_patch
) on public.comp_guides to authenticated;

create function public.shared_comp_guide(target uuid) returns setof public.comp_guides
language sql stable security definer set search_path = ''
as $$
  select g.* from public.comp_guides g
  where g.comp_id = target and public.comp_is_readable(target);
$$;

revoke all on function public.shared_comp_guide(uuid) from public;
grant execute on function public.shared_comp_guide(uuid) to anon, authenticated;

create function public.touch_updated_at() returns trigger
language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger comp_guides_touch
  before update on public.comp_guides
  for each row execute function public.touch_updated_at();

-- ── Likes and bookmarks ─────────────────────────────────────────────────────

create table public.comp_likes (
  comp_id uuid not null references public.comps (id) on delete cascade,
  user_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comp_id, user_id)
);

create table public.comp_bookmarks (
  comp_id uuid not null references public.comps (id) on delete cascade,
  user_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comp_id, user_id)
);

create index comp_likes_user_idx on public.comp_likes (user_id);
create index comp_likes_recent_idx on public.comp_likes (created_at desc);
create index comp_bookmarks_user_idx on public.comp_bookmarks (user_id);

alter table public.comp_likes enable row level security;
alter table public.comp_bookmarks enable row level security;

create policy "users see their own likes" on public.comp_likes
  for select to authenticated using (user_id = (select auth.uid()));

-- The comp must be one the user can read; liking your own comp is not allowed.
create policy "users like readable comps" on public.comp_likes
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and public.comp_is_readable(comp_id)
    and not exists (
      select 1 from public.comps c
      where c.id = comp_id and c.owner_id = (select auth.uid())
    )
  );

create policy "users remove their own likes" on public.comp_likes
  for delete to authenticated using (user_id = (select auth.uid()));

create policy "users see their own bookmarks" on public.comp_bookmarks
  for select to authenticated using (user_id = (select auth.uid()));

create policy "users bookmark readable comps" on public.comp_bookmarks
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and public.comp_is_readable(comp_id)
  );

create policy "users remove their own bookmarks" on public.comp_bookmarks
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.comp_likes, public.comp_bookmarks from anon, authenticated;
grant select, delete on public.comp_likes, public.comp_bookmarks to authenticated;
grant insert (comp_id) on public.comp_likes, public.comp_bookmarks to authenticated;

create function public.bump_comp_counter() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  delta int := case tg_op when 'INSERT' then 1 else -1 end;
  target uuid := case tg_op when 'INSERT' then new.comp_id else old.comp_id end;
begin
  if tg_table_name = 'comp_likes' then
    update public.comps set like_count = greatest(like_count + delta, 0)
      where id = target;
  else
    update public.comps set bookmark_count = greatest(bookmark_count + delta, 0)
      where id = target;
  end if;
  return null;
end;
$$;

create trigger comp_likes_count
  after insert or delete on public.comp_likes
  for each row execute function public.bump_comp_counter();

create trigger comp_bookmarks_count
  after insert or delete on public.comp_bookmarks
  for each row execute function public.bump_comp_counter();

-- Counter updates must not move `updated_at`.
create or replace function public.comps_before_write_guard() returns trigger
language plpgsql set search_path = ''
as $$
begin
  if new.like_count is distinct from old.like_count
    or new.bookmark_count is distinct from old.bookmark_count then
    new.updated_at := old.updated_at;
  end if;
  return new;
end;
$$;

create trigger comps_zz_counter_guard
  before update on public.comps
  for each row execute function public.comps_before_write_guard();

-- Trending: public comps ranked by likes in the last `days` days.
create function public.trending_comps(days int default 7, max_rows int default 50)
returns table (comp_id uuid, recent_likes bigint)
language sql stable security definer set search_path = ''
as $$
  select l.comp_id, count(*) as recent_likes
  from public.comp_likes l
  join public.comps c on c.id = l.comp_id
  where l.created_at > now() - make_interval(days => least(greatest(days, 1), 30))
    and c.visibility = 'public' and not c.is_hidden
  group by l.comp_id
  order by recent_likes desc, l.comp_id
  limit least(greatest(max_rows, 1), 100);
$$;

revoke all on function public.trending_comps(int, int) from public;
grant execute on function public.trending_comps(int, int) to anon, authenticated;

-- ── Reports ─────────────────────────────────────────────────────────────────

create table public.comp_reports (
  id bigint generated always as identity primary key,
  comp_id uuid not null references public.comps (id) on delete cascade,
  reporter_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 3 and 500),
  created_at timestamptz not null default now(),
  unique (comp_id, reporter_id)
);

alter table public.comp_reports enable row level security;

-- Reports are write-only for clients; moderators read them with the
-- service-role key from the dashboard.
create policy "users report readable comps" on public.comp_reports
  for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and public.comp_is_readable(comp_id)
  );

revoke all on public.comp_reports from anon, authenticated;
grant insert (comp_id, reason) on public.comp_reports to authenticated;

-- Trigger functions are not callable through the API.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.comps_before_write() from public, anon, authenticated;
revoke all on function public.bump_comp_counter() from public, anon, authenticated;
