-- Daily AI targets: add sugar limit and optional Coach rationale note.
-- Existing RLS policies and grants on public.profiles cover these columns.

alter table public.profiles
  add column if not exists sugar_target_g numeric not null default 0,
  add column if not exists target_note text;
