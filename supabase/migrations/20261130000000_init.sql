-- quad: schemat bazy dla Supabase.
--
-- Studenci NIE mają kont: czytają opublikowany plan przez funkcje get_plan /
-- plan_version, podając kod kierunku. Konta mają tylko opiekunowie planów.
-- Opiekun z włączonym 2FA musi mieć sesję potwierdzoną kodem (aal2), żeby
-- publikować, zmieniać kod kierunku i zarządzać opiekunami.

-- Bez rozszerzeń: gen_random_uuid() jest w samym Postgresie (13+), a w Supabase
-- pgcrypto leży w schemacie extensions, poza search_path funkcji.

-- ---------------------------------------------------------------- tabele

create table public.editors (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  email      text not null,
  approved   boolean not null default false,
  is_admin   boolean not null default false,
  require_mfa boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.programs (
  id         uuid primary key default gen_random_uuid(),
  name       text not null check (length(name) between 2 and 120),
  faculty    text,
  university text,
  prefix     text not null check (prefix ~ '^[A-Z0-9]{1,6}$'),
  code       text not null unique,          -- do wyświetlania: IS1-7KQM
  code_key   text not null unique,          -- do porównań: IS17KQM
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  code_rotated_at timestamptz not null default now()
);

create table public.program_editors (
  program_id uuid not null references public.programs (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  role       text not null default 'editor' check (role in ('owner', 'editor')),
  primary key (program_id, user_id)
);

-- Szkic (jeden na kierunek) i opublikowane wersje planu.
create table public.plans (
  id           bigint generated always as identity primary key,
  program_id   uuid not null references public.programs (id) on delete cascade,
  version      int not null,
  data         jsonb not null,
  published_by uuid references auth.users (id),
  published_at timestamptz not null default now(),
  unique (program_id, version)
);

create table public.drafts (
  program_id uuid primary key references public.programs (id) on delete cascade,
  data       jsonb not null,
  updated_by uuid references auth.users (id),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- pomocnicze

-- Czy bieżąca sesja spełnia wymóg 2FA: jeśli użytkownik ma zweryfikowany
-- czynnik (albo administrator wymaga 2FA), sesja musi mieć aal2.
create or replace function public.mfa_ok() returns boolean
language sql stable security definer set search_path = public, auth as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
      or (
        not exists (select 1 from auth.mfa_factors f
                    where f.user_id = auth.uid() and f.status = 'verified')
        and not exists (select 1 from public.editors e
                        where e.user_id = auth.uid() and e.require_mfa)
      );
$$;

create or replace function public.is_approved() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.editors where user_id = auth.uid() and approved);
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.editors where user_id = auth.uid() and is_admin);
$$;

create or replace function public.can_edit(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_approved() and exists (
    select 1 from public.program_editors where program_id = p and user_id = auth.uid());
$$;

-- Kod bez mylących się znaków (bez 0/O, 1/I/L).
create or replace function public.new_code_suffix() returns text
language plpgsql volatile set search_path = pg_catalog as $$
declare
  alphabet constant text := '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  -- pierwsze 4 bajty UUID v4 są w pełni losowe (kryptograficzny generator)
  b bytea := substring(uuid_send(gen_random_uuid()) from 1 for 4);
  s text := '';
begin
  for i in 0..3 loop
    s := s || substr(alphabet, 1 + (get_byte(b, i) % length(alphabet)), 1);
  end loop;
  return s;
end $$;

create or replace function public.code_key(c text) returns text
language sql immutable as $$
  select upper(regexp_replace(coalesce(c, ''), '[^A-Za-z0-9]', '', 'g'));
$$;

-- Nowy opiekun pojawia się w editors po pierwszym zalogowaniu.
-- Pierwsze konto w systemie zostaje administratorem.
create or replace function public.on_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.editors (user_id, email, approved, is_admin)
  values (new.id, new.email,
          not exists (select 1 from public.editors),
          not exists (select 1 from public.editors))
  on conflict do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.on_new_user();

-- ---------------------------------------------------------------- RLS

alter table public.editors enable row level security;
alter table public.programs enable row level security;
alter table public.program_editors enable row level security;
alter table public.plans enable row level security;
alter table public.drafts enable row level security;

create policy editors_self_read on public.editors for select
  using (user_id = auth.uid() or public.is_admin());
create policy editors_admin_update on public.editors for update
  using (public.is_admin() and public.mfa_ok());

create policy programs_read on public.programs for select
  using (public.can_edit(id) or public.is_admin());

create policy pe_read on public.program_editors for select
  using (public.can_edit(program_id) or public.is_admin());

create policy plans_read on public.plans for select
  using (public.can_edit(program_id));

create policy drafts_read on public.drafts for select using (public.can_edit(program_id));
create policy drafts_insert on public.drafts for insert with check (public.can_edit(program_id));
create policy drafts_update on public.drafts for update using (public.can_edit(program_id));

-- Zapisy do programs / program_editors / plans tylko przez funkcje poniżej.

-- ---------------------------------------------------------------- funkcje opiekuna

create or replace function public.create_program(p_name text, p_prefix text, p_faculty text default null, p_university text default null)
returns public.programs
language plpgsql security definer set search_path = public as $$
declare
  pre text := upper(regexp_replace(coalesce(p_prefix, ''), '[^A-Za-z0-9]', '', 'g'));
  c text;
  r public.programs;
begin
  if not public.is_approved() then raise exception 'Konto opiekuna nie jest jeszcze zatwierdzone'; end if;
  if not public.mfa_ok() then raise exception 'Potwierdź logowanie kodem 2FA'; end if;
  if length(pre) = 0 then pre := 'Q'; end if;
  pre := left(pre, 6);
  loop
    c := pre || '-' || public.new_code_suffix();
    exit when not exists (select 1 from public.programs where code_key = public.code_key(c));
  end loop;
  insert into public.programs (name, faculty, university, prefix, code, code_key, created_by)
  values (p_name, p_faculty, p_university, pre, c, public.code_key(c), auth.uid())
  returning * into r;
  insert into public.program_editors values (r.id, auth.uid(), 'owner');
  return r;
end $$;

create or replace function public.rotate_code(p_program uuid) returns text
language plpgsql security definer set search_path = public as $$
declare
  pre text;
  c text;
begin
  if not public.can_edit(p_program) then raise exception 'Brak dostępu do kierunku'; end if;
  if not public.mfa_ok() then raise exception 'Potwierdź logowanie kodem 2FA'; end if;
  select prefix into pre from public.programs where id = p_program;
  loop
    c := pre || '-' || public.new_code_suffix();
    exit when not exists (select 1 from public.programs where code_key = public.code_key(c));
  end loop;
  update public.programs set code = c, code_key = public.code_key(c), code_rotated_at = now()
  where id = p_program;
  return c;
end $$;

create or replace function public.publish_plan(p_program uuid, p_data jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  v int;
begin
  if not public.can_edit(p_program) then raise exception 'Brak dostępu do kierunku'; end if;
  if not public.mfa_ok() then raise exception 'Potwierdź logowanie kodem 2FA'; end if;
  if (p_data ->> 'schema')::int is distinct from 2 or jsonb_typeof(p_data -> 'groups') <> 'array' then
    raise exception 'Nieprawidłowy format planu';
  end if;
  if octet_length(p_data::text) > 5 * 1024 * 1024 then raise exception 'Plan jest za duży'; end if;
  select coalesce(max(version), 0) + 1 into v from public.plans where program_id = p_program;
  insert into public.plans (program_id, version, data, published_by)
  values (p_program, v, jsonb_set(p_data, '{version}', to_jsonb(v)), auth.uid());
  delete from public.drafts where program_id = p_program;
  return v;
end $$;

create or replace function public.add_editor(p_program uuid, p_email text) returns void
language plpgsql security definer set search_path = public as $$
declare
  uid uuid;
begin
  if not exists (select 1 from public.program_editors
                 where program_id = p_program and user_id = auth.uid() and role = 'owner')
     or not public.is_approved() then
    raise exception 'Tylko właściciel kierunku może dodawać opiekunów';
  end if;
  if not public.mfa_ok() then raise exception 'Potwierdź logowanie kodem 2FA'; end if;
  select user_id into uid from public.editors where lower(email) = lower(p_email);
  if uid is null then raise exception 'Ta osoba musi najpierw raz zalogować się do panelu'; end if;
  insert into public.program_editors values (p_program, uid, 'editor') on conflict do nothing;
end $$;

create or replace function public.remove_editor(p_program uuid, p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.program_editors
                 where program_id = p_program and user_id = auth.uid() and role = 'owner') then
    raise exception 'Tylko właściciel kierunku może usuwać opiekunów';
  end if;
  if not public.mfa_ok() then raise exception 'Potwierdź logowanie kodem 2FA'; end if;
  delete from public.program_editors where program_id = p_program and user_id = p_user and role <> 'owner';
end $$;

-- Lista opiekunów kierunku z adresami (dla właściciela i współopiekunów).
create or replace function public.program_editor_list(p_program uuid)
returns table (user_id uuid, email text, role text)
language sql stable security definer set search_path = public as $$
  select pe.user_id, e.email, pe.role
  from public.program_editors pe join public.editors e using (user_id)
  where pe.program_id = p_program and public.can_edit(p_program)
  order by pe.role desc, e.email;
$$;

-- ---------------------------------------------------------------- funkcje studenta (bez konta)

-- Najnowsza wersja planu dla kodu albo null, gdy kod nie istnieje.
create or replace function public.plan_version(p_code text) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((select max(pl.version) from public.plans pl where pl.program_id = p.id), 0)
  from public.programs p where p.code_key = public.code_key(p_code);
$$;

create or replace function public.get_plan(p_code text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'program_id', p.id,
    'name', p.name,
    'code', p.code,
    'version', coalesce(pl.version, 0),
    'plan', pl.data)
  from public.programs p
  left join lateral (
    select version, data from public.plans
    where program_id = p.id order by version desc limit 1) pl on true
  where p.code_key = public.code_key(p_code);
$$;

-- ---------------------------------------------------------------- uprawnienia

revoke all on function public.create_program, public.rotate_code, public.publish_plan,
  public.add_editor, public.remove_editor, public.program_editor_list from public, anon;
grant execute on function public.create_program, public.rotate_code, public.publish_plan,
  public.add_editor, public.remove_editor, public.program_editor_list to authenticated;
grant execute on function public.plan_version(text), public.get_plan(text) to anon, authenticated;
revoke all on function public.new_code_suffix() from public, anon, authenticated;

-- Uprawnienia do tabel (nowe projekty Supabase nie nadają ich domyślnie).
-- Co kto widzi, i tak pilnują reguły RLS powyżej.
grant usage on schema public to anon, authenticated;
grant select on public.editors, public.programs, public.program_editors, public.plans, public.drafts to authenticated;
grant update (approved, require_mfa) on public.editors to authenticated;
grant insert, update on public.drafts to authenticated;
