begin;

create function public.list_my_contributions()
returns table (
  entry_id uuid, report_id uuid, code text, title text, status public.report_status,
  kind public.report_entry_type, note text, created_at timestamptz
)
language sql stable security definer set search_path = ''
as $$
  select u.id, r.id, 'LP-' || lpad(r.number::text, greatest(4, length(r.number::text)), '0'),
    r.judul, r.status, u.jenis_entri, u.catatan, u.created_at
  from public.report_updates u
  join public.reports r on r.id = u.report_id
  where u.penulis_id = (select auth.uid())
    and u.jenis_entri in ('laporan_awal', 'update_warga')
    and (select public.is_lapor_resident())
  order by u.created_at desc, u.id;
$$;

create function public.change_my_report_update(p_entry_id uuid, p_note text, p_delete boolean)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  v_owner uuid := auth.uid();
  v_report_id uuid;
  v_status public.report_status;
begin
  if not public.is_lapor_resident() then
    raise exception 'lapor_resident_required' using errcode = '42501';
  end if;

  if p_delete is null or (not p_delete and nullif(btrim(p_note), '') is null) then
    raise exception 'lapor_invalid_note' using errcode = '22023';
  end if;

  select u.report_id into v_report_id
  from public.report_updates u
  where u.id = p_entry_id and u.penulis_id = v_owner and u.jenis_entri = 'update_warga';
  if not found then
    raise exception 'lapor_update_unavailable' using errcode = '22023';
  end if;

  -- Serialize with staff transitions and resident updates for this report.
  select r.status into v_status from public.reports r where r.id = v_report_id for update;
  if not found or v_status = 'diselesaikan' then
    raise exception 'lapor_report_closed' using errcode = '22023';
  end if;

  if p_delete then
    delete from public.report_updates u
    where u.id = p_entry_id and u.report_id = v_report_id and u.penulis_id = v_owner and u.jenis_entri = 'update_warga';
  else
    update public.report_updates u set catatan = btrim(p_note), updated_at = now()
    where u.id = p_entry_id and u.report_id = v_report_id and u.penulis_id = v_owner and u.jenis_entri = 'update_warga';
  end if;
  if not found then
    raise exception 'lapor_update_unavailable' using errcode = '22023';
  end if;

  update public.reports set updated_at = now() where id = v_report_id;
end;
$$;

create function public.find_similar_report_cards(
  p_category_id bigint, p_latitude double precision, p_longitude double precision
)
returns table (
  id uuid, code text, title text, location text, status public.report_status,
  distance_m double precision, residents bigint, photo_path text
)
language sql stable security definer set search_path = ''
as $$
  select candidate.id, candidate.code, candidate.title, candidate.location, candidate.status, candidate.distance_m,
    (select count(distinct u.penulis_id) from public.report_updates u
     where u.report_id = candidate.id and u.jenis_entri in ('laporan_awal', 'update_warga')),
    (select u.referensi_foto from public.report_updates u
     where u.report_id = candidate.id order by u.created_at desc, u.id desc limit 1)
  from public.find_similar_reports(p_category_id, p_latitude, p_longitude) candidate
  order by candidate.distance_m, candidate.id;
$$;

revoke all on function public.list_my_contributions(),
  public.change_my_report_update(uuid, text, boolean),
  public.find_similar_report_cards(bigint, double precision, double precision)
from public, anon, authenticated;

grant execute on function public.list_my_contributions(),
  public.change_my_report_update(uuid, text, boolean),
  public.find_similar_report_cards(bigint, double precision, double precision)
to authenticated;

commit;
