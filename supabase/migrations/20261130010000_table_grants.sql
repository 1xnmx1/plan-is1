-- Poprawka dla baz utworzonych pierwszą wersją migracji (błąd „permission denied for table editors”).
-- Uprawnienia do tabel (nowe projekty Supabase nie nadają ich domyślnie).
-- Co kto widzi, i tak pilnują reguły RLS powyżej.
grant usage on schema public to anon, authenticated;
grant select on public.editors, public.programs, public.program_editors, public.plans, public.drafts to authenticated;
grant update (approved, require_mfa) on public.editors to authenticated;
grant insert, update on public.drafts to authenticated;
