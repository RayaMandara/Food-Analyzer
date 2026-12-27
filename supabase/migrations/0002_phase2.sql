-- Food Analyzer — Phase 2: water and exercise logs.

-- ============================================================ water_logs
create table if not exists public.water_logs (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  logged_at  timestamptz not null default now(),
  amount_ml  numeric not null default 250,
  created_at timestamptz not null default now()
);

create index if not exists water_logs_user_logged_at_idx
  on public.water_logs (user_id, logged_at);

-- ============================================================ exercise_logs
create table if not exists public.exercise_logs (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users (id) on delete cascade,
  logged_at       timestamptz not null default now(),
  name            text not null default '',
  duration_min    numeric not null default 0,
  calories_burned numeric not null default 0,
  created_at      timestamptz not null default now()
);

create index if not exists exercise_logs_user_logged_at_idx
  on public.exercise_logs (user_id, logged_at);

-- ============================================================ RLS
alter table public.water_logs enable row level security;
alter table public.exercise_logs enable row level security;

create policy "water_select_own" on public.water_logs
  for select using (auth.uid() = user_id);
create policy "water_insert_own" on public.water_logs
  for insert with check (auth.uid() = user_id);
create policy "water_delete_own" on public.water_logs
  for delete using (auth.uid() = user_id);

create policy "exercise_select_own" on public.exercise_logs
  for select using (auth.uid() = user_id);
create policy "exercise_insert_own" on public.exercise_logs
  for insert with check (auth.uid() = user_id);
create policy "exercise_delete_own" on public.exercise_logs
  for delete using (auth.uid() = user_id);
