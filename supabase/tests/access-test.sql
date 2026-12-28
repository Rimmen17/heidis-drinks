-- Run after schema.sql and seed.sql. Everything is rolled back. One line: every check true or false.
begin;
select set_config('t.c', (select id::text from auth.users where email = 'christian@rimmens.example'), true),
       set_config('t.e', (select id::text from auth.users where email = 'emma@heidis.example'), true),
       set_config('t.h', (select id::text from auth.users where email = 'heidis@heidis.example'), true),
       set_config('t.j', (select id::text from auth.users where email = 'joan@rimmens.example'), true);
do $$
declare n int; who text; t record; r text := ''; leaks text := '';
begin
  foreach who in array array['t.c', 't.e'] loop
    perform set_config('request.jwt.claims', json_build_object('sub', current_setting(who), 'role', 'authenticated')::text, true);
    set local role authenticated;
    insert into public.heidi_drinks (name, category) values ('TEST', 'Shots');
    update public.heidi_drinks set method = 'x', created_at = '2000-01-01' where name = 'TEST' ; get diagnostics n = row_count; r := r || who || ' adds and changes=' || (n = 1);
    select count(*) into n from public.heidi_drinks where name = 'TEST' and created_at > now() - interval '1 day'; r := r || '; created_at locked=' || (n = 1);
    delete from public.heidi_drinks where name = 'TEST'; get diagnostics n = row_count; r := r || '; deletes=' || (n = 1) || '; ';
    reset role;
  end loop;

  perform set_config('request.jwt.claims', json_build_object('sub', current_setting('t.h'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.heidi_drinks; r := r || 'heidis reads all 18=' || (n = 18);
  select count(*) into n from public.heidi_members; r := r || '; sees only itself=' || (n = 1);
  begin insert into public.heidi_drinks (name, category) values ('TEST', 'Shots'); r := r || '; heidis cannot add=false';
  exception when insufficient_privilege then r := r || '; heidis cannot add=true'; end;
  update public.heidi_drinks set method = 'x'; get diagnostics n = row_count; r := r || '; cannot change=' || (n = 0);
  delete from public.heidi_drinks; get diagnostics n = row_count; r := r || '; cannot delete=' || (n = 0);
  begin update public.heidi_members set is_admin = true; r := r || '; cannot become admin=false';
  exception when insufficient_privilege then r := r || '; cannot become admin=true'; end;
  -- The staff login is shared and easy to guess, so it must read nothing on the other sites in this project.
  for t in select n2.nspname s, c.relname c from pg_class c join pg_namespace n2 on n2.oid = c.relnamespace
           where c.relkind in ('r', 'v', 'm', 'p') and n2.nspname in ('public', 'rimbak') and c.relname not like 'heidi\_%' loop
    begin execute format('select count(*) from %I.%I', t.s, t.c) into n; if n > 0 then leaks := leaks || t.s || '.' || t.c || '(' || n || ') '; end if;
    exception when others then null; end;
  end loop;
  r := r || '; other tables heidis can read=[' || leaks || ']';

  perform set_config('request.jwt.claims', json_build_object('sub', current_setting('t.j'), 'role', 'authenticated')::text, true);
  select count(*) into n from public.heidi_drinks; r := r || '; other accounts see nothing=' || (n = 0);
  reset role; set local role anon;
  begin perform 1 from public.heidi_drinks; r := r || '; visitors refused=false';
  exception when insufficient_privilege then r := r || '; visitors refused=true'; end;
  reset role;
  perform set_config('t.r', r, true);
end $$;
select current_setting('t.r') as result;
rollback;
