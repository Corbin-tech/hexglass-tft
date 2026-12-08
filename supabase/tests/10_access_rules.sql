-- Access-rule tests. Each check raises on failure; the run prints
-- "ALL ACCESS RULE TESTS PASSED" at the end.
\set ON_ERROR_STOP on

create function pg_temp.expect_fail(sql text, label text) returns void
language plpgsql as $$
begin
  begin
    execute sql;
  exception when others then
    return;
  end;
  raise exception 'expected failure but succeeded: %', label;
end;
$$;

create function pg_temp.expect_rows(sql text, want bigint, label text) returns void
language plpgsql as $$
declare got bigint;
begin
  execute 'select count(*) from (' || sql || ') q' into got;
  if got <> want then
    raise exception '%: expected % rows, got %', label, want, got;
  end if;
end;
$$;

-- Like expect_rows for statements that RLS filters to zero affected rows.
create function pg_temp.expect_affected(sql text, want bigint, label text) returns void
language plpgsql as $$
declare got bigint;
begin
  execute sql;
  get diagnostics got = row_count;
  if got <> want then
    raise exception '%: expected % affected rows, got %', label, want, got;
  end if;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000000b');

-- Alice signed up before the migration (see run.sh) and was backfilled.
select pg_temp.expect_rows('select 1 from public.profiles', 2, 'profile per user');

\set alice '00000000-0000-0000-0000-00000000000a'
\set bob '00000000-0000-0000-0000-00000000000b'
\set units '[{"unit_id":"TFT19_Sona","role":"carry","star_target":2,"item_ids":["TFT_Item_BlueBuff"]},{"unit_id":"TFT19_Braum","role":"tank"}]'

-- ── Anonymous visitors: read only ──
set role anon;
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Anon comp',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'anon insert comp');
select pg_temp.expect_fail($$update public.profiles set display_name = 'x'$$, 'anon update profile');
select pg_temp.expect_fail($$select * from public.comp_likes$$, 'anon read likes');
select pg_temp.expect_fail($$select * from public.comp_reports$$, 'anon read reports');
reset role;


-- ── Alice creates comps ──
set role authenticated;
select set_config('request.jwt.claim.sub', :'alice', false);

insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids,visibility)
values
  ('  Sona public ',19,'19.1','fast_9','TFT19_Trait','TFT19_Sona', :'units'::jsonb,'{TFT19_Sona}','public'),
  ('Sona private',19,'19.1','fast_9','TFT19_Trait','TFT19_Sona', :'units'::jsonb,'{TFT19_Sona}','private'),
  ('Sona unlisted',19,'19.1','fast_9','TFT19_Trait','TFT19_Sona', :'units'::jsonb,'{TFT19_Sona}','unlisted');

select pg_temp.expect_rows($$select 1 from public.comps where name = 'Sona public' and unit_ids = '{TFT19_Sona,TFT19_Braum}'$$, 1, 'name trimmed, unit_ids derived');
select pg_temp.expect_rows($$select 1 from public.comps where owner_id = auth.uid()$$, 3, 'owner defaulted');

-- A solo carry has no shared trait; the editor sends an empty trait id.
update public.comps
set primary_trait_id = '', units = '[{"unit_id":"TFT19_Sona"}]', traits = '[]'
where name = 'Sona private';
select pg_temp.expect_rows(
  $$select 1 from public.comps where name = 'Sona private' and primary_trait_id = '' and unit_ids = '{TFT19_Sona}'$$,
  1, 'solo carry without a shared trait saves');

-- Client cannot set protected columns or another owner.
select pg_temp.expect_fail(
  $$insert into public.comps (owner_id,name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('00000000-0000-0000-0000-00000000000b','Spoofed',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'spoof owner');
select pg_temp.expect_fail($$update public.comps set like_count = 999$$, 'set like_count');
select pg_temp.expect_fail($$update public.comps set is_curated = true$$, 'set is_curated');
select pg_temp.expect_fail($$update public.comps set is_hidden = false$$, 'set is_hidden');

-- Payload validation.
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Bad core',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Ahri}')$$,
  'core unit not on board');
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Four items',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona","item_ids":["a","b","c","d"]}]','{TFT19_Sona}')$$,
  'four items');
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Dup unit',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"},{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'duplicate unit');
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Bad role',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona","role":"admin"}]','{TFT19_Sona}')$$,
  'bad role');
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Bad archetype',19,'19.1','nope','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'bad archetype');

-- One guide per comp.
insert into public.comp_guides (comp_id, tips, written_for_patch)
  select id, '{"Slam Blue Buff"}', '19.1' from public.comps where name = 'Sona public';
insert into public.comp_guides (comp_id, tips, written_for_patch)
  select id, '{"Slam Blue Buff early"}', '19.1' from public.comps where name = 'Sona public'
  on conflict (comp_id) do update
    set comp_id = excluded.comp_id, tips = excluded.tips, written_for_patch = excluded.written_for_patch;
select pg_temp.expect_rows(
  $$select 1 from public.comp_guides where tips = '{"Slam Blue Buff early"}'$$,
  1, 'owner upsert edits guide');
select id as other_owned_id from public.comps where name = 'Sona private' \gset
select pg_temp.expect_fail(
  format($$update public.comp_guides set comp_id = %L$$, :'other_owned_id'),
  'owner cannot move guide to another owned comp');
select pg_temp.expect_fail(
  $$insert into public.comp_guides (comp_id) select id from public.comps where name = 'Sona public'$$,
  'second guide');

-- Alice cannot like her own comp; she can bookmark it.
select pg_temp.expect_fail(
  $$insert into public.comp_likes (comp_id) select id from public.comps where name = 'Sona public'$$,
  'self like');
insert into public.comp_bookmarks (comp_id) select id from public.comps where name = 'Sona public';

-- ── Bob ──
select set_config('request.jwt.claim.sub', :'bob', false);

select pg_temp.expect_rows($$select 1 from public.comps$$, 1, 'bob lists public comps only');
reset role;
select id as unlisted_id from public.comps where name = 'Sona unlisted' \gset
select id as private_id from public.comps where name = 'Sona private' \gset
insert into public.comp_guides (comp_id, tips) values (:'unlisted_id', '{"Unlisted tip"}'), (:'private_id', '{"Private tip"}');
select to_jsonb(c) as publish_draft from public.comps c where c.id = :'private_id' \gset
select to_jsonb(g) as publish_guide from public.comp_guides g where g.comp_id = :'private_id' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'alice', false);
select pg_temp.expect_fail(format(
  $$select public.update_comp_and_guide(%L, %L::jsonb || '{"visibility":"public"}', %L::jsonb || '{"tips":null}')$$,
  :'private_id', :'publish_draft', :'publish_guide'
), 'publish rolls back if the guide fails');
select pg_temp.expect_rows(format(
  $$select 1 from public.comps where id = %L and visibility = 'private'$$, :'private_id'
), 1, 'failed guide update leaves the comp private');
reset role;
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select pg_temp.expect_rows(format(
  $$select 1 from public.shared_comp_guide(%L)$$, :'private_id'
), 0, 'the old guide stays private after failed publication');
select pg_temp.expect_fail(format(
  $$select public.update_comp_and_guide(%L, %L, %L)$$, :'private_id', :'publish_draft', :'publish_guide'
), 'anon cannot call update RPC');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', :'alice', false);
select pg_temp.expect_rows(format(
  $$select 1 from public.update_comp_and_guide(%L, %L::jsonb || '{"visibility":"public"}', %L::jsonb || '{"tips":["New public guide"]}')$$,
  :'private_id', :'publish_draft', :'publish_guide'
), 1, 'owner publishes comp and guide');
select set_config('request.jwt.claim.sub', :'bob', false);
select pg_temp.expect_rows(format(
  $$select 1 from public.comp_guides where comp_id = %L and tips = '{"New public guide"}'$$, :'private_id'
), 1, 'visitor reads the new guide after publication');
select pg_temp.expect_rows(format(
  $$select 1 from public.update_comp_and_guide(%L, %L, %L)$$, :'private_id', :'publish_draft', :'publish_guide'
), 0, 'non-owner cannot update via RPC');
select set_config('request.jwt.claim.sub', :'alice', false);
select public.update_comp_and_guide(:'private_id', :'publish_draft', :'publish_guide');
select set_config('request.jwt.claim.sub', :'bob', false);
select pg_temp.expect_rows(format($$select 1 from public.shared_comp(%L)$$, :'unlisted_id'), 1, 'unlisted comp by id');
select pg_temp.expect_rows(format($$select 1 from public.shared_comp_guide(%L)$$, :'unlisted_id'), 1, 'unlisted guide by id');
select pg_temp.expect_rows(format($$select 1 from public.shared_comp(%L)$$, :'private_id'), 0, 'private comp by id');
select pg_temp.expect_rows(format($$select 1 from public.shared_comp_guide(%L)$$, :'private_id'), 0, 'private guide by id');
insert into public.comp_bookmarks (comp_id) values (:'unlisted_id');
delete from public.comp_bookmarks;
select pg_temp.expect_rows($$select 1 from public.comp_guides$$, 1, 'bob sees guide of public comp');
select pg_temp.expect_rows($$select 1 from public.comp_bookmarks$$, 0, 'bob cannot see alice bookmarks');

select pg_temp.expect_affected($$update public.comps set name = 'Hijacked'$$, 0, 'bob edits alice comps');
select pg_temp.expect_affected($$delete from public.comps$$, 0, 'bob deletes alice comps');
select pg_temp.expect_affected($$update public.comp_guides set tips = '{x}'$$, 0, 'bob edits alice guide');
select pg_temp.expect_fail(
  $$insert into public.comp_guides (comp_id, tips)
    select id, '{x}' from public.comps where name = 'Sona public'
    on conflict (comp_id) do update set comp_id = excluded.comp_id, tips = excluded.tips$$,
  'bob cannot upsert alice guide');
select pg_temp.expect_fail(
  $$insert into public.comp_guides (comp_id) select id from public.comps where name = 'Sona public'$$,
  'bob writes guide on alice comp');
select pg_temp.expect_affected($$update public.profiles set display_name = 'pwned' where id <> auth.uid()$$, 0, 'bob edits alice profile');

-- Likes: once, as himself only, never on a comp he cannot read.
insert into public.comp_likes (comp_id) select id from public.comps where name = 'Sona public';
select pg_temp.expect_fail(
  $$insert into public.comp_likes (comp_id) select id from public.comps where name = 'Sona public'$$,
  'double like');
select pg_temp.expect_fail(
  $$insert into public.comp_likes (comp_id, user_id) select id, '00000000-0000-0000-0000-00000000000a' from public.comps where name = 'Sona public'$$,
  'like as someone else');
select pg_temp.expect_fail(
  format($$insert into public.comp_likes (comp_id) values (%L)$$, :'private_id'),
  'like private comp');
select pg_temp.expect_fail(
  format($$insert into public.comp_bookmarks (comp_id) values (%L)$$, :'private_id'),
  'bookmark private comp');

select pg_temp.expect_rows($$select 1 from public.comps where name = 'Sona public' and like_count = 1 and bookmark_count = 1$$, 1, 'counters');
select pg_temp.expect_rows($$select 1 from public.trending_comps()$$, 1, 'trending');

-- Reports: insert only, once per comp.
insert into public.comp_reports (comp_id, reason) select id, 'Offensive name' from public.comps where name = 'Sona public';
select pg_temp.expect_fail($$select * from public.comp_reports$$, 'read reports');
select pg_temp.expect_fail(
  $$insert into public.comp_reports (comp_id, reason) select id, 'Again' from public.comps where name = 'Sona public'$$,
  'double report');

-- Profile handle rules.
update public.profiles set handle = 'Bob_TFT', display_name = 'Bob' where id = auth.uid();
select pg_temp.expect_fail($$update public.profiles set handle = 'no spaces!' where id = auth.uid()$$, 'bad handle');
select pg_temp.expect_fail($$update public.profiles set id = '00000000-0000-0000-0000-00000000000a' where id = auth.uid()$$, 'change profile id');
select set_config('request.jwt.claim.sub', :'alice', false);
select pg_temp.expect_fail($$update public.profiles set handle = 'bob_tft' where id = auth.uid()$$, 'handle taken (case-insensitive)');

-- Unlike drops the counter; like does not move updated_at.
select set_config('request.jwt.claim.sub', :'bob', false);
delete from public.comp_likes;
select pg_temp.expect_rows($$select 1 from public.comps where name = 'Sona public' and like_count = 0 and updated_at = created_at$$, 1, 'unlike + updated_at stable');

-- Moderation: a hidden comp disappears for others, stays for its owner.
reset role;
update public.comps set is_hidden = true where name = 'Sona public';
set role authenticated;
select pg_temp.expect_rows($$select 1 from public.comps$$, 0, 'hidden comp gone for bob');
select pg_temp.expect_rows($$select 1 from public.shared_comp((select id from public.comps where name = 'Sona public'))$$, 0, 'hidden comp not shared');
select pg_temp.expect_rows($$select 1 from public.comp_guides$$, 0, 'hidden comp guide gone for bob');
select set_config('request.jwt.claim.sub', :'alice', false);
select pg_temp.expect_rows($$select 1 from public.comps$$, 3, 'owner still sees hidden comp');

-- Rate limit: 20 comps per day.
insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
  select 'Bulk ' || n,19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}'
  from generate_series(1, 17) n;
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('One too many',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'daily comp limit');

delete from public.comps where name = 'Bulk 17';
select pg_temp.expect_fail(
  $$insert into public.comps (name,set_number,patch,archetype,primary_trait_id,primary_carry_id,units,core_unit_ids)
    values ('Replacement',19,'19.1','flex','t','TFT19_Sona','[{"unit_id":"TFT19_Sona"}]','{TFT19_Sona}')$$,
  'deletion does not refund a daily creation');
select pg_temp.expect_fail($$select * from public.comp_creation_quota$$, 'quota history is private');

-- Deleting the account removes everything it owned.
reset role;
delete from auth.users where id = :'alice';
select pg_temp.expect_rows($$select 1 from public.comps$$, 0, 'cascade comps');
select pg_temp.expect_rows($$select 1 from public.comp_guides$$, 0, 'cascade guides');
select pg_temp.expect_rows($$select 1 from public.comp_reports$$, 0, 'cascade reports');
select pg_temp.expect_rows(format(
  $$select 1 from public.comp_creation_quota where owner_id = %L$$, :'alice'
), 0, 'cascade creation quota');

select 'ALL ACCESS RULE TESTS PASSED' as result;
