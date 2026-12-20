begin;

create function public.is_lapor_staff()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles where id = (select auth.uid()) and role = 'pemerintah'
  );
$$;

revoke all on function public.is_lapor_staff() from public, anon, authenticated;
grant execute on function public.is_lapor_staff() to authenticated;

alter policy report_photos_upload on storage.objects
with check (
  bucket_id = 'report-photos' and owner_id = (select auth.uid())::text
  and name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and ((select public.is_lapor_resident()) or (select public.is_lapor_staff()))
);

create function public.advance_report_as_staff(
  p_report_id uuid, p_next_status public.report_status, p_note text, p_photo text
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_staff_id uuid := auth.uid();
  v_agency text;
  v_status public.report_status;
  v_entry_type public.report_entry_type;
begin
  select p.instansi into v_agency
  from public.profiles as p
  where p.id = v_staff_id and p.role = 'pemerintah';
  if not found then
    raise exception 'lapor_staff_required' using errcode = '42501';
  end if;

  if nullif(btrim(p_note), '') is null
    or p_next_status is null or p_next_status = 'belum_ada_tindakan' then
    raise exception 'lapor_invalid_report' using errcode = '22023';
  end if;

  perform 1 from storage.objects
  where bucket_id = 'report-photos' and name = p_photo and owner_id = v_staff_id::text
  for update;
  if not found then
    raise exception 'lapor_photo_required' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.report_updates as u
    where u.referensi_foto = p_photo and u.penulis_id = v_staff_id and u.report_id = p_report_id
      and u.status_setelah_update = p_next_status and u.catatan = btrim(p_note)
  ) then
    return p_report_id;
  end if;

  select r.status into v_status
  from public.reports as r
  where r.id = p_report_id and exists (
    select 1 from public.report_updates as u where u.report_id = r.id and u.jenis_entri = 'laporan_awal'
  ) for update;

  if not found or not (
    (v_status = 'belum_ada_tindakan' and p_next_status = 'proses')
    or (v_status = 'proses' and p_next_status = 'diselesaikan')
  ) then
    raise exception 'lapor_invalid_transition' using errcode = '22023';
  end if;

  v_entry_type := case when p_next_status = 'proses' then 'tindak_lanjut'
                        else 'penyelesaian' end;
  insert into public.report_updates (
    report_id, penulis_id, jenis_entri, catatan, referensi_foto, instansi_snapshot, status_setelah_update
  ) values (p_report_id, v_staff_id, v_entry_type, btrim(p_note), p_photo, v_agency, p_next_status);
  update public.reports set status = p_next_status, updated_at = now() where id = p_report_id;
  return p_report_id;
end;
$$;

revoke all on function public.advance_report_as_staff(uuid, public.report_status, text, text)
from public, anon, authenticated;
grant execute on function public.advance_report_as_staff(uuid, public.report_status, text, text) to authenticated;

commit;
