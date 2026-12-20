begin;

create type public.lapor_account_state as enum ('active', 'blocked', 'removed');
alter table public.profiles
  add column account_state public.lapor_account_state not null default 'active',
  add column verified_at timestamptz,
  add column admin_enabled boolean not null default false;

grant select (account_state, verified_at, admin_enabled) on public.profiles to authenticated;

create table public.lapor_account_audit (
  id bigint generated always as identity primary key,
  actor_id uuid not null references public.profiles(id),
  target_id uuid not null references public.profiles(id),
  action text not null check (action in ('verify', 'block', 'unblock', 'remove')),
  created_at timestamptz not null default now()
);
alter table public.lapor_account_audit enable row level security;
revoke all on public.lapor_account_audit from public, anon, authenticated;

create function public.is_active_lapor_account()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.account_state = 'active');
$$;

create or replace function public.is_lapor_resident()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'masyarakat' and p.account_state = 'active');
$$;

create or replace function public.is_lapor_staff()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'pemerintah' and p.account_state = 'active');
$$;

alter policy profiles_update_own_name on public.profiles
using ((select auth.uid()) = id and role = 'masyarakat' and account_state = 'active')
with check ((select auth.uid()) = id and role = 'masyarakat' and account_state = 'active');

-- Keep public photos visible, and prevent moderated accounts from accessing unpublished originals.
alter policy report_photos_read on storage.objects
using (bucket_id = 'report-photos' and (
  (select auth.uid())::text = owner_id and (select public.is_active_lapor_account())
  or public.is_published_report_photo(name)
));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-avatars', 'profile-avatars', false, 524288, array['image/jpeg']);

create policy own_avatar_read on storage.objects for select to authenticated
using (bucket_id = 'profile-avatars' and name = (select auth.uid())::text || '/avatar.jpg'
  and owner_id = (select auth.uid())::text and (select public.is_active_lapor_account()));
create policy own_avatar_insert on storage.objects for insert to authenticated
with check (bucket_id = 'profile-avatars' and name = (select auth.uid())::text || '/avatar.jpg'
  and owner_id = (select auth.uid())::text and (select public.is_active_lapor_account()));
create policy own_avatar_update on storage.objects for update to authenticated
using (bucket_id = 'profile-avatars' and name = (select auth.uid())::text || '/avatar.jpg'
  and owner_id = (select auth.uid())::text and (select public.is_active_lapor_account()))
with check (bucket_id = 'profile-avatars' and name = (select auth.uid())::text || '/avatar.jpg'
  and owner_id = (select auth.uid())::text and (select public.is_active_lapor_account()));

create function public.can_manage_lapor_accounts()
returns boolean language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal' = 'aal2', false)
    and exists (
      select 1 from public.profiles p join auth.users u on u.id = p.id
      where p.id = (select auth.uid()) and p.admin_enabled and p.account_state = 'active'
        and u.email_confirmed_at is not null
    );
$$;

create function public.list_lapor_accounts(p_query text, p_filter text, p_offset integer)
returns table (id uuid, name text, email text, role public.account_role,
  state public.lapor_account_state, verified_at timestamptz, created_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.can_manage_lapor_accounts() then
    raise exception 'lapor_admin_required' using errcode = '42501';
  end if;
  if p_filter is null or p_filter not in ('all', 'pending', 'verified', 'blocked')
    or p_offset is null or p_offset < 0 or length(coalesce(p_query, '')) > 120 then
    raise exception 'lapor_invalid_filter' using errcode = '22023';
  end if;
  return query select p.id, p.nama_tampilan, u.email::text, p.role, p.account_state,
      p.verified_at, p.created_at
    from public.profiles p join auth.users u on u.id = p.id
    where not p.admin_enabled and p.account_state <> 'removed'
      and (p_filter = 'all'
        or p_filter = 'blocked' and p.account_state = 'blocked'
        or p_filter = 'pending' and p.account_state = 'active' and p.verified_at is null
        or p_filter = 'verified' and p.account_state = 'active' and p.verified_at is not null)
      and (coalesce(btrim(p_query), '') = ''
        or strpos(lower(p.nama_tampilan), lower(btrim(p_query))) > 0
        or strpos(lower(u.email::text), lower(btrim(p_query))) > 0)
    order by p.created_at desc, p.id
    limit 21 offset p_offset;
end;
$$;

create function public.moderate_lapor_account(p_target uuid, p_action text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  target public.profiles%rowtype;
begin
  if not public.can_manage_lapor_accounts() then
    raise exception 'lapor_admin_required' using errcode = '42501';
  end if;
  select * into target from public.profiles p where p.id = p_target for update;
  if not found or target.admin_enabled or target.id = (select auth.uid()) then
    raise exception 'lapor_target_unavailable' using errcode = '42501';
  end if;
  if target.account_state = 'removed'
    or p_action = 'verify' and target.account_state <> 'active'
    or p_action = 'block' and target.account_state <> 'active'
    or p_action = 'unblock' and target.account_state <> 'blocked'
    or p_action is null or p_action not in ('verify', 'block', 'unblock', 'remove') then
    raise exception 'lapor_invalid_transition' using errcode = '22023';
  end if;

  if p_action = 'verify' then
    if target.verified_at is not null then return; end if;
    update public.profiles set verified_at = now() where id = p_target;
  elsif p_action = 'block' then
    update public.profiles set account_state = 'blocked' where id = p_target;
  elsif p_action = 'unblock' then
    update public.profiles set account_state = 'active' where id = p_target;
  else
    update public.profiles set account_state = 'removed', verified_at = null,
      nama_tampilan = case when role = 'pemerintah' then 'Petugas' else 'Warga' end
    where id = p_target;
  end if;
  insert into public.lapor_account_audit (actor_id, target_id, action)
  values ((select auth.uid()), p_target, p_action);
end;
$$;

revoke all on function public.is_active_lapor_account(), public.can_manage_lapor_accounts(),
  public.list_lapor_accounts(text, text, integer), public.moderate_lapor_account(uuid, text)
from public, anon, authenticated;
-- Storage evaluates the active-account helper as either API role.
grant execute on function public.is_active_lapor_account() to anon, authenticated;
grant execute on function public.list_lapor_accounts(text, text, integer),
  public.moderate_lapor_account(uuid, text) to authenticated;

create or replace function public.advance_report_as_staff(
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
  where p.id = v_staff_id and p.role = 'pemerintah' and p.account_state = 'active';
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

commit;
