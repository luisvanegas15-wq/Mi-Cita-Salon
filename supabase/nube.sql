-- MiCita Salón · Plan Nube (LV Studio)
-- Va en el proyecto Academia-LV (comparte proyecto; tablas con prefijo micita_).
-- Pega TODO este archivo en Supabase > SQL Editor > New query > Run.

-- 1) Planes Nube: solo tú (LV Studio) los creas o renuevas desde el panel de Supabase.
create table if not exists public.micita_planes (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  email      text,
  salon      text,
  vence      timestamptz not null,
  creado     timestamptz not null default now()
);
alter table public.micita_planes enable row level security;
drop policy if exists "micita ver mi plan" on public.micita_planes;
create policy "micita ver mi plan" on public.micita_planes
  for select using (auth.uid() = user_id);
-- (sin políticas de insert/update/delete: el cliente no puede darse plan solo)

-- 2) Datos del salón: una fila por registro (cita, cliente, producto...).
create table if not exists public.micita_items (
  user_id    uuid not null references auth.users(id) on delete cascade,
  tipo       text not null,
  id         text not null,
  data       jsonb,
  borrado    boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, tipo, id)
);
create index if not exists micita_items_sync on public.micita_items (user_id, updated_at);
alter table public.micita_items enable row level security;

create or replace function public.micita_plan_activo() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.micita_planes p
                 where p.user_id = auth.uid() and p.vence > now());
$$;

drop policy if exists "micita leer" on public.micita_items;
create policy "micita leer" on public.micita_items
  for select using (auth.uid() = user_id);
drop policy if exists "micita crear" on public.micita_items;
create policy "micita crear" on public.micita_items
  for insert with check (auth.uid() = user_id and public.micita_plan_activo());
drop policy if exists "micita editar" on public.micita_items;
create policy "micita editar" on public.micita_items
  for update using (auth.uid() = user_id and public.micita_plan_activo())
  with check (auth.uid() = user_id and public.micita_plan_activo());

-- 3) Para ACTIVAR o RENOVAR un Plan Nube (lo corres tú cuando el cliente pague):
-- insert into public.micita_planes (user_id, email, salon, vence)
-- select id, email, 'Nombre del salón', now() + interval '1 year'
-- from auth.users where email = 'correo@delcliente.com'
-- on conflict (user_id) do update set vence = greatest(public.micita_planes.vence, now()) + interval '1 year';
