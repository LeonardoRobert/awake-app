-- REDESIGN (dez/2026) -- Fase 3: Avisos
--
-- Cria (tudo novo, nada existente e' apagado):
--   grupos_pequenos / grupo_pequeno_membros   -- Genesis, Next, One...
--   avisos / aviso_publicos / aviso_leituras  -- o feed
--   aviso_reacoes / comentario_reacoes        -- reacoes com emoji
--   aviso_comentarios / comentario_denuncias  -- comentarios
--   preferencias_notificacao                  -- liga/desliga push por tipo
--   bucket de imagens "avisos"
--   funcoes (RPC) usadas pelo app
--
-- UNICA alteracao em algo que ja existe: trigger_notificar_novo_evento()
-- passa a respeitar a preferencia "eventos" de cada pessoa (o resto da
-- funcao continua igual -- ver o fim do arquivo).
--
-- Pode rodar de novo sem problema (if not exists / or replace).

-- =====================================================================
-- 0) Ajudantes
-- =====================================================================
create or replace function public.eh_lider_de(p_uid uuid, p_ministerio text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from profile_ministerios
    where profile_id = p_uid and ministerio = p_ministerio and papel::text = 'lider'
  );
$$;

create or replace function public.eh_admin_uid(p_uid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = p_uid and papel::text in ('admin', 'admin_financeiro'));
$$;

-- =====================================================================
-- 1) Grupos pequenos
-- =====================================================================
-- "categoria_vinculada": quem e' do Awake e tem essa categoria
-- (genesis/next/one, calculada automaticamente no perfil) ja faz parte
-- do grupo, sem precisar cadastrar um a um -- e acompanha sozinho
-- quando a categoria muda. grupo_pequeno_membros serve pra incluir
-- gente a mais e, principalmente, pra marcar os LIDERES de cada grupo.
create table if not exists public.grupos_pequenos (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  nome text not null,
  categoria_vinculada text,
  ativo boolean not null default true,
  ordem int not null default 100,
  criado_em timestamptz not null default now()
);

create table if not exists public.grupo_pequeno_membros (
  grupo_id uuid not null references public.grupos_pequenos(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  eh_lider boolean not null default false,
  criado_em timestamptz not null default now(),
  primary key (grupo_id, profile_id)
);

insert into public.grupos_pequenos (slug, nome, categoria_vinculada, ordem) values
  ('genesis', 'Genesis', 'genesis', 10),
  ('next', 'Next', 'next', 20),
  ('one', 'One', 'one', 30)
on conflict (slug) do nothing;

alter table public.grupos_pequenos enable row level security;
alter table public.grupo_pequeno_membros enable row level security;

drop policy if exists "grupos_pequenos_select" on public.grupos_pequenos;
create policy "grupos_pequenos_select" on public.grupos_pequenos
  for select using (auth.uid() is not null);
drop policy if exists "grupos_pequenos_admin" on public.grupos_pequenos;
create policy "grupos_pequenos_admin" on public.grupos_pequenos
  for all using (is_admin()) with check (is_admin());

drop policy if exists "grupo_membros_select" on public.grupo_pequeno_membros;
create policy "grupo_membros_select" on public.grupo_pequeno_membros
  for select using (auth.uid() is not null);
drop policy if exists "grupo_membros_admin" on public.grupo_pequeno_membros;
create policy "grupo_membros_admin" on public.grupo_pequeno_membros
  for all using (is_admin()) with check (is_admin());

-- Grupos de que a pessoa participa (cadastrada OU pela categoria).
create or replace function public.grupos_da_pessoa(p_uid uuid)
returns setof uuid language sql stable security definer set search_path = public as $$
  select grupo_id from grupo_pequeno_membros where profile_id = p_uid
  union
  select g.id
  from grupos_pequenos g
  join profiles p on p.id = p_uid and p.categoria::text = g.categoria_vinculada
  where g.ativo
    and g.categoria_vinculada is not null
    and exists (select 1 from profile_ministerios pm where pm.profile_id = p_uid and pm.ministerio = 'awake');
$$;

create or replace function public.lidera_grupo(p_uid uuid, p_grupo uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from grupo_pequeno_membros where profile_id = p_uid and grupo_id = p_grupo and eh_lider);
$$;

-- =====================================================================
-- 2) Avisos
-- =====================================================================
create table if not exists public.avisos (
  id uuid primary key default gen_random_uuid(),
  autor_id uuid not null references public.profiles(id) on delete cascade,
  titulo text,
  texto text not null check (length(trim(texto)) > 0),
  imagem_url text,
  link_url text,
  publico_igreja boolean not null default false,   -- igreja toda (so admin)
  fixado boolean not null default false,           -- fixado no topo (so admin)
  comentarios_ativos boolean not null default true,
  criado_em timestamptz not null default now(),
  editado_em timestamptz
);
create index if not exists avisos_criado_idx on public.avisos (criado_em desc);

-- Publico do aviso: um ou mais ministerios e/ou grupos pequenos.
create table if not exists public.aviso_publicos (
  id uuid primary key default gen_random_uuid(),
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  ministerio text,
  grupo_id uuid references public.grupos_pequenos(id) on delete cascade,
  check ((ministerio is not null) <> (grupo_id is not null))
);
create index if not exists aviso_publicos_aviso_idx on public.aviso_publicos (aviso_id);

create table if not exists public.aviso_leituras (
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  lido_em timestamptz not null default now(),
  primary key (aviso_id, profile_id)
);

-- Uma reacao por pessoa por aviso (escolher outra troca; tocar de novo
-- remove). Emoji salvo como texto Unicode -- cada aparelho desenha o seu.
create table if not exists public.aviso_reacoes (
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (length(emoji) between 1 and 16),
  criado_em timestamptz not null default now(),
  primary key (aviso_id, profile_id)
);

create table if not exists public.aviso_comentarios (
  id uuid primary key default gen_random_uuid(),
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  autor_id uuid not null references public.profiles(id) on delete cascade,
  texto text not null check (length(trim(texto)) > 0 and length(texto) <= 2000),
  criado_em timestamptz not null default now()
);
create index if not exists aviso_comentarios_aviso_idx on public.aviso_comentarios (aviso_id, criado_em);

create table if not exists public.comentario_reacoes (
  comentario_id uuid not null references public.aviso_comentarios(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (length(emoji) between 1 and 16),
  criado_em timestamptz not null default now(),
  primary key (comentario_id, profile_id)
);

create table if not exists public.comentario_denuncias (
  id uuid primary key default gen_random_uuid(),
  comentario_id uuid not null references public.aviso_comentarios(id) on delete cascade,
  denunciante_id uuid not null references public.profiles(id) on delete cascade,
  motivo text,
  resolvida boolean not null default false,
  criado_em timestamptz not null default now(),
  unique (comentario_id, denunciante_id)
);

-- Preferencias de push por tipo. Sem linha = tudo ligado.
create table if not exists public.preferencias_notificacao (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  avisos boolean not null default true,
  comentarios boolean not null default true,
  eventos boolean not null default true,
  ao_vivo boolean not null default true,
  atualizado_em timestamptz not null default now()
);

-- Quem pode ver o aviso: autor, admin, todo mundo (igreja toda), ou
-- quem participa de algum ministerio/grupo do publico.
create or replace function public.pode_ver_aviso(p_aviso uuid, p_uid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from avisos a
    where a.id = p_aviso
      and (
        a.autor_id = p_uid
        or a.publico_igreja
        or eh_admin_uid(p_uid)
        or exists (
          select 1 from aviso_publicos ap
          where ap.aviso_id = a.id
            and (
              (ap.ministerio is not null and exists (
                 select 1 from profile_ministerios pm
                 where pm.profile_id = p_uid and pm.ministerio = ap.ministerio))
              or (ap.grupo_id is not null and ap.grupo_id in (select grupos_da_pessoa(p_uid)))
            )
        )
      )
  );
$$;

-- Pode moderar (apagar comentarios, desligar comentarios): autor ou admin.
create or replace function public.pode_moderar_aviso(p_aviso uuid, p_uid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select eh_admin_uid(p_uid) or exists (select 1 from avisos where id = p_aviso and autor_id = p_uid);
$$;

-- RLS ------------------------------------------------------------------
alter table public.avisos enable row level security;
alter table public.aviso_publicos enable row level security;
alter table public.aviso_leituras enable row level security;
alter table public.aviso_reacoes enable row level security;
alter table public.aviso_comentarios enable row level security;
alter table public.comentario_reacoes enable row level security;
alter table public.comentario_denuncias enable row level security;
alter table public.preferencias_notificacao enable row level security;

-- avisos: criar so pela funcao publicar_aviso (valida o publico).
drop policy if exists "avisos_select" on public.avisos;
create policy "avisos_select" on public.avisos for select using (pode_ver_aviso(id, auth.uid()));
drop policy if exists "avisos_update" on public.avisos;
create policy "avisos_update" on public.avisos for update
  using (autor_id = auth.uid() or is_admin()) with check (autor_id = auth.uid() or is_admin());
drop policy if exists "avisos_delete" on public.avisos;
create policy "avisos_delete" on public.avisos for delete using (autor_id = auth.uid() or is_admin());

-- So admin fixa/desfixa ou muda pra "igreja toda".
create or replace function public.trigger_avisos_protege_campos()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (new.fixado is distinct from old.fixado or new.publico_igreja is distinct from old.publico_igreja)
     and not eh_admin_uid(auth.uid()) then
    raise exception 'Só a administração pode fixar avisos ou publicar para a igreja toda.';
  end if;
  new.autor_id := old.autor_id;
  new.criado_em := old.criado_em;
  return new;
end;
$$;
drop trigger if exists trg_avisos_protege_campos on public.avisos;
create trigger trg_avisos_protege_campos before update on public.avisos
  for each row execute function public.trigger_avisos_protege_campos();

drop policy if exists "aviso_publicos_select" on public.aviso_publicos;
create policy "aviso_publicos_select" on public.aviso_publicos
  for select using (pode_ver_aviso(aviso_id, auth.uid()));

drop policy if exists "aviso_leituras_own" on public.aviso_leituras;
create policy "aviso_leituras_own" on public.aviso_leituras
  for all using (profile_id = auth.uid()) with check (profile_id = auth.uid());

drop policy if exists "aviso_reacoes_select" on public.aviso_reacoes;
create policy "aviso_reacoes_select" on public.aviso_reacoes
  for select using (pode_ver_aviso(aviso_id, auth.uid()));
drop policy if exists "aviso_reacoes_own" on public.aviso_reacoes;
create policy "aviso_reacoes_own" on public.aviso_reacoes
  for insert with check (profile_id = auth.uid() and pode_ver_aviso(aviso_id, auth.uid()));
drop policy if exists "aviso_reacoes_update" on public.aviso_reacoes;
create policy "aviso_reacoes_update" on public.aviso_reacoes
  for update using (profile_id = auth.uid()) with check (profile_id = auth.uid());
drop policy if exists "aviso_reacoes_delete" on public.aviso_reacoes;
create policy "aviso_reacoes_delete" on public.aviso_reacoes
  for delete using (profile_id = auth.uid());

drop policy if exists "aviso_comentarios_select" on public.aviso_comentarios;
create policy "aviso_comentarios_select" on public.aviso_comentarios
  for select using (pode_ver_aviso(aviso_id, auth.uid()));
drop policy if exists "aviso_comentarios_insert" on public.aviso_comentarios;
create policy "aviso_comentarios_insert" on public.aviso_comentarios
  for insert with check (
    autor_id = auth.uid()
    and pode_ver_aviso(aviso_id, auth.uid())
    and exists (select 1 from avisos where id = aviso_id and comentarios_ativos)
  );
drop policy if exists "aviso_comentarios_delete" on public.aviso_comentarios;
create policy "aviso_comentarios_delete" on public.aviso_comentarios
  for delete using (autor_id = auth.uid() or pode_moderar_aviso(aviso_id, auth.uid()));

drop policy if exists "comentario_reacoes_select" on public.comentario_reacoes;
create policy "comentario_reacoes_select" on public.comentario_reacoes
  for select using (exists (
    select 1 from aviso_comentarios c where c.id = comentario_id and pode_ver_aviso(c.aviso_id, auth.uid())));
drop policy if exists "comentario_reacoes_insert" on public.comentario_reacoes;
create policy "comentario_reacoes_insert" on public.comentario_reacoes
  for insert with check (profile_id = auth.uid() and exists (
    select 1 from aviso_comentarios c where c.id = comentario_id and pode_ver_aviso(c.aviso_id, auth.uid())));
drop policy if exists "comentario_reacoes_update" on public.comentario_reacoes;
create policy "comentario_reacoes_update" on public.comentario_reacoes
  for update using (profile_id = auth.uid()) with check (profile_id = auth.uid());
drop policy if exists "comentario_reacoes_delete" on public.comentario_reacoes;
create policy "comentario_reacoes_delete" on public.comentario_reacoes
  for delete using (profile_id = auth.uid());

drop policy if exists "comentario_denuncias_insert" on public.comentario_denuncias;
create policy "comentario_denuncias_insert" on public.comentario_denuncias
  for insert with check (denunciante_id = auth.uid());
drop policy if exists "comentario_denuncias_admin" on public.comentario_denuncias;
create policy "comentario_denuncias_admin" on public.comentario_denuncias
  for select using (is_admin() or denunciante_id = auth.uid());
drop policy if exists "comentario_denuncias_update" on public.comentario_denuncias;
create policy "comentario_denuncias_update" on public.comentario_denuncias
  for update using (is_admin()) with check (is_admin());

drop policy if exists "preferencias_notificacao_own" on public.preferencias_notificacao;
create policy "preferencias_notificacao_own" on public.preferencias_notificacao
  for all using (profile_id = auth.uid()) with check (profile_id = auth.uid());

-- =====================================================================
-- 3) Notificacao respeitando a preferencia de cada pessoa
-- =====================================================================
-- p_tipo: 'avisos' | 'comentarios' | 'eventos' | 'ao_vivo'. Quem nao
-- tem linha em preferencias_notificacao recebe tudo (padrao ligado).
create or replace function public.notificar_por_preferencia(
  p_ids uuid[], p_tipo text, p_titulo text, p_mensagem text, p_dados jsonb default '{}'::jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_ids uuid[];
begin
  if p_ids is null or array_length(p_ids, 1) is null then return; end if;
  select array_agg(u) into v_ids
  from unnest(p_ids) as u
  where not exists (
    select 1 from preferencias_notificacao pn
    where pn.profile_id = u
      and case p_tipo
            when 'avisos' then not pn.avisos
            when 'comentarios' then not pn.comentarios
            when 'eventos' then not pn.eventos
            when 'ao_vivo' then not pn.ao_vivo
            else false
          end
  );
  perform notificar(v_ids, p_titulo, p_mensagem, p_dados);
end;
$$;

-- Novo comentario -> avisa o autor do aviso (se nao foi ele mesmo).
create or replace function public.trigger_notificar_comentario()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_autor uuid;
  v_nome text;
begin
  select autor_id into v_autor from avisos where id = new.aviso_id;
  if v_autor is null or v_autor = new.autor_id then return new; end if;
  select split_part(coalesce(nome, 'Alguém'), ' ', 1) into v_nome from profiles where id = new.autor_id;
  perform notificar_por_preferencia(
    array[v_autor], 'comentarios',
    v_nome || ' comentou no seu aviso',
    left(new.texto, 120),
    jsonb_build_object('tipo', 'aviso', 'aviso_id', new.aviso_id)
  );
  return new;
end;
$$;
drop trigger if exists trg_notificar_comentario on public.aviso_comentarios;
create trigger trg_notificar_comentario after insert on public.aviso_comentarios
  for each row execute function public.trigger_notificar_comentario();

-- =====================================================================
-- 4) Funcoes usadas pelo app
-- =====================================================================

-- Publicos que a pessoa pode escolher ao criar um aviso.
create or replace function public.publicos_disponiveis()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_admin boolean := eh_admin_uid(v_uid);
begin
  return jsonb_build_object(
    'igreja', v_admin,
    'ministerios', coalesce((
      select jsonb_agg(jsonb_build_object('slug', m, 'nome', coalesce(gc.nome, null)) order by m)
      from (
        select distinct pm.ministerio as m from profile_ministerios pm
        where v_admin or (pm.profile_id = v_uid and pm.papel::text = 'lider')
        union
        select unnest(array['awake','homens','mulheres','criancas','danca','diaconos','louvor',
                            'midia','multimidia','teatro','coral','intercessao']) where v_admin
      ) x
      left join grupos_casais_catalogo gc on gc.slug = replace(x.m, 'casais_', '')
    ), '[]'::jsonb),
    'grupos', coalesce((
      select jsonb_agg(jsonb_build_object('id', g.id, 'nome', g.nome) order by g.ordem)
      from grupos_pequenos g
      where g.ativo and (v_admin or lidera_grupo(v_uid, g.id))
    ), '[]'::jsonb)
  );
end;
$$;

-- Publica um aviso (valida o publico e notifica quem pode ver).
create or replace function public.publicar_aviso(
  p_texto text,
  p_titulo text default null,
  p_imagem_url text default null,
  p_link_url text default null,
  p_igreja boolean default false,
  p_ministerios text[] default '{}',
  p_grupos uuid[] default '{}',
  p_fixado boolean default false
) returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_admin boolean := eh_admin_uid(v_uid);
  v_id uuid;
  v_m text;
  v_g uuid;
  v_ids uuid[];
  v_nome text;
begin
  if v_uid is null then raise exception 'Faça login para publicar.'; end if;
  if coalesce(trim(p_texto), '') = '' then raise exception 'Escreva o texto do aviso.'; end if;
  if (p_igreja or p_fixado) and not v_admin then
    raise exception 'Só a administração pode publicar para a igreja toda ou fixar avisos.';
  end if;
  if not p_igreja and coalesce(array_length(p_ministerios, 1), 0) = 0 and coalesce(array_length(p_grupos, 1), 0) = 0 then
    raise exception 'Escolha para quem é o aviso.';
  end if;
  foreach v_m in array coalesce(p_ministerios, '{}') loop
    if not v_admin and not eh_lider_de(v_uid, v_m) then
      raise exception 'Você não lidera o ministério %.', v_m;
    end if;
  end loop;
  foreach v_g in array coalesce(p_grupos, '{}') loop
    if not v_admin and not lidera_grupo(v_uid, v_g) then
      raise exception 'Você não lidera esse grupo.';
    end if;
  end loop;

  insert into avisos (autor_id, titulo, texto, imagem_url, link_url, publico_igreja, fixado)
  values (v_uid, nullif(trim(p_titulo), ''), trim(p_texto), nullif(trim(p_imagem_url), ''),
          nullif(trim(p_link_url), ''), p_igreja, p_fixado)
  returning id into v_id;

  insert into aviso_publicos (aviso_id, ministerio) select v_id, unnest(coalesce(p_ministerios, '{}'));
  insert into aviso_publicos (aviso_id, grupo_id) select v_id, unnest(coalesce(p_grupos, '{}'));
  insert into aviso_leituras (aviso_id, profile_id) values (v_id, v_uid) on conflict do nothing;

  -- Quem recebe o push (menos o proprio autor).
  select array_agg(p.id) into v_ids
  from profiles p
  where p.id <> v_uid and coalesce(p.ativo, true) and pode_ver_aviso(v_id, p.id)
    and (p_igreja or not eh_admin_uid(p.id)  -- admin ve tudo, mas so recebe push do que e' pra ele
         or exists (select 1 from aviso_publicos ap where ap.aviso_id = v_id
                    and ((ap.ministerio is not null and exists (select 1 from profile_ministerios pm
                          where pm.profile_id = p.id and pm.ministerio = ap.ministerio))
                      or (ap.grupo_id is not null and ap.grupo_id in (select grupos_da_pessoa(p.id))))));
  select split_part(coalesce(nome, ''), ' ', 1) into v_nome from profiles where id = v_uid;
  perform notificar_por_preferencia(
    v_ids, 'avisos',
    coalesce(nullif(trim(p_titulo), ''), 'Novo aviso de ' || v_nome),
    left(trim(p_texto), 140),
    jsonb_build_object('tipo', 'aviso', 'aviso_id', v_id)
  );
  return v_id;
end;
$$;

-- JSON de um aviso pro app (usado pelo feed e pelo detalhe).
create or replace function public._aviso_json(p_aviso uuid, p_uid uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', a.id,
    'titulo', a.titulo,
    'texto', a.texto,
    'imagem_url', a.imagem_url,
    'link_url', a.link_url,
    'publico_igreja', a.publico_igreja,
    'fixado', a.fixado,
    'comentarios_ativos', a.comentarios_ativos,
    'criado_em', a.criado_em,
    'autor', (select jsonb_build_object('id', p.id, 'nome', p.nome, 'foto_url', p.foto_url)
              from profiles p where p.id = a.autor_id),
    'publicos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'ministerio', ap.ministerio,
               'ministerio_nome', gc.nome,
               'grupo_id', ap.grupo_id,
               'grupo_nome', g.nome))
      from aviso_publicos ap
      left join grupos_pequenos g on g.id = ap.grupo_id
      left join grupos_casais_catalogo gc on ap.ministerio like 'casais_%' and gc.slug = replace(ap.ministerio, 'casais_', '')
      where ap.aviso_id = a.id), '[]'::jsonb),
    'lido', exists (select 1 from aviso_leituras l where l.aviso_id = a.id and l.profile_id = p_uid),
    'minha_reacao', (select emoji from aviso_reacoes r where r.aviso_id = a.id and r.profile_id = p_uid),
    'reacoes', coalesce((
      select jsonb_agg(jsonb_build_object('emoji', emoji, 'total', total) order by total desc, primeira)
      from (select emoji, count(*) as total, min(criado_em) as primeira
            from aviso_reacoes where aviso_id = a.id group by emoji) r), '[]'::jsonb),
    'total_comentarios', (select count(*) from aviso_comentarios c where c.aviso_id = a.id),
    'pode_moderar', (a.autor_id = p_uid or eh_admin_uid(p_uid)),
    'eh_autor', a.autor_id = p_uid
  )
  from avisos a
  where a.id = p_aviso;
$$;

-- Feed: fixados primeiro, depois os mais recentes (ate p_limite).
create or replace function public.feed_avisos(p_limite int default 100)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_aviso_json(a.id, auth.uid()) order by a.fixado desc, a.criado_em desc), '[]'::jsonb)
  from (
    select * from avisos
    where pode_ver_aviso(id, auth.uid())
    order by fixado desc, criado_em desc
    limit greatest(p_limite, 1)
  ) a;
$$;

create or replace function public.aviso_detalhe(p_aviso uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select _aviso_json(p_aviso, auth.uid())
  where pode_ver_aviso(p_aviso, auth.uid());
$$;

create or replace function public.comentarios_do_aviso(p_aviso uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id,
      'texto', c.texto,
      'criado_em', c.criado_em,
      'autor', (select jsonb_build_object('id', p.id, 'nome', p.nome, 'foto_url', p.foto_url)
                from profiles p where p.id = c.autor_id),
      'minha_reacao', (select emoji from comentario_reacoes r where r.comentario_id = c.id and r.profile_id = auth.uid()),
      'reacoes', coalesce((
        select jsonb_agg(jsonb_build_object('emoji', emoji, 'total', total) order by total desc)
        from (select emoji, count(*) as total from comentario_reacoes
              where comentario_id = c.id group by emoji) r), '[]'::jsonb),
      'pode_apagar', (c.autor_id = auth.uid() or pode_moderar_aviso(c.aviso_id, auth.uid()))
    ) order by c.criado_em), '[]'::jsonb)
  from aviso_comentarios c
  where c.aviso_id = p_aviso and pode_ver_aviso(p_aviso, auth.uid());
$$;

-- Quem reagiu (p_tipo: 'aviso' | 'comentario').
create or replace function public.quem_reagiu(p_tipo text, p_id uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('nome', p.nome, 'foto_url', p.foto_url, 'emoji', x.emoji)
                            order by x.criado_em), '[]'::jsonb)
  from (
    select profile_id, emoji, criado_em from aviso_reacoes
    where p_tipo = 'aviso' and aviso_id = p_id and pode_ver_aviso(p_id, auth.uid())
    union all
    select r.profile_id, r.emoji, r.criado_em from comentario_reacoes r
    join aviso_comentarios c on c.id = r.comentario_id
    where p_tipo = 'comentario' and r.comentario_id = p_id and pode_ver_aviso(c.aviso_id, auth.uid())
  ) x
  join profiles p on p.id = x.profile_id;
$$;

create or replace function public.marcar_avisos_lidos(p_ids uuid[])
returns void language sql security definer set search_path = public as $$
  insert into aviso_leituras (aviso_id, profile_id)
  select a, auth.uid() from unnest(p_ids) a
  where pode_ver_aviso(a, auth.uid())
  on conflict do nothing;
$$;

grant execute on function public.publicos_disponiveis() to authenticated;
grant execute on function public.publicar_aviso(text, text, text, text, boolean, text[], uuid[], boolean) to authenticated;
grant execute on function public.feed_avisos(int) to authenticated;
grant execute on function public.aviso_detalhe(uuid) to authenticated;
grant execute on function public.comentarios_do_aviso(uuid) to authenticated;
grant execute on function public.quem_reagiu(text, uuid) to authenticated;
grant execute on function public.marcar_avisos_lidos(uuid[]) to authenticated;

-- =====================================================================
-- 5) Imagens dos avisos (bucket publico pra leitura)
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('avisos', 'avisos', true)
on conflict (id) do nothing;

drop policy if exists "avisos_leitura_publica" on storage.objects;
create policy "avisos_leitura_publica" on storage.objects
  for select using (bucket_id = 'avisos');
drop policy if exists "avisos_escrita_autenticado" on storage.objects;
create policy "avisos_escrita_autenticado" on storage.objects
  for insert with check (bucket_id = 'avisos' and auth.role() = 'authenticated');
drop policy if exists "avisos_delete_dono" on storage.objects;
create policy "avisos_delete_dono" on storage.objects
  for delete using (bucket_id = 'avisos' and owner = auth.uid());

-- =====================================================================
-- 6) Evento novo respeita a preferencia "eventos"
-- =====================================================================
-- Mesma funcao de 2026_suprimir_notificacao_teste.sql; a unica mudanca
-- e' chamar notificar_por_preferencia(..., 'eventos', ...) no lugar de
-- notificar(...).
create or replace function public.trigger_notificar_novo_evento()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_ids uuid[];
  v_eh_teste boolean;
begin
  if new.criado_por is not null then
    select coalesce(eh_conta_teste, false) into v_eh_teste from profiles where id = new.criado_por;
    if v_eh_teste then
      return new;
    end if;
  end if;

  v_ids := public.audiencia_evento(new.escopo::text);
  perform public.notificar_por_preferencia(
    v_ids,
    'eventos',
    'Novo evento: ' || new.titulo,
    to_char(new.data_inicio, 'DD/MM') || ' — confira os detalhes no app.',
    jsonb_build_object('tipo', 'novo_evento', 'evento_id', new.id)
  );
  return new;
end;
$function$;

select 'Fase 3: avisos, reações, comentários, grupos pequenos e preferências criados.' as status;
