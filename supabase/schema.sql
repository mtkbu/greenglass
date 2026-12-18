-- GreenGlass – schéma Supabase (gratuit). À coller dans : Supabase > SQL Editor > New query > Run.
-- Chaque utilisateur ne voit QUE ses propres lignes (Row Level Security).

create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text,
  birth_year  int,
  notes       text,
  updated_at  timestamptz not null default now()
);

create table if not exists public.measurements (
  id            bigint generated always as identity primary key,
  user_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  ts            timestamptz not null,
  hr            real,
  spo2          real,
  temp          real,
  bp_sys        int,
  bp_dia        int,
  bp_src        text,
  alert         text,
  anomaly_score real,
  demo          boolean not null default false,
  created_at    timestamptz not null default now()
);

create index if not exists measurements_user_ts_idx on public.measurements (user_id, ts desc);

alter table public.profiles     enable row level security;
alter table public.measurements enable row level security;

drop policy if exists "profil: lecture propriétaire"  on public.profiles;
drop policy if exists "profil: écriture propriétaire" on public.profiles;
drop policy if exists "mesures: lecture propriétaire" on public.measurements;
drop policy if exists "mesures: ajout propriétaire"   on public.measurements;
drop policy if exists "mesures: suppression propriétaire" on public.measurements;

create policy "profil: lecture propriétaire"  on public.profiles for select using (auth.uid() = id);
create policy "profil: écriture propriétaire" on public.profiles for all    using (auth.uid() = id) with check (auth.uid() = id);

create policy "mesures: lecture propriétaire" on public.measurements for select using (auth.uid() = user_id);
create policy "mesures: ajout propriétaire"   on public.measurements for insert with check (auth.uid() = user_id);
create policy "mesures: suppression propriétaire" on public.measurements for delete using (auth.uid() = user_id);

-- Vue optionnelle : statistiques par jour (utile pour le rapport)
create or replace view public.daily_stats with (security_invoker = true) as
select user_id,
       date_trunc('day', ts) as day,
       count(*)              as n,
       round(avg(hr)::numeric, 1)   as hr_avg,
       min(hr) as hr_min, max(hr) as hr_max,
       round(avg(spo2)::numeric, 1) as spo2_avg,
       min(spo2) as spo2_min,
       round(avg(temp)::numeric, 2) as temp_avg
from public.measurements
where not demo
group by user_id, date_trunc('day', ts);
