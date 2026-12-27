-- Owner policies in 0001 and 0002 remain in force.
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.meals to authenticated;
grant select, insert, delete on public.water_logs, public.exercise_logs to authenticated;
grant select, insert on public.chat_messages to authenticated;
grant select on public.profiles, public.meals to service_role;
grant select, insert on public.chat_messages to service_role;
