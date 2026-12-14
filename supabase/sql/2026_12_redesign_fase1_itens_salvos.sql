-- REDESIGN (dez/2026) -- Fase 1
--
-- Itens que a pessoa salva pra ver depois: versiculos do dia (Inicio)
-- e cultos (Explorar, Fase 2). Aparece em Perfil > Salvos.
--
-- 100% aditivo: tabela nova, nao mexe em nada que ja existe.
--
--   tipo   'versiculo' | 'culto'
--   chave  identificador estavel do item:
--            versiculo -> "Tiago 1:2-4|NVI"
--            culto     -> id do video no YouTube
--   dados  copia do que precisa pra exibir sem chamar API de novo
--          (texto/referencia do versiculo; titulo/data do culto)

create table if not exists public.itens_salvos (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  tipo text not null check (tipo in ('versiculo', 'culto')),
  chave text not null,
  dados jsonb not null default '{}'::jsonb,
  criado_em timestamptz not null default now(),
  unique (profile_id, tipo, chave)
);

create index if not exists itens_salvos_profile_idx
  on public.itens_salvos (profile_id, tipo, criado_em desc);

alter table public.itens_salvos enable row level security;

-- Cada pessoa so ve e mexe nos PROPRIOS itens salvos.
drop policy if exists "itens_salvos_select" on public.itens_salvos;
create policy "itens_salvos_select" on public.itens_salvos
  for select using (profile_id = auth.uid());

drop policy if exists "itens_salvos_insert" on public.itens_salvos;
create policy "itens_salvos_insert" on public.itens_salvos
  for insert with check (profile_id = auth.uid());

drop policy if exists "itens_salvos_delete" on public.itens_salvos;
create policy "itens_salvos_delete" on public.itens_salvos
  for delete using (profile_id = auth.uid());

select 'Tabela itens_salvos criada.' as status;
