-- Disponibilidade para a Escala de Servico (dez/2026)
--
-- Substitui a ideia do "robo de enquete no WhatsApp" por algo sem risco
-- de banimento: o lider compartilha no grupo um link da escala do mes,
-- e cada membro marca "Posso / Nao posso" em cada culto, no app. O
-- lider ve as respostas na grade mensal e monta a escala ali.
--
-- 100% aditivo: tabela nova + funcoes. Pode rodar de novo sem problema.

create table if not exists public.disponibilidade_escala (
  profile_id uuid not null references public.profiles(id) on delete cascade,
  ministerio text not null,
  evento_id uuid not null references public.eventos(id) on delete cascade,
  data_ocorrencia date not null,
  disponivel boolean not null,
  atualizado_em timestamptz not null default now(),
  primary key (profile_id, ministerio, evento_id, data_ocorrencia)
);

create index if not exists disponibilidade_escala_mes_idx
  on public.disponibilidade_escala (ministerio, data_ocorrencia);

alter table public.disponibilidade_escala enable row level security;

-- Cada pessoa ve as proprias respostas; lider do ministerio e admin
-- veem as de todo mundo daquele ministerio.
drop policy if exists "disponibilidade_select" on public.disponibilidade_escala;
create policy "disponibilidade_select" on public.disponibilidade_escala
  for select using (
    profile_id = auth.uid()
    or eh_lider_de(auth.uid(), ministerio)
    or eh_admin_uid(auth.uid())
  );

-- So responde quem participa do ministerio, e so por si mesmo.
drop policy if exists "disponibilidade_insert" on public.disponibilidade_escala;
create policy "disponibilidade_insert" on public.disponibilidade_escala
  for insert with check (
    profile_id = auth.uid()
    and exists (select 1 from profile_ministerios pm
                where pm.profile_id = auth.uid() and pm.ministerio = disponibilidade_escala.ministerio)
  );

drop policy if exists "disponibilidade_update" on public.disponibilidade_escala;
create policy "disponibilidade_update" on public.disponibilidade_escala
  for update using (profile_id = auth.uid()) with check (profile_id = auth.uid());

drop policy if exists "disponibilidade_delete" on public.disponibilidade_escala;
create policy "disponibilidade_delete" on public.disponibilidade_escala
  for delete using (profile_id = auth.uid());

-- Lider/admin: membros do ministerio + respostas do periodo.
create or replace function public.disponibilidade_ministerio(p_ministerio text, p_inicio date, p_fim date)
returns jsonb language sql stable security definer set search_path = public as $$
  select case when not (eh_lider_de(auth.uid(), p_ministerio) or eh_admin_uid(auth.uid())) then null
  else jsonb_build_object(
    'membros', coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome) order by p.nome)
      from profile_ministerios pm join profiles p on p.id = pm.profile_id
      where pm.ministerio = p_ministerio and coalesce(p.ativo, true)
        and (not eh_conta_teste(p.id) or is_conta_teste())), '[]'::jsonb),
    'respostas', coalesce((
      select jsonb_agg(jsonb_build_object(
        'profile_id', d.profile_id,
        'evento_id', d.evento_id,
        'data', d.data_ocorrencia,
        'disponivel', d.disponivel))
      from disponibilidade_escala d
      where d.ministerio = p_ministerio and d.data_ocorrencia between p_inicio and p_fim), '[]'::jsonb)
  ) end;
$$;

-- Lider/admin: manda push pra quem do ministerio ainda nao respondeu
-- nenhum culto do periodo. Devolve quantas pessoas foram lembradas.
create or replace function public.lembrar_disponibilidade(
  p_ministerio text, p_inicio date, p_fim date, p_rotulo text)
returns int language plpgsql security definer set search_path = public as $$
declare
  v_ids uuid[];
begin
  if not (eh_lider_de(auth.uid(), p_ministerio) or eh_admin_uid(auth.uid())) then
    raise exception 'Só a liderança do ministério pode enviar o lembrete.';
  end if;
  select array_agg(pm.profile_id) into v_ids
  from profile_ministerios pm
  join profiles p on p.id = pm.profile_id
  where pm.ministerio = p_ministerio
    and pm.profile_id <> auth.uid()
    and coalesce(p.ativo, true)
    and not exists (
      select 1 from disponibilidade_escala d
      where d.profile_id = pm.profile_id and d.ministerio = p_ministerio
        and d.data_ocorrencia between p_inicio and p_fim);
  perform notificar_por_preferencia(
    v_ids, 'eventos',
    'Escala de ' || p_rotulo,
    'Marque em quais cultos você pode servir. Leva menos de um minuto.',
    jsonb_build_object('tipo', 'disponibilidade', 'ministerio', p_ministerio,
                       'ano', extract(year from p_inicio)::int, 'mes', extract(month from p_inicio)::int)
  );
  return coalesce(array_length(v_ids, 1), 0);
end;
$$;

grant execute on function public.disponibilidade_ministerio(text, date, date) to authenticated;
grant execute on function public.lembrar_disponibilidade(text, date, date, text) to authenticated;

select 'Disponibilidade da escala criada.' as status;
