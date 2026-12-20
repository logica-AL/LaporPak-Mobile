begin;

create type public.account_role as enum ('masyarakat', 'pemerintah');
create type public.report_status as enum ('belum_ada_tindakan', 'proses', 'diselesaikan');
create type public.report_entry_type as enum ('laporan_awal', 'update_warga', 'tindak_lanjut', 'penyelesaian');

create table public.profiles (
  id uuid primary key references auth.users (id) on delete restrict,
  nama_tampilan text not null check (btrim(nama_tampilan) <> ''),
  role public.account_role not null default 'masyarakat',
  instansi text,
  created_at timestamptz not null default now(),
  check (
    (role = 'pemerintah' and instansi is not null and btrim(instansi) <> '')
    or (role = 'masyarakat' and instansi is null)
  )
);

create table public.categories (
  id bigint generated always as identity primary key,
  nama text not null unique check (btrim(nama) <> '')
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  number bigint generated always as identity unique,
  pelapor_id uuid not null references public.profiles (id) on delete restrict,
  category_id bigint not null references public.categories (id) on delete restrict,
  judul text not null check (btrim(judul) <> ''),
  alamat_ringkas text not null check (btrim(alamat_ringkas) <> ''),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  status public.report_status not null default 'belum_ada_tindakan',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.report_updates (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.reports (id) on delete restrict,
  penulis_id uuid not null references public.profiles (id) on delete restrict,
  jenis_entri public.report_entry_type not null,
  catatan text not null check (btrim(catatan) <> ''),
  referensi_foto text not null check (btrim(referensi_foto) <> ''),
  instansi_snapshot text,
  status_setelah_update public.report_status,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (jenis_entri = 'tindak_lanjut' and status_setelah_update is not distinct from 'proses'::public.report_status and instansi_snapshot is not null and btrim(instansi_snapshot) <> '')
    or (jenis_entri = 'penyelesaian' and status_setelah_update is not distinct from 'diselesaikan'::public.report_status and instansi_snapshot is not null and btrim(instansi_snapshot) <> '')
    or (jenis_entri in ('laporan_awal', 'update_warga') and status_setelah_update is null and instansi_snapshot is null)
  )
);

create unique index report_updates_one_initial on public.report_updates (report_id)
where jenis_entri = 'laporan_awal';
create index report_updates_report_id on public.report_updates (report_id, created_at, id);
create index reports_status_category on public.reports (status, category_id);

insert into public.categories (nama) values
  ('Jalan Berlubang'),
  ('Lampu PJU Mati'),
  ('Drainase Tersumbat'),
  ('Fasilitas Taman'),
  ('Rambu/Marka'),
  ('Lainnya');

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.reports enable row level security;
alter table public.report_updates enable row level security;

revoke all on public.profiles, public.categories, public.reports, public.report_updates
from public, anon, authenticated;

-- Warga mendapat profilnya sendiri melalui fase autentikasi berikutnya.
grant select (id, nama_tampilan, role, instansi, created_at) on public.profiles to authenticated;
create policy profiles_select_own on public.profiles
for select to authenticated using ((select auth.uid()) = id);

-- Hanya proyeksi publik ini yang tersedia dari API untuk membaca laporan.
-- Fungsi statis memakai search_path kosong dan tidak menerima kueri dari pemanggil.
create function public.list_public_reports()
returns table (
  id uuid, code text, title text, category text, location text,
  latitude double precision, longitude double precision,
  status public.report_status, residents bigint
)
language sql stable security definer
set search_path = ''
as $$
  select r.id, 'LP-' || lpad(r.number::text, greatest(4, length(r.number::text)), '0'),
    r.judul, c.nama, r.alamat_ringkas, r.latitude, r.longitude,
    r.status, (
      select count(distinct u.penulis_id)
      from public.report_updates as u
      where u.report_id = r.id and u.jenis_entri in ('laporan_awal', 'update_warga')
    )
  from public.reports as r
  join public.categories as c on c.id = r.category_id
  where exists (
    select 1
    from public.report_updates as initial
    where initial.report_id = r.id and initial.jenis_entri = 'laporan_awal'
  )
  order by r.created_at desc, r.id;
$$;

create function public.list_public_report_updates()
returns table (
  id uuid, report_id uuid, author text, note text,
  created_at timestamptz, type public.report_entry_type
)
language sql stable security definer
set search_path = ''
as $$
  select u.id, u.report_id, coalesce(u.instansi_snapshot, p.nama_tampilan),
    u.catatan, u.created_at, u.jenis_entri
  from public.report_updates as u
  join public.profiles as p on p.id = u.penulis_id
  where exists (
    select 1
    from public.report_updates as initial
    where initial.report_id = u.report_id and initial.jenis_entri = 'laporan_awal'
  )
  order by u.created_at desc, u.id;
$$;

revoke all on function public.list_public_reports(), public.list_public_report_updates() from public, anon, authenticated;
grant execute on function public.list_public_reports(), public.list_public_report_updates() to anon, authenticated;

commit;
