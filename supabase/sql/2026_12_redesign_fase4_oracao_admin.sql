-- REDESIGN (dez/2026) -- Fase 4: Oracao (mural) + telas de administracao
--
-- O que muda:
--   pedidos_oracao  + colunas visibilidade / respondido / respondido_em
--                   (os pedidos ANTIGOS ficam 'lideranca' = continuam
--                   privados, como foram enviados)
--   testemunhos     + colunas aprovado / aprovado_por / aprovado_em /
--                   pedido_id (os ANTIGOS ficam nao aprovados -- so
--                   aparecem no mural depois que a lideranca aprovar)
--   oracao_orei     (novo) "Orei por voce"
--   + policies: o autor pode marcar o proprio pedido como respondido e
--     apagar os proprios pedidos/testemunhos
--   + funcoes do mural (escondem o autor dos pedidos anonimos -- a
--     tabela continua fechada: so autor e admin leem direto)
--   + funcoes de admin: denuncias, lideres de ministerio, grupos
--     pequenos e seus lideres
--
-- Nada e' apagado. Pode rodar de novo sem problema.

-- Remover acentos sem depender da extensao unaccent.
create or replace function public.unaccent_simples(p text)
returns text language sql immutable as $$
  select translate(coalesce(p, ''),
    'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ',
    'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC');
$$;

-- =====================================================================
-- 1) Pedidos de oracao
-- =====================================================================
alter table public.pedidos_oracao
  add column if not exists visibilidade text not null default 'lideranca',
  add column if not exists respondido boolean not null default false,
  add column if not exists respondido_em timestamptz;

do $$ begin
  alter table public.pedidos_oracao
    add constraint pedidos_oracao_visibilidade_check
    check (visibilidade in ('publico', 'anonimo', 'lideranca'));
exception when duplicate_object then null; end $$;

-- O autor pode atualizar o proprio pedido (marcar respondido) e
-- apagar. As policies de admin que ja existiam continuam valendo.
drop policy if exists "pedidos_oracao_update_dono" on public.pedidos_oracao;
create policy "pedidos_oracao_update_dono" on public.pedidos_oracao
  for update using (profile_id = auth.uid()) with check (profile_id = auth.uid());
drop policy if exists "pedidos_oracao_delete_dono" on public.pedidos_oracao;
create policy "pedidos_oracao_delete_dono" on public.pedidos_oracao
  for delete using (profile_id = auth.uid());

-- "Orei por voce"
create table if not exists public.oracao_orei (
  pedido_id uuid not null references public.pedidos_oracao(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  criado_em timestamptz not null default now(),
  primary key (pedido_id, profile_id)
);
alter table public.oracao_orei enable row level security;
drop policy if exists "oracao_orei_own" on public.oracao_orei;
create policy "oracao_orei_own" on public.oracao_orei
  for select using (profile_id = auth.uid());

-- =====================================================================
-- 2) Testemunhos
-- =====================================================================
alter table public.testemunhos
  add column if not exists aprovado boolean not null default false,
  add column if not exists aprovado_por uuid references public.profiles(id) on delete set null,
  add column if not exists aprovado_em timestamptz,
  add column if not exists pedido_id uuid references public.pedidos_oracao(id) on delete set null;

drop policy if exists "testemunhos_delete_dono" on public.testemunhos;
create policy "testemunhos_delete_dono" on public.testemunhos
  for delete using (profile_id = auth.uid());

-- =====================================================================
-- 3) Funcoes do mural
-- =====================================================================
-- Conta de teste so aparece pra conta de teste (mesma regra das
-- policies "ocultar_teste" que ja existem nessas tabelas).
create or replace function public._visivel_teste(p_profile uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select p_profile is null or not eh_conta_teste(p_profile) or is_conta_teste();
$$;

create or replace function public._pedido_json(p_pedido uuid, p_uid uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', p.id,
    'texto', p.texto,
    'criado_em', p.criado_em,
    'visibilidade', p.visibilidade,
    'respondido', p.respondido,
    'respondido_em', p.respondido_em,
    -- Anonimo: o nome NUNCA sai do banco (nem pro app).
    'autor', case when p.visibilidade = 'anonimo' and p.profile_id is distinct from p_uid then null
                  else (select jsonb_build_object('nome', pr.nome, 'foto_url', pr.foto_url)
                        from profiles pr where pr.id = p.profile_id) end,
    'total_orei', (select count(*) from oracao_orei o where o.pedido_id = p.id),
    'eu_orei', exists (select 1 from oracao_orei o where o.pedido_id = p.id and o.profile_id = p_uid),
    'eh_meu', p.profile_id = p_uid,
    'virou_testemunho', exists (select 1 from testemunhos t where t.pedido_id = p.id)
  )
  from pedidos_oracao p
  where p.id = p_pedido;
$$;

-- Mural: pedidos publicos e anonimos (os "so lideranca" nao entram).
create or replace function public.mural_pedidos(p_limite int default 200)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_pedido_json(p.id, auth.uid()) order by p.criado_em desc), '[]'::jsonb)
  from (
    select * from pedidos_oracao
    where visibilidade in ('publico', 'anonimo') and _visivel_teste(profile_id)
    order by criado_em desc
    limit greatest(p_limite, 1)
  ) p;
$$;

-- Perfil > Meus pedidos de oracao (todos, de qualquer visibilidade).
create or replace function public.meus_pedidos()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_pedido_json(p.id, auth.uid()) order by p.criado_em desc), '[]'::jsonb)
  from pedidos_oracao p
  where p.profile_id = auth.uid();
$$;

-- "Orei por voce": liga/desliga. Devolve o total atualizado.
create or replace function public.alternar_orei(p_pedido uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_existe boolean;
begin
  if not exists (select 1 from pedidos_oracao
                 where id = p_pedido and (visibilidade in ('publico', 'anonimo') or profile_id = v_uid)) then
    raise exception 'Pedido não encontrado.';
  end if;
  select exists (select 1 from oracao_orei where pedido_id = p_pedido and profile_id = v_uid) into v_existe;
  if v_existe then
    delete from oracao_orei where pedido_id = p_pedido and profile_id = v_uid;
  else
    insert into oracao_orei (pedido_id, profile_id) values (p_pedido, v_uid);
  end if;
  return jsonb_build_object(
    'eu_orei', not v_existe,
    'total_orei', (select count(*) from oracao_orei where pedido_id = p_pedido)
  );
end;
$$;

-- Mural de testemunhos: so os aprovados.
create or replace function public.mural_testemunhos(p_limite int default 200)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', t.id,
      'texto', t.texto,
      'criado_em', t.criado_em,
      'autor', case when t.anonimo and t.profile_id is distinct from auth.uid() then null
                    else (select jsonb_build_object('nome', pr.nome, 'foto_url', pr.foto_url)
                          from profiles pr where pr.id = t.profile_id) end,
      'eh_meu', t.profile_id = auth.uid()
    ) order by coalesce(t.aprovado_em, t.criado_em) desc), '[]'::jsonb)
  from (
    select * from testemunhos
    where aprovado and _visivel_teste(profile_id)
    order by coalesce(aprovado_em, criado_em) desc
    limit greatest(p_limite, 1)
  ) t;
$$;

-- Lideranca: aprovar (ou desaprovar) um testemunho.
create or replace function public.aprovar_testemunho(p_id uuid, p_aprovado boolean default true)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not eh_admin_uid(auth.uid()) then raise exception 'Só a liderança pastoral pode aprovar.'; end if;
  update testemunhos
     set aprovado = p_aprovado,
         aprovado_por = case when p_aprovado then auth.uid() end,
         aprovado_em = case when p_aprovado then now() end,
         lido = true
   where id = p_id;
end;
$$;

-- Lideranca: testemunhos aguardando aprovacao.
create or replace function public.testemunhos_pendentes()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', t.id,
      'texto', t.texto,
      'criado_em', t.criado_em,
      'anonimo', t.anonimo,
      'autor', (select jsonb_build_object('nome', pr.nome, 'foto_url', pr.foto_url)
                from profiles pr where pr.id = t.profile_id)
    ) order by t.criado_em), '[]'::jsonb)
  from testemunhos t
  where not t.aprovado and eh_admin_uid(auth.uid()) and _visivel_teste(t.profile_id);
$$;

-- =====================================================================
-- 4) Moderacao: comentarios denunciados (Avisos)
-- =====================================================================
create or replace function public.denuncias_pendentes()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by (x->>'ultima')) , '[]'::jsonb)
  from (
    select jsonb_build_object(
      'comentario_id', c.id,
      'texto', c.texto,
      'criado_em', c.criado_em,
      'aviso_id', c.aviso_id,
      'autor', (select jsonb_build_object('nome', pr.nome, 'foto_url', pr.foto_url)
                from profiles pr where pr.id = c.autor_id),
      'total_denuncias', count(d.id),
      'motivos', coalesce(jsonb_agg(d.motivo) filter (where d.motivo is not null), '[]'::jsonb),
      'ultima', max(d.criado_em)
    ) as x
    from comentario_denuncias d
    join aviso_comentarios c on c.id = d.comentario_id
    where not d.resolvida and eh_admin_uid(auth.uid())
    group by c.id
  ) s;
$$;

-- Descartar as denuncias de um comentario (manter o comentario).
create or replace function public.descartar_denuncias(p_comentario uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not eh_admin_uid(auth.uid()) then raise exception 'Sem permissão.'; end if;
  update comentario_denuncias set resolvida = true where comentario_id = p_comentario;
end;
$$;

-- =====================================================================
-- 5) Admin: lideres de ministerio
-- =====================================================================
-- Busca pessoas pelo nome (pra escolher lider).
create or replace function public.admin_buscar_pessoas(p_termo text)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'foto_url', p.foto_url) order by p.nome), '[]'::jsonb)
  from (
    select id, nome, foto_url from profiles
    where eh_admin_uid(auth.uid())
      and coalesce(ativo, true)
      and _visivel_teste(id)
      and length(trim(coalesce(p_termo, ''))) >= 2
      and unaccent_simples(nome) ilike '%' || unaccent_simples(trim(p_termo)) || '%'
    order by nome
    limit 30
  ) p;
$$;

-- Lideres e total de membros de cada ministerio.
create or replace function public.admin_ministerios()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'slug', m.slug,
      'nome_casais', gc.nome,
      'total_membros', (select count(*) from profile_ministerios pm where pm.ministerio = m.slug),
      'lideres', coalesce((
        select jsonb_agg(jsonb_build_object('id', pr.id, 'nome', pr.nome, 'foto_url', pr.foto_url) order by pr.nome)
        from profile_ministerios pm join profiles pr on pr.id = pm.profile_id
        where pm.ministerio = m.slug and pm.papel::text = 'lider'), '[]'::jsonb)
    ) order by m.slug), '[]'::jsonb)
  from (
    select unnest(array['awake','homens','mulheres','criancas','danca','diaconos','louvor',
                        'midia','multimidia','teatro','coral','intercessao']) as slug
    union
    select 'casais_' || slug from grupos_casais_catalogo where ativo
  ) m
  left join grupos_casais_catalogo gc on m.slug = 'casais_' || gc.slug
  where eh_admin_uid(auth.uid());
$$;

-- Define (ou tira) uma pessoa como lider de um ministerio. Se ela ainda
-- nao participa do ministerio, passa a participar.
create or replace function public.admin_definir_lider_ministerio(p_profile uuid, p_ministerio text, p_lider boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not eh_admin_uid(auth.uid()) then raise exception 'Sem permissão.'; end if;
  if p_lider then
    if exists (select 1 from profile_ministerios where profile_id = p_profile and ministerio = p_ministerio) then
      update profile_ministerios set papel = 'lider' where profile_id = p_profile and ministerio = p_ministerio;
    else
      insert into profile_ministerios (profile_id, ministerio, papel) values (p_profile, p_ministerio, 'lider');
    end if;
  else
    update profile_ministerios set papel = 'membro' where profile_id = p_profile and ministerio = p_ministerio;
  end if;
end;
$$;

-- =====================================================================
-- 6) Admin: grupos pequenos e lideres
-- =====================================================================
create or replace function public.admin_grupos_pequenos()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', g.id,
      'nome', g.nome,
      'ativo', g.ativo,
      'categoria_vinculada', g.categoria_vinculada,
      'total_membros', (
        select count(*) from profiles p
        where coalesce(p.ativo, true) and g.id in (select grupos_da_pessoa(p.id))),
      'lideres', coalesce((
        select jsonb_agg(jsonb_build_object('id', pr.id, 'nome', pr.nome, 'foto_url', pr.foto_url) order by pr.nome)
        from grupo_pequeno_membros gm join profiles pr on pr.id = gm.profile_id
        where gm.grupo_id = g.id and gm.eh_lider), '[]'::jsonb)
    ) order by g.ordem, g.nome), '[]'::jsonb)
  from grupos_pequenos g
  where eh_admin_uid(auth.uid());
$$;

create or replace function public.admin_definir_lider_grupo(p_profile uuid, p_grupo uuid, p_lider boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not eh_admin_uid(auth.uid()) then raise exception 'Sem permissão.'; end if;
  if p_lider then
    insert into grupo_pequeno_membros (grupo_id, profile_id, eh_lider) values (p_grupo, p_profile, true)
    on conflict (grupo_id, profile_id) do update set eh_lider = true;
  else
    update grupo_pequeno_membros set eh_lider = false where grupo_id = p_grupo and profile_id = p_profile;
  end if;
end;
$$;

-- Criar grupo novo (sem categoria vinculada: os membros entram pelos
-- lideres/admin). Slug gerado a partir do nome.
create or replace function public.admin_criar_grupo(p_nome text)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_id uuid;
begin
  if not eh_admin_uid(auth.uid()) then raise exception 'Sem permissão.'; end if;
  if coalesce(trim(p_nome), '') = '' then raise exception 'Informe o nome do grupo.'; end if;
  insert into grupos_pequenos (slug, nome, ordem)
  values (lower(regexp_replace(unaccent_simples(trim(p_nome)), '[^a-zA-Z0-9]+', '_', 'g'))
          || '_' || substr(md5(random()::text), 1, 4),
          trim(p_nome), 100)
  returning id into v_id;
  return v_id;
end;
$$;

grant execute on function public.mural_pedidos(int) to authenticated;
grant execute on function public.meus_pedidos() to authenticated;
grant execute on function public.alternar_orei(uuid) to authenticated;
grant execute on function public.mural_testemunhos(int) to authenticated;
grant execute on function public.aprovar_testemunho(uuid, boolean) to authenticated;
grant execute on function public.testemunhos_pendentes() to authenticated;
grant execute on function public.denuncias_pendentes() to authenticated;
grant execute on function public.descartar_denuncias(uuid) to authenticated;
grant execute on function public.admin_buscar_pessoas(text) to authenticated;
grant execute on function public.admin_ministerios() to authenticated;
grant execute on function public.admin_definir_lider_ministerio(uuid, text, boolean) to authenticated;
grant execute on function public.admin_grupos_pequenos() to authenticated;
grant execute on function public.admin_definir_lider_grupo(uuid, uuid, boolean) to authenticated;
grant execute on function public.admin_criar_grupo(text) to authenticated;

select 'Fase 4: oração (mural, orei, testemunhos aprovados) e funções de administração criadas.' as status;
