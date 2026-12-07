-- Chatly database setup. Plak dit in Supabase > SQL Editor > New query.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);
alter table public.profiles add column if not exists avatar_url text;
create unique index if not exists profiles_username_lower_unique on public.profiles (lower(username));

create table if not exists public.groups (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 1 and 40),
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists public.group_members (
  group_id bigint not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create table if not exists public.messages (
  id bigint generated always as identity primary key,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  receiver_id uuid references public.profiles(id) on delete cascade,
  group_id bigint references public.groups(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now(),
  constraint messages_one_destination check (
    (receiver_id is not null and group_id is null) or
    (receiver_id is null and group_id is not null)
  )
);
alter table public.messages alter column receiver_id drop not null;
alter table public.messages add column if not exists group_id bigint references public.groups(id) on delete cascade;
create index if not exists messages_direct_chat_idx on public.messages(sender_id, receiver_id, created_at);
create index if not exists messages_group_chat_idx on public.messages(group_id, created_at);

create or replace function public.username_is_allowed(value text)
returns boolean language sql immutable as $$
  select value ~ '^[A-Za-z0-9_-]{3,20}$'
    and lower(value) not like '%kanker%'
    and lower(value) not like '%tering%'
    and lower(value) not like '%kut%'
    and lower(value) not like '%lul%'
    and lower(value) not like '%fuck%'
    and lower(value) not like '%shit%'
    and lower(value) not like '%bitch%'
    and lower(value) not like '%hoer%';
$$;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare chosen_name text;
begin
  chosen_name := coalesce(new.raw_user_meta_data ->> 'username', '');
  if not public.username_is_allowed(chosen_name) then
    raise exception 'Deze gebruikersnaam is niet toegestaan.';
  end if;
  insert into public.profiles (id, username) values (new.id, chosen_name);
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.messages enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;

drop policy if exists "Profiles are visible to signed-in users" on public.profiles;
create policy "Profiles are visible to signed-in users" on public.profiles
for select to authenticated using (true);
drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile" on public.profiles
for update to authenticated using (auth.uid() = id)
with check (auth.uid() = id and public.username_is_allowed(username));

drop policy if exists "Members can see their groups" on public.groups;
create policy "Members can see their groups" on public.groups
for select to authenticated using (
  exists (select 1 from public.group_members gm where gm.group_id = id and gm.user_id = auth.uid())
);
drop policy if exists "Users can create groups" on public.groups;
create policy "Users can create groups" on public.groups
for insert to authenticated with check (auth.uid() = created_by);

drop policy if exists "Members can see group membership" on public.group_members;
create policy "Members can see group membership" on public.group_members
for select to authenticated using (
  user_id = auth.uid() or exists (
    select 1 from public.group_members gm where gm.group_id = group_members.group_id and gm.user_id = auth.uid()
  )
);
drop policy if exists "Group creator can add members" on public.group_members;
create policy "Group creator can add members" on public.group_members
for insert to authenticated with check (
  user_id = auth.uid() or exists (
    select 1 from public.groups g where g.id = group_id and g.created_by = auth.uid()
  )
);

drop policy if exists "Chat participants can read messages" on public.messages;
create policy "Chat participants can read messages" on public.messages
for select to authenticated using (
  auth.uid() = sender_id or
  (group_id is null and auth.uid() = receiver_id) or
  (group_id is not null and exists (
    select 1 from public.group_members gm where gm.group_id = messages.group_id and gm.user_id = auth.uid()
  ))
);
drop policy if exists "Users can send messages as themselves" on public.messages;
create policy "Users can send messages as themselves" on public.messages
for insert to authenticated with check (
  auth.uid() = sender_id and char_length(body) between 1 and 4000 and
  ((receiver_id is not null and group_id is null and receiver_id <> auth.uid()) or
   (receiver_id is null and group_id is not null and exists (
     select 1 from public.group_members gm where gm.group_id = messages.group_id and gm.user_id = auth.uid()
   )))
);

-- Publieke avatarbucket en toegangsregels.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 3145728, array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set public = true, file_size_limit = 3145728,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif'];

drop policy if exists "Users upload their own avatar" on storage.objects;
create policy "Users upload their own avatar" on storage.objects
for insert to authenticated with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "Users update their own avatar" on storage.objects;
create policy "Users update their own avatar" on storage.objects
for update to authenticated using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "Avatar images are public" on storage.objects;
create policy "Avatar images are public" on storage.objects
for select to public using (bucket_id = 'avatars');

-- Realtime voor nieuwe chatberichten en presence-status.
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null;
end $$;
