-- jsonb_populate_record sets a key that the payload leaves out to NULL, not
-- to the column default. A partial payload then broke a not-null column with
-- an opaque 23502. A missing key now keeps the stored value, and a new guide
-- takes the column default.
create or replace function public.update_comp_and_guide(
  target uuid, comp_data jsonb, guide_data jsonb
) returns setof public.comps
language plpgsql security invoker set search_path = ''
as $$
declare
  draft public.comps := jsonb_populate_record(null::public.comps, comp_data);
  guide public.comp_guides := jsonb_populate_record(null::public.comp_guides, guide_data);
  saved public.comps;
begin
  update public.comps c set
    name = coalesce(draft.name, c.name),
    set_number = coalesce(draft.set_number, c.set_number),
    patch = coalesce(draft.patch, c.patch),
    archetype = coalesce(draft.archetype, c.archetype),
    primary_trait_id = coalesce(draft.primary_trait_id, c.primary_trait_id),
    primary_carry_id = coalesce(draft.primary_carry_id, c.primary_carry_id),
    units = coalesce(draft.units, c.units),
    traits = coalesce(draft.traits, c.traits),
    core_unit_ids = coalesce(draft.core_unit_ids, c.core_unit_ids),
    visibility = coalesce(draft.visibility, c.visibility)
  where c.id = target and c.owner_id = (select auth.uid())
  returning * into saved;
  if not found then return; end if;

  insert into public.comp_guides as g (
    comp_id, tempo_window, item_holder, starting_board, item_priority, tips,
    unlock_notes, opener_tips, holder_chains, max_cap_tips, written_for_patch
  ) values (
    saved.id,
    coalesce(guide.tempo_window, ''),
    coalesce(guide.item_holder, ''),
    coalesce(guide.starting_board, '{}'),
    coalesce(guide.item_priority, '{}'),
    coalesce(guide.tips, '{}'),
    coalesce(guide.unlock_notes, '{}'),
    coalesce(guide.opener_tips, '{}'),
    coalesce(guide.holder_chains, '{}'),
    coalesce(guide.max_cap_tips, '{}'),
    saved.patch
  ) on conflict (comp_id) do update set
    tempo_window = coalesce(guide.tempo_window, g.tempo_window),
    item_holder = coalesce(guide.item_holder, g.item_holder),
    starting_board = coalesce(guide.starting_board, g.starting_board),
    item_priority = coalesce(guide.item_priority, g.item_priority),
    tips = coalesce(guide.tips, g.tips),
    unlock_notes = coalesce(guide.unlock_notes, g.unlock_notes),
    opener_tips = coalesce(guide.opener_tips, g.opener_tips),
    holder_chains = coalesce(guide.holder_chains, g.holder_chains),
    max_cap_tips = coalesce(guide.max_cap_tips, g.max_cap_tips),
    written_for_patch = excluded.written_for_patch;
  return next saved;
end;
$$;

revoke all on function public.update_comp_and_guide(uuid, jsonb, jsonb) from public, anon;
grant execute on function public.update_comp_and_guide(uuid, jsonb, jsonb) to authenticated;
