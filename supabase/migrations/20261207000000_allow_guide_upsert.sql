-- PostgREST assigns every payload column on conflict, including comp_id.
-- Keep the key immutable while allowing an upsert to assign the same value.
create function public.keep_comp_guide_key() returns trigger
language plpgsql set search_path = ''
as $$
begin
  if new.comp_id is distinct from old.comp_id then
    raise exception 'A guide cannot move to another comp' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger comp_guides_keep_key
  before update on public.comp_guides
  for each row execute function public.keep_comp_guide_key();

grant update (comp_id) on public.comp_guides to authenticated;
revoke all on function public.keep_comp_guide_key() from public, anon, authenticated;
