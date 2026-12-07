-- MiCita Salón · Plan Nube (LV Studio)
-- Pega TODO este archivo en Supabase > SQL Editor > New query > Run.

-- 1) Planes Nube: solo tú (LV Studio) los creas o renuevas desde el panel de Supabase.
create table if not exists public.nube_planes (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  email      text,
  salon      text,
  vence      timestamptz not null,
  creado     timestamptz not null default now()
);
alter table public.nube_planes enable row level security;
drop policy if exists "ver mi plan" on public.nube_planes;
create policy "ver mi plan" on public.nube_planes
  for select using (auth.uid() = user_id);
-- (sin políticas de insert/update/delete: el cliente no puede darse plan solo)

-- 2) Datos del salón: una fila por registro (cita, cliente, producto...).
create table if not exists public.salon_items (
  user_id    uuid not null references auth.users(id) on delete cascade,
  tipo       text not null,
  id         text not null,
  data       jsonb,
  borrado    boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, tipo, id)
);
create index if not exists salon_items_sync on public.salon_items (user_id, updated_at);
alter table public.salon_items enable row level security;

create or replace function public.plan_activo() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.nube_planes p
                 where p.user_id = auth.uid() and p.vence > now());
$$;

drop policy if exists "leer mis datos" on public.salon_items;
create policy "leer mis datos" on public.salon_items
  for select using (auth.uid() = user_id);
drop policy if exists "crear mis datos" on public.salon_items;
create policy "crear mis datos" on public.salon_items
  for insert with check (auth.uid() = user_id and public.plan_activo());
drop policy if exists "editar mis datos" on public.salon_items;
create policy "editar mis datos" on public.salon_items
  for update using (auth.uid() = user_id and public.plan_activo())
  with check (auth.uid() = user_id and public.plan_activo());

-- 3) Para ACTIVAR o RENOVAR un Plan Nube (lo corres tú cuando el cliente pague):
-- insert into public.nube_planes (user_id, email, salon, vence)
-- select id, email, 'Nombre del salón', now() + interval '1 year'
-- from auth.users where email = 'correo@delcliente.com'
-- on conflict (user_id) do update set vence = greatest(public.nube_planes.vence, now()) + interval '1 year';
