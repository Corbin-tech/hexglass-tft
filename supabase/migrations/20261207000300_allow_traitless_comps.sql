alter table public.comps
  drop constraint comps_primary_trait_id_check,
  add constraint comps_primary_trait_id_check check (char_length(primary_trait_id) <= 64);
