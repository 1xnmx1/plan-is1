-- Poprawka dla baz utworzonych pierwszą wersją migracji (błąd „function gen_random_bytes(integer) does not exist”).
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
revoke all on function public.new_code_suffix() from public, anon, authenticated;
