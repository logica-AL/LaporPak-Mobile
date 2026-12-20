begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('report-photos', 'report-photos', false, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

create unique index report_updates_photo_unique on public.report_updates (referensi_foto);

create function public.is_lapor_resident()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles where id = (select auth.uid()) and role = 'masyarakat'
  );
$$;

create function public.is_published_report_photo(p_photo text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.report_updates where referensi_foto = p_photo
  );
$$;

create policy report_photos_read on storage.objects for select to anon, authenticated
using (bucket_id = 'report-photos' and ((select auth.uid())::text = owner_id or public.is_published_report_photo(name)));

create policy report_photos_upload on storage.objects for insert to authenticated
with check (
  bucket_id = 'report-photos' and owner_id = (select auth.uid())::text
  and name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and (select public.is_lapor_resident())
);

create function public.list_report_categories()
returns table (id bigint, name text)
language sql stable security definer set search_path = ''
as $$
  select c.id, c.nama from public.categories as c
  where (select public.is_lapor_resident())
  order by c.nama;
$$;

create function public.find_similar_reports(
  p_category_id bigint, p_latitude double precision, p_longitude double precision
)
returns table (id uuid, code text, title text, location text, status public.report_status, distance_m double precision)
language sql stable security definer set search_path = ''
as $$
  with nearby as (
    select r.*,
      12742000 * asin(least(1.0, sqrt(
        power(sin(radians(r.latitude - p_latitude) / 2), 2)
        + cos(radians(p_latitude)) * cos(radians(r.latitude))
          * power(sin(radians(r.longitude - p_longitude) / 2), 2)
      ))) as distance
    from public.reports as r
    where r.category_id = p_category_id and r.status <> 'diselesaikan'
      and p_latitude between -90 and 90 and p_longitude between -180 and 180
      and (select public.is_lapor_resident())
      and exists (
        select 1 from public.report_updates as u where u.report_id = r.id and u.jenis_entri = 'laporan_awal'
      )
  )
  select r.id, 'LP-' || lpad(r.number::text, greatest(4, length(r.number::text)), '0'),
    r.judul, r.alamat_ringkas, r.status, r.distance
  from nearby as r
  where r.distance <= 30
  order by r.distance, r.id;
$$;

create function public.lock_resident_photo(p_photo text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_lapor_resident() then
    raise exception 'lapor_resident_required' using errcode = '42501';
  end if;
  perform 1 from storage.objects
  where bucket_id = 'report-photos' and name = p_photo and owner_id = auth.uid()::text
  for update;
  if not found then
    raise exception 'lapor_photo_required' using errcode = '22023';
  end if;
end;
$$;

create function public.create_resident_report(
  p_category_id bigint, p_location text, p_title text, p_note text, p_photo text,
  p_latitude double precision, p_longitude double precision, p_allow_nearby boolean default false
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_report_id uuid;
begin
  perform public.lock_resident_photo(p_photo);
  select u.report_id into v_report_id
  from public.report_updates as u
  where u.referensi_foto = p_photo and u.penulis_id = auth.uid() and u.jenis_entri = 'laporan_awal';
  if found then
    return v_report_id;
  end if;

  if p_latitude is null or not (p_latitude between -90 and 90)
     or p_longitude is null or not (p_longitude between -180 and 180)
     or nullif(btrim(p_title), '') is null or nullif(btrim(p_location), '') is null
     or nullif(btrim(p_note), '') is null then
    raise exception 'lapor_invalid_report' using errcode = '22023';
  end if;
  if p_allow_nearby is not true and exists (
    select 1 from public.find_similar_reports(p_category_id, p_latitude, p_longitude)
  ) then
    raise exception 'lapor_similar_found';
  end if;

  insert into public.reports (pelapor_id, category_id, judul, alamat_ringkas, latitude, longitude)
  values (auth.uid(), p_category_id, btrim(p_title), btrim(p_location), p_latitude, p_longitude)
  returning id into v_report_id;
  insert into public.report_updates (report_id, penulis_id, jenis_entri, catatan, referensi_foto)
  values (v_report_id, auth.uid(), 'laporan_awal', btrim(p_note), p_photo);
  return v_report_id;
end;
$$;

create function public.add_resident_report_update(p_report_id uuid, p_note text, p_photo text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_status public.report_status;
begin
  perform public.lock_resident_photo(p_photo);
  if exists (
    select 1 from public.report_updates as u
    where u.referensi_foto = p_photo and u.penulis_id = auth.uid()
      and u.jenis_entri = 'update_warga' and u.report_id = p_report_id
  ) then
    return p_report_id;
  end if;

  if nullif(btrim(p_note), '') is null then
    raise exception 'lapor_invalid_report' using errcode = '22023';
  end if;
  select r.status into v_status from public.reports as r
  where r.id = p_report_id and exists (
    select 1 from public.report_updates as initial
    where initial.report_id = r.id and initial.jenis_entri = 'laporan_awal'
  ) for update;
  if not found or v_status = 'diselesaikan' then
    raise exception 'lapor_report_closed';
  end if;

  insert into public.report_updates (report_id, penulis_id, jenis_entri, catatan, referensi_foto)
  values (p_report_id, auth.uid(), 'update_warga', btrim(p_note), p_photo);
  update public.reports set updated_at = now() where id = p_report_id;
  return p_report_id;
end;
$$;

create function public.get_public_report_photos(p_report_id uuid)
returns table (entry_id uuid, photo_path text)
language sql stable security definer set search_path = ''
as $$
  select u.id, u.referensi_foto from public.report_updates as u
  where u.report_id = p_report_id and exists (
    select 1 from public.report_updates as initial
    where initial.report_id = p_report_id and initial.jenis_entri = 'laporan_awal'
  );
$$;

revoke all on function
  public.is_lapor_resident(), public.is_published_report_photo(text),
  public.list_report_categories(), public.find_similar_reports(bigint, double precision, double precision),
  public.lock_resident_photo(text),
  public.create_resident_report(bigint, text, text, text, text, double precision, double precision, boolean),
  public.add_resident_report_update(uuid, text, text), public.get_public_report_photos(uuid)
from public, anon, authenticated;

grant execute on function public.is_published_report_photo(text), public.get_public_report_photos(uuid)
to anon, authenticated;

grant execute on function public.is_lapor_resident(), public.list_report_categories(),
  public.find_similar_reports(bigint, double precision, double precision),
  public.create_resident_report(bigint, text, text, text, text, double precision, double precision, boolean),
  public.add_resident_report_update(uuid, text, text)
to authenticated;

commit;
