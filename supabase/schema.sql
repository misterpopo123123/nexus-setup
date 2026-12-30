-- NEXUS cloud schema. Run this file in Supabase SQL Editor.
create table if not exists public.user_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.nexus_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  collection text not null check (collection in ('notes', 'resources', 'projects')),
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists nexus_items_user_collection_idx
  on public.nexus_items(user_id, collection);

alter table public.user_profiles enable row level security;
alter table public.nexus_items enable row level security;

drop policy if exists "profiles own rows" on public.user_profiles;
create policy "profiles own rows" on public.user_profiles for all
  using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "items own rows" on public.nexus_items;
create policy "items own rows" on public.nexus_items for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.user_profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1)))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();
