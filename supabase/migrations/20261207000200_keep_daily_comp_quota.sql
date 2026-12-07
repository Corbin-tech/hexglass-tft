create table public.comp_creation_quota (
  owner_id uuid primary key references public.profiles (id) on delete cascade,
  created_times timestamptz[] not null check (cardinality(created_times) <= 20)
);

alter table public.comp_creation_quota enable row level security;
revoke all on public.comp_creation_quota from public, anon, authenticated;

create function public.record_comp_creation() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  cutoff timestamptz := now() - interval '1 day';
begin
  -- The per-owner row serializes concurrent inserts. Failed comp inserts
  -- roll this write back; deleting an existing comp does not.
  insert into public.comp_creation_quota as quota (owner_id, created_times)
  values (new.owner_id, array[now()])
  on conflict (owner_id) do update
    set created_times = array(
      select t from unnest(quota.created_times) as t where t > cutoff
    ) || excluded.created_times
    where (select count(*) from unnest(quota.created_times) as t where t > cutoff) < 20;
  if not found then
    raise exception 'comp limit reached' using errcode = '54000';
  end if;
  return new;
end;
$$;

revoke all on function public.record_comp_creation() from public, anon, authenticated;

do $$
begin
  lock table public.comps in share row exclusive mode;
  insert into public.comp_creation_quota (owner_id, created_times)
    select owner_id, (array_agg(created_at order by created_at desc))[1:20]
    from public.comps where created_at > now() - interval '1 day'
    group by owner_id;
  create trigger comps_00_record_creation
    before insert on public.comps
    for each row execute function public.record_comp_creation();
end;
$$;
