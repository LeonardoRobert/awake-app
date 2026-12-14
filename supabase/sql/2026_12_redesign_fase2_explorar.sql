-- REDESIGN (dez/2026) -- Fase 2: Explorar (cultos do YouTube) + anotacoes
--
-- 100% aditivo: so cria tabelas novas. Nao mexe em nada que ja existe.
--
-- 1) cultos_categorias_regras -- como o app decide a categoria de cada
--    video (Culto da Familia, EBD, Culto de Celebracao, Santa Ceia,
--    Outros eventos). Configuravel: o admin pode incluir/alterar regras
--    sem precisar de versao nova do app.
-- 2) cultos_info -- pregador e passagem de cada culto (a descricao dos
--    videos no YouTube nao traz isso). Preenchido pelo admin na tela do
--    culto. Tambem permite forcar a categoria de um video especifico.
-- 3) anotacoes_culto -- as anotacoes pessoais de cada membro, vinculadas
--    ao video. So a propria pessoa ve.

-- =====================================================================
-- 1) Regras de categoria
-- =====================================================================
-- Uma regra "bate" com o video quando TODOS os campos preenchidos batem:
--   palavra_chave  trecho do titulo (sem diferenciar maiuscula/acento)
--   playlist_id    o video esta nessa playlist do YouTube
--   dia_semana     0=domingo ... 6=sabado (data/hora vem do titulo)
--   hora_min/max   faixa de horario de inicio (inclusive), ex: 17 a 20
-- A primeira regra que bater (menor "prioridade") define a categoria.
-- Nenhuma bateu => "Outros eventos".
create table if not exists public.cultos_categorias_regras (
  id uuid primary key default gen_random_uuid(),
  categoria text not null,
  palavra_chave text,
  playlist_id text,
  dia_semana smallint check (dia_semana between 0 and 6),
  hora_min smallint check (hora_min between 0 and 23),
  hora_max smallint check (hora_max between 0 and 23),
  prioridade int not null default 100,
  ativo boolean not null default true,
  criado_em timestamptz not null default now()
);

alter table public.cultos_categorias_regras enable row level security;

drop policy if exists "cultos_regras_select" on public.cultos_categorias_regras;
create policy "cultos_regras_select" on public.cultos_categorias_regras
  for select using (auth.uid() is not null);

drop policy if exists "cultos_regras_admin" on public.cultos_categorias_regras;
create policy "cultos_regras_admin" on public.cultos_categorias_regras
  for all using (is_admin()) with check (is_admin());

-- Regras iniciais, montadas a partir dos titulos reais do canal
-- (ex: "Culto Da Família | 19:30h - 09/12/2026", "Fé e Saúde Emocional
-- - EBD | 9h - 06/12/2026", "Uma Vida Eterna de Gratidão | 18h -
-- 13/12/2026" = domingo a noite = Celebracao). So insere se a tabela
-- estiver vazia, pra poder rodar este arquivo de novo sem duplicar.
insert into public.cultos_categorias_regras (categoria, palavra_chave, dia_semana, hora_min, hora_max, prioridade)
select * from (values
  ('Santa Ceia',          'santa ceia',  null::smallint, null::smallint, null::smallint, 10),
  ('EBD',                 'ebd',         null, null, null, 20),
  ('EBD',                 'escola biblica', null, null, null, 21),
  ('Culto da Família',    'culto da familia', null, null, null, 30),
  ('Culto de Celebração', 'celebracao',  null, null, null, 40),
  -- Sem palavra-chave no titulo (titulo = tema da mensagem):
  ('Culto de Celebração', null,          0,    16,   21,   50),  -- domingo a noite
  ('Culto da Família',    null,          3,    18,   21,   60)   -- quarta a noite
) as v(categoria, palavra_chave, dia_semana, hora_min, hora_max, prioridade)
where not exists (select 1 from public.cultos_categorias_regras);

-- =====================================================================
-- 2) Informacoes do culto (pregador, passagem, categoria forcada)
-- =====================================================================
create table if not exists public.cultos_info (
  video_id text primary key,               -- id do video no YouTube
  pregador text,
  passagem text,                           -- ex: "Tiago 1:2-4"
  categoria text,                          -- se preenchido, ignora as regras
  atualizado_por uuid references public.profiles(id) on delete set null,
  atualizado_em timestamptz not null default now()
);

alter table public.cultos_info enable row level security;

drop policy if exists "cultos_info_select" on public.cultos_info;
create policy "cultos_info_select" on public.cultos_info
  for select using (auth.uid() is not null);

drop policy if exists "cultos_info_admin" on public.cultos_info;
create policy "cultos_info_admin" on public.cultos_info
  for all using (is_admin()) with check (is_admin());

-- =====================================================================
-- 3) Anotacoes de culto (pessoais)
-- =====================================================================
create table if not exists public.anotacoes_culto (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  video_id text not null,
  -- Copia do culto no momento da anotacao, pra lista do Perfil abrir
  -- rapido (sem chamar o YouTube) e poder filtrar por categoria.
  culto_titulo text not null,
  culto_categoria text not null,
  culto_data timestamptz,
  texto text not null check (length(trim(texto)) > 0),
  passagem text,
  cor text not null default 'nenhuma' check (cor in ('nenhuma', 'clara', 'escura')),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create index if not exists anotacoes_culto_profile_idx
  on public.anotacoes_culto (profile_id, criado_em desc);
create index if not exists anotacoes_culto_video_idx
  on public.anotacoes_culto (profile_id, video_id);

alter table public.anotacoes_culto enable row level security;

-- So a propria pessoa ve e mexe nas suas anotacoes (nem admin ve).
drop policy if exists "anotacoes_select" on public.anotacoes_culto;
create policy "anotacoes_select" on public.anotacoes_culto
  for select using (profile_id = auth.uid());

drop policy if exists "anotacoes_insert" on public.anotacoes_culto;
create policy "anotacoes_insert" on public.anotacoes_culto
  for insert with check (profile_id = auth.uid());

drop policy if exists "anotacoes_update" on public.anotacoes_culto;
create policy "anotacoes_update" on public.anotacoes_culto
  for update using (profile_id = auth.uid()) with check (profile_id = auth.uid());

drop policy if exists "anotacoes_delete" on public.anotacoes_culto;
create policy "anotacoes_delete" on public.anotacoes_culto
  for delete using (profile_id = auth.uid());

select 'Fase 2: cultos_categorias_regras, cultos_info e anotacoes_culto criadas.' as status;
