-- Minimalna atrapa schematu auth z Supabase, żeby sprawdzić migracje na zwykłym Postgresie.
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
-- jak w Supabase: pgcrypto w osobnym schemacie extensions, poza search_path
create schema if not exists extensions;
create extension if not exists pgcrypto schema extensions;
revoke all on schema public from public;
create schema auth;
create table auth.users (id uuid primary key, email text);
create table auth.mfa_factors (id uuid primary key default gen_random_uuid(), user_id uuid, status text);
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true),''),'{}')::jsonb $$;
create function auth.uid() returns uuid language sql stable as $$ select nullif(auth.jwt()->>'sub','')::uuid $$;
grant usage on schema public, auth to anon, authenticated;
