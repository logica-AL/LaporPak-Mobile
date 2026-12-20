begin;

alter table public.categories add column is_active boolean not null default false;
alter table public.reports add column legacy_category_id bigint references public.categories (id) on delete restrict;

insert into public.categories (nama, is_active) values
  ('Jalan', true), ('Fasilitas Umum', true), ('Lainnya', true)
on conflict (nama) do update set is_active = excluded.is_active;

-- Keep legacy category rows and move their reports to the corresponding active category.
update public.reports as r
set category_id = target.id, legacy_category_id = r.category_id
from public.categories as source
join public.categories as target on target.nama = case
  when source.nama in ('Jalan Berlubang', 'Rambu/Marka') then 'Jalan'
  when source.nama in ('Lampu PJU Mati', 'Drainase Tersumbat', 'Fasilitas Taman') then 'Fasilitas Umum'
  else 'Lainnya'
end
where r.category_id = source.id and not source.is_active;

create or replace function public.list_report_categories()
returns table (id bigint, name text)
language sql stable security definer set search_path = ''
as $$
  select c.id, c.nama from public.categories as c
  where c.is_active and (select public.is_lapor_resident())
  order by case c.nama when 'Jalan' then 1 when 'Fasilitas Umum' then 2 else 3 end, c.nama;
$$;

create function public.require_active_report_category()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.categories where id = new.category_id and is_active
  ) then
    raise exception 'lapor_category_inactive' using errcode = '22023';
  end if;
  return new;
end;
$$;

revoke all on function public.require_active_report_category() from public, anon, authenticated;

create trigger report_category_active
before insert or update of category_id on public.reports
for each row execute function public.require_active_report_category();

commit;
