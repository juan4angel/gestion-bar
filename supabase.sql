-- CONTROL BAR: esquema multi-restaurante para Supabase (plan gratuito)
create extension if not exists pgcrypto;

create table if not exists public.restaurants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  join_code text not null unique default upper(substr(encode(gen_random_bytes(6),'hex'),1,10)),
  created_at timestamptz not null default now()
);
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'worker' check (role in ('owner','worker')),
  created_at timestamptz not null default now()
);
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  name text not null, category text not null default 'General', unit text not null default 'unidades',
  stock numeric not null default 0, min_stock numeric not null default 0, price numeric not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  product_id uuid, product_name text not null, quantity numeric not null, reason text not null default '', actor_name text not null default '', created_at timestamptz not null default now()
);
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  name text not null, type text not null default 'Otro', date date not null, adults integer not null default 0, children integer not null default 0,
  time text, menu text, notes text, created_at timestamptz not null default now()
);
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  title text not null, detail text, status text not null default 'Pendiente', priority text not null default 'Normal', due_date date,
  created_by_name text not null default '', finished_by text, finished_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.incidents (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  title text not null, area text, description text, photo_url text, status text not null default 'Pendiente', actor_name text not null default '', created_at timestamptz not null default now()
);
create table if not exists public.purchase_orders (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  name text not null, supplier text, date date, status text not null default 'Por realizar', created_at timestamptz not null default now()
);
create table if not exists public.activity_logs (
  id uuid primary key default gen_random_uuid(), restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  action text not null, detail text, actor_name text not null default '', created_at timestamptz not null default now()
);

create or replace function public.my_restaurant_id() returns uuid language sql stable security definer set search_path=public as $$ select restaurant_id from public.profiles where id=auth.uid() $$;
create or replace function public.is_owner() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid() and role='owner') $$;

create or replace function public.create_restaurant(restaurant_name text, full_name text)
returns uuid language plpgsql security definer set search_path=public as $$
declare rid uuid;
begin
 if auth.uid() is null then raise exception 'Debes iniciar sesión'; end if;
 if exists(select 1 from public.profiles where id=auth.uid()) then raise exception 'Esta cuenta ya pertenece a un restaurante'; end if;
 insert into public.restaurants(name) values (restaurant_name) returning id into rid;
 insert into public.profiles(id,restaurant_id,full_name,role) values(auth.uid(),rid,full_name,'owner');
 return rid;
end; $$;
create or replace function public.join_restaurant(invite_code text, full_name text)
returns uuid language plpgsql security definer set search_path=public as $$
declare rid uuid;
begin
 if auth.uid() is null then raise exception 'Debes iniciar sesión'; end if;
 if exists(select 1 from public.profiles where id=auth.uid()) then raise exception 'Esta cuenta ya pertenece a un restaurante'; end if;
 select id into rid from public.restaurants where upper(join_code)=upper(invite_code);
 if rid is null then raise exception 'Código de invitación incorrecto'; end if;
 insert into public.profiles(id,restaurant_id,full_name,role) values(auth.uid(),rid,full_name,'worker');
 return rid;
end; $$;

alter table public.restaurants enable row level security;
alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.stock_movements enable row level security;
alter table public.events enable row level security;
alter table public.tasks enable row level security;
alter table public.incidents enable row level security;
alter table public.purchase_orders enable row level security;
alter table public.activity_logs enable row level security;

do $$ declare t text; begin
 foreach t in array array['products','stock_movements','events','tasks','incidents','purchase_orders','activity_logs'] loop
  execute format('drop policy if exists "restaurant members read %1$s" on public.%1$s',t);
  execute format('create policy "restaurant members read %1$s" on public.%1$s for select to authenticated using (restaurant_id=public.my_restaurant_id())',t);
  execute format('drop policy if exists "restaurant members insert %1$s" on public.%1$s',t);
  execute format('create policy "restaurant members insert %1$s" on public.%1$s for insert to authenticated with check (restaurant_id=public.my_restaurant_id())',t);
  execute format('drop policy if exists "restaurant members update %1$s" on public.%1$s',t);
  execute format('create policy "restaurant members update %1$s" on public.%1$s for update to authenticated using (restaurant_id=public.my_restaurant_id()) with check (restaurant_id=public.my_restaurant_id())',t);
  execute format('drop policy if exists "restaurant owner delete %1$s" on public.%1$s',t);
  execute format('create policy "restaurant owner delete %1$s" on public.%1$s for delete to authenticated using (restaurant_id=public.my_restaurant_id() and public.is_owner())',t);
 end loop;
end $$;
create policy "members read restaurant" on public.restaurants for select to authenticated using (id=public.my_restaurant_id());
create policy "members read profiles" on public.profiles for select to authenticated using (restaurant_id=public.my_restaurant_id());
create policy "owner update profiles" on public.profiles for update to authenticated using (restaurant_id=public.my_restaurant_id() and public.is_owner()) with check (restaurant_id=public.my_restaurant_id());

-- Bucket de fotos de incidencias (público para poder mostrar las imágenes desde la PWA).
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('incident-photos','incident-photos',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "restaurant members upload incident photos" on storage.objects;
create policy "restaurant members upload incident photos" on storage.objects for insert to authenticated with check (bucket_id='incident-photos' and (storage.foldername(name))[1]=public.my_restaurant_id()::text);
drop policy if exists "public read incident photos" on storage.objects;
create policy "public read incident photos" on storage.objects for select to public using (bucket_id='incident-photos');

-- Activar cambios en tiempo real para las tablas compartidas.
do $$ declare t text; begin
 foreach t in array array['products','stock_movements','events','tasks','incidents','purchase_orders','activity_logs'] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
   execute format('alter publication supabase_realtime add table public.%I',t);
  end if;
 end loop;
end $$;