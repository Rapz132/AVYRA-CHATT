-- Jalankan di Supabase: SQL Editor > New query > Run

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  created_at timestamptz default now()
);

create table public.messages (
  id bigint generated always as identity primary key,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz default now()
);

create index messages_pair_idx on public.messages (sender_id, receiver_id, created_at desc);

-- Otomatis buat profil saat user daftar
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, username)
  values (new.id, coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1)));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Keamanan (RLS)
alter table public.profiles enable row level security;
alter table public.messages enable row level security;

create policy "profil terlihat oleh user login" on public.profiles
  for select to authenticated using (true);

create policy "baca pesan sendiri" on public.messages
  for select to authenticated
  using (auth.uid() = sender_id or auth.uid() = receiver_id);

create policy "kirim pesan sebagai diri sendiri" on public.messages
  for insert to authenticated
  with check (auth.uid() = sender_id);

-- Aktifkan realtime
alter publication supabase_realtime add table public.messages;
