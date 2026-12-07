-- Comp visibility and the accompanying guide must commit together.
create function public.update_comp_and_guide(
  target uuid, comp_data jsonb, guide_data jsonb
) returns setof public.comps
language plpgsql security invoker set search_path = ''
as $$
declare
  draft public.comps := jsonb_populate_record(null::public.comps, comp_data);
  guide public.comp_guides := jsonb_populate_record(null::public.comp_guides, guide_data);
  saved public.comps;
begin
  update public.comps set
    name = draft.name, set_number = draft.set_number, patch = draft.patch,
    archetype = draft.archetype, primary_trait_id = draft.primary_trait_id,
    primary_carry_id = draft.primary_carry_id, units = draft.units,
    traits = draft.traits, core_unit_ids = draft.core_unit_ids,
    visibility = draft.visibility
  where id = target and owner_id = (select auth.uid())
  returning * into saved;
  if not found then return; end if;

  insert into public.comp_guides (
    comp_id, tempo_window, item_holder, starting_board, item_priority, tips,
    unlock_notes, opener_tips, holder_chains, max_cap_tips, written_for_patch
  ) values (
    saved.id, guide.tempo_window, guide.item_holder, guide.starting_board,
    guide.item_priority, guide.tips, guide.unlock_notes, guide.opener_tips,
    guide.holder_chains, guide.max_cap_tips, saved.patch
  ) on conflict (comp_id) do update set
    tempo_window = excluded.tempo_window, item_holder = excluded.item_holder,
    starting_board = excluded.starting_board, item_priority = excluded.item_priority,
    tips = excluded.tips, unlock_notes = excluded.unlock_notes,
    opener_tips = excluded.opener_tips, holder_chains = excluded.holder_chains,
    max_cap_tips = excluded.max_cap_tips, written_for_patch = excluded.written_for_patch;
  return next saved;
end;
$$;

revoke all on function public.update_comp_and_guide(uuid, jsonb, jsonb) from public, anon;
grant execute on function public.update_comp_and_guide(uuid, jsonb, jsonb) to authenticated;
