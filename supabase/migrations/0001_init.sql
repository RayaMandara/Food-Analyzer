-- Food Analyzer — initial schema, RLS, and storage bucket.
-- Nutrition columns on `meals` are the PER-1-PORTION BASE; `portion` is the
-- multiplier. Daily totals = SUM(nutrition * portion) — never sum raw bases.

-- ============================================================ profiles
create table if not exists public.profiles (
  user_id              uuid primary key references auth.users (id) on delete cascade,
  display_name         text,
  timezone             text not null default 'Asia/Jakarta',
  sex                  text,
  birth_date           date,
  height_cm            numeric,
  weight_kg            numeric,
  activity_level       text not null default 'sedentary',
  goal                 text not null default 'maintain',
  daily_calorie_target integer not null default 0,
  protein_target_g     numeric not null default 0,
  carbs_target_g       numeric not null default 0,
  fat_target_g         numeric not null default 0,
  target_source        text not null default 'auto',
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

-- ============================================================ meals
create table if not exists public.meals (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users (id) on delete cascade,
  logged_at   timestamptz not null default now(),
  meal_type   text not null default 'snack',
  name        text not null default '',
  portion     numeric not null default 1,
  portion_note text,
  photo_url   text,
  source      text not null default 'manual',
  -- per-1-portion base values
  calories    numeric not null default 0,
  protein_g   numeric not null default 0,
  carbs_g     numeric not null default 0,
  fat_g       numeric not null default 0,
  fiber_g     numeric not null default 0,
  sugar_g     numeric not null default 0,
  sodium_mg   numeric not null default 0,
  created_at  timestamptz not null default now()
);

create index if not exists meals_user_logged_at_idx
  on public.meals (user_id, logged_at);

-- ============================================================ chat_messages
create table if not exists public.chat_messages (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  role       text not null,
  content    text not null default '',
  meal_id    uuid references public.meals (id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists chat_messages_user_created_idx
  on public.chat_messages (user_id, created_at);

-- ============================================================ RLS
alter table public.profiles enable row level security;
alter table public.meals enable row level security;
alter table public.chat_messages enable row level security;

-- profiles: user owns their row
create policy "profiles_select_own" on public.profiles
  for select using (auth.uid() = user_id);
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = user_id);
create policy "profiles_update_own" on public.profiles
  for update using (auth.uid() = user_id);
create policy "profiles_delete_own" on public.profiles
  for delete using (auth.uid() = user_id);

-- meals: user owns their rows
create policy "meals_select_own" on public.meals
  for select using (auth.uid() = user_id);
create policy "meals_insert_own" on public.meals
  for insert with check (auth.uid() = user_id);
create policy "meals_update_own" on public.meals
  for update using (auth.uid() = user_id);
create policy "meals_delete_own" on public.meals
  for delete using (auth.uid() = user_id);

-- chat_messages: user owns their rows
create policy "chat_select_own" on public.chat_messages
  for select using (auth.uid() = user_id);
create policy "chat_insert_own" on public.chat_messages
  for insert with check (auth.uid() = user_id);
create policy "chat_update_own" on public.chat_messages
  for update using (auth.uid() = user_id);
create policy "chat_delete_own" on public.chat_messages
  for delete using (auth.uid() = user_id);

-- ============================================================ storage bucket
insert into storage.buckets (id, name, public)
values ('meal-photos', 'meal-photos', false)
on conflict (id) do nothing;

-- Owner can manage files under their own folder: <user_id>/...
create policy "meal_photos_select_own" on storage.objects
  for select using (
    bucket_id = 'meal-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
create policy "meal_photos_insert_own" on storage.objects
  for insert with check (
    bucket_id = 'meal-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
create policy "meal_photos_delete_own" on storage.objects
  for delete using (
    bucket_id = 'meal-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
