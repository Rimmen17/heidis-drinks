-- Heidi's drinks, in the shared Krarim project (rdabjsryzearizqbafpu).
-- Only adds heidi_* tables and functions; touches nothing the other sites use.
-- First create the accounts heidis@heidis.example and emma@heidis.example (Authentication, Add user, auto confirm).
-- Members read the drinks; only admins (Christian and Emma) add, change or delete them.
begin;

create table public.heidi_members (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  is_admin boolean not null default false
);
insert into public.heidi_members (id, name, is_admin)
  select u.id, v.name, v.is_admin
  from (values ('christian@rimmens.example', 'Christian', true),
               ('emma@heidis.example', 'Emma', true),
               ('heidis@heidis.example', 'Heidi''s', false)) v(email, name, is_admin)
  join auth.users u on u.email = v.email;
do $$ begin
  if (select count(*) from public.heidi_members) <> 3 then
    raise exception 'expected exactly 3 members, found %', (select count(*) from public.heidi_members);
  end if;
end $$;

create function public.heidi_is_member() returns boolean
  language sql stable security definer set search_path = ''
  as $$ select exists (select 1 from public.heidi_members where id = auth.uid()) $$;
create function public.heidi_is_admin() returns boolean
  language sql stable security definer set search_path = ''
  as $$ select exists (select 1 from public.heidi_members where id = auth.uid() and is_admin) $$;

create table public.heidi_drinks (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(name) between 1 and 80),
  category text not null check (char_length(category) between 1 and 40),
  ingredients text[] not null default '{}' check (cardinality(ingredients) <= 20),
  method text not null default '' check (char_length(method) <= 300),
  glass text not null default '' check (char_length(glass) <= 100),
  typical boolean not null default false,
  sort integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create function public.heidi_touch_drink() returns trigger
  language plpgsql set search_path = ''
  as $$ begin new.updated_at := now(); new.created_at := old.created_at; return new; end $$;
create trigger heidi_drinks_touch before update on public.heidi_drinks
  for each row execute function public.heidi_touch_drink();

alter table public.heidi_members enable row level security;
alter table public.heidi_drinks enable row level security;
revoke all on public.heidi_members, public.heidi_drinks from anon, authenticated;
grant select on public.heidi_members to authenticated;
grant select, insert, update, delete on public.heidi_drinks to authenticated;
revoke execute on function public.heidi_is_member(), public.heidi_is_admin(), public.heidi_touch_drink() from public, anon;
grant execute on function public.heidi_is_member(), public.heidi_is_admin() to authenticated;

create policy "heidi: see yourself" on public.heidi_members for select to authenticated using (id = auth.uid());
create policy "heidi: members read" on public.heidi_drinks for select to authenticated using (public.heidi_is_member());
create policy "heidi: admins add" on public.heidi_drinks for insert to authenticated with check (public.heidi_is_admin());
create policy "heidi: admins change" on public.heidi_drinks for update to authenticated using (public.heidi_is_admin()) with check (public.heidi_is_admin());
create policy "heidi: admins delete" on public.heidi_drinks for delete to authenticated using (public.heidi_is_admin());

commit;
