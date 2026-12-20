begin;

-- Public signup always creates a resident. Role and agency never come from user metadata.
create function public.create_resident_profile()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, nama_tampilan, role)
  values (
    new.id,
    coalesce(nullif(btrim(new.raw_user_meta_data ->> 'nama_tampilan'), ''), 'Warga'),
    'masyarakat'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function public.create_resident_profile() from public, anon, authenticated;

create trigger on_auth_user_insert_profile
after insert on auth.users
for each row execute function public.create_resident_profile();

-- Preserve existing names and roles.
insert into public.profiles (id, nama_tampilan, role)
select id, coalesce(nullif(btrim(raw_user_meta_data ->> 'nama_tampilan'), ''), 'Warga'), 'masyarakat'
from auth.users
on conflict (id) do nothing;

grant update (nama_tampilan) on public.profiles to authenticated;

create policy profiles_update_own_name
on public.profiles for update to authenticated
using ((select auth.uid()) = id and role = 'masyarakat')
with check ((select auth.uid()) = id and role = 'masyarakat');

commit;
