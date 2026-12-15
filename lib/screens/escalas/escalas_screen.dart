import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/agenda_util.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/escala_servico_model.dart';
import '../../models/event_model.dart';
import '../../models/shift_model.dart';
import '../../models/signup_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/shift_provider.dart';
import '../../services/escala_servico_service.dart';
import '../profile/servir_screen.dart';
import 'convocacao_cards.dart';

/// Escala de Servico da pessoa (Louvor, Midia, Diaconos...) nos
/// proximos 60 dias -- definida pelo lider na grade mensal.
final minhaEscalaServicoProvider = FutureProvider.autoDispose<List<MinhaEscalaResumo>>((ref) async {
  final hoje = soData(DateTime.now());
  return EscalaServicoService().buscarMinhaEscala(hoje, hoje.add(const Duration(days: 60)));
});

/// Um item de escala ja pronto pra exibir (de qualquer um dos dois
/// sistemas: Escala de Servico ou escala com vagas).
class _ItemEscala {
  final String funcao; // ministerio/area (tag)
  final String titulo; // culto/evento ou nome da escala
  final DateTime data;
  final String horario;
  final String? local;
  final SignupModel? inscricao; // escala com vagas em que a pessoa entrou
  final ShiftOccurrence? vaga; // escala com vagas aberta

  const _ItemEscala({
    required this.funcao,
    required this.titulo,
    required this.data,
    required this.horario,
    this.local,
    this.inscricao,
    this.vaga,
  });
}

DateTime _fimDaVaga(ShiftModel s, DateTime dia) {
  final p = s.horarioFim.split(':');
  return DateTime(dia.year, dia.month, dia.day, int.parse(p[0]), p.length > 1 ? int.parse(p[1]) : 0);
}

String _horarioVaga(ShiftModel s) {
  String h(String hhmm) {
    final p = hhmm.split(':');
    final m = int.parse(p[1]);
    return m == 0 ? '${int.parse(p[0])}h' : '${int.parse(p[0])}h${p[1]}';
  }

  return '${h(s.horarioInicio)} às ${h(s.horarioFim)}';
}

/// Escalas: "Minhas escalas" (onde a pessoa ja esta) e "Escalas
/// disponiveis" (abertas pra se inscrever).
class EscalasScreen extends ConsumerStatefulWidget {
  const EscalasScreen({super.key});

  @override
  ConsumerState<EscalasScreen> createState() => _EscalasScreenState();
}

class _EscalasScreenState extends ConsumerState<EscalasScreen> {
  final _processando = <String>{};

  Future<void> _atualizar() async {
    ref.invalidate(minhaEscalaServicoProvider);
    ref.invalidate(mySignupsProvider);
    ref.invalidate(upcomingShiftOccurrencesProvider);
    await ref.read(mySignupsProvider.future).catchError((_) => <SignupModel>[]);
  }

  Future<void> _entrar(ShiftOccurrence occ) async {
    final chave = '${occ.shift.id}_${occ.data}';
    if (_processando.contains(chave)) return;
    setState(() => _processando.add(chave));
    try {
      await ref.read(shiftServiceProvider).signUp(occ.shift.id, occ.data);
      ref.invalidate(mySignupsProvider);
      ref.invalidate(upcomingShiftOccurrencesProvider);
      if (mounted) avisar(context, 'Pronto! Você está na escala de ${DateFormat("d/MM").format(occ.data)}.');
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErroAmigavel(e));
    } finally {
      if (mounted) setState(() => _processando.remove(chave));
    }
  }

  Future<void> _sair(SignupModel s, String titulo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da escala?'),
        content: Text('Você vai deixar a escala "$titulo". A vaga fica aberta para outra pessoa.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Ficar')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.cores.aoVivo),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sair da escala'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(shiftServiceProvider).cancelSignup(s.id);
      ref.invalidate(mySignupsProvider);
      ref.invalidate(upcomingShiftOccurrencesProvider);
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErroAmigavel(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(currentProfileProvider).valueOrNull;
    final agora = DateTime.now();
    final servicoAsync = ref.watch(minhaEscalaServicoProvider);
    final inscricoesAsync = ref.watch(mySignupsProvider);
    final vagasAsync = ref.watch(upcomingShiftOccurrencesProvider);
    final eventos = ref.watch(upcomingEventsProvider).valueOrNull ?? const <EventModel>[];

    // ---- Minhas escalas ---------------------------------------------
    final minhas = <_ItemEscala>[];
    for (final e in servicoAsync.valueOrNull ?? const <MinhaEscalaResumo>[]) {
      final evento = eventos.where((ev) => ev.id == e.eventoId).firstOrNull;
      final quando = DateTime(e.dataOcorrencia.year, e.dataOcorrencia.month, e.dataOcorrencia.day,
          evento?.dataInicio.hour ?? 0, evento?.dataInicio.minute ?? 0);
      if (soData(quando).isBefore(soData(agora))) continue;
      minhas.add(_ItemEscala(
        funcao: '${nomeMinisterio(e.ministerio)} · ${e.funcao}',
        titulo: evento?.titulo ?? 'Culto',
        data: quando,
        horario: evento == null ? '' : horaCurta(quando),
        local: evento?.local,
      ));
    }
    final ativas = (inscricoesAsync.valueOrNull ?? const <SignupModel>[])
        .where((s) => s.status == SignupStatus.inscrito || s.status == SignupStatus.checkInFeito);
    final chavesInscritas = <String>{};
    for (final s in ativas) {
      if (s.escala == null) continue;
      final shift = ShiftModel.fromMap(s.escala!);
      if (_fimDaVaga(shift, s.dataOcorrencia).isBefore(agora)) continue;
      chavesInscritas.add('${shift.id}_${soData(s.dataOcorrencia)}');
      minhas.add(_ItemEscala(
        funcao: shift.area?.nome ?? 'Escala',
        titulo: shift.nome,
        data: s.dataOcorrencia,
        horario: _horarioVaga(shift),
        inscricao: s,
      ));
    }
    minhas.sort((a, b) => a.data.compareTo(b.data));

    // ---- Escalas disponiveis (com vaga, ainda nao inscrito) ---------
    // As escalas com vagas sao as do Awake (mesma regra da antiga aba
    // Escala, que so aparecia pra quem e' do Awake).
    final podeSeInscrever = perfil?.pertenceAwake ?? false;
    final disponiveis = <_ItemEscala>[
      if (podeSeInscrever)
        for (final occ in vagasAsync.valueOrNull ?? const <ShiftOccurrence>[])
          if (occ.temVaga &&
              _fimDaVaga(occ.shift, occ.data).isAfter(agora) &&
              !chavesInscritas.contains('${occ.shift.id}_${soData(occ.data)}'))
            _ItemEscala(
              funcao: occ.shift.area?.nome ?? 'Escala',
              titulo: occ.shift.nome,
              data: occ.data,
              horario: _horarioVaga(occ.shift),
              vaga: occ,
            ),
    ];

    final carregando = servicoAsync.isLoading || inscricoesAsync.isLoading;
    final erro = servicoAsync.error ?? inscricoesAsync.error;

    // ---- Escala de Servico: responder disponibilidade / convocar -------
    // Mes atual sempre; a partir do dia 15 tambem o proximo.
    final hojeD = DateTime.now();
    final meses = <(int, int)>[
      (hojeD.year, hojeD.month),
      if (hojeD.day >= 15) (DateTime(hojeD.year, hojeD.month + 1).year, DateTime(hojeD.year, hojeD.month + 1).month),
    ];
    final meusServico =
        (perfil?.ministerios ?? const []).where((m) => ministeriosComEscalaServico.contains(m.ministerio)).toList();
    final cartoesResponder = [
      for (final m in meusServico)
        for (final (ano, mes) in meses) CartaoResponderEscala(ministerio: m.ministerio, ano: ano, mes: mes),
    ];
    final liderados = meusServico.where((m) => m.ehLider).map((m) => m.ministerio).toList();

    return TelaTituloGrande(
      titulo: 'Escalas',
      onRefresh: _atualizar,
      acoes: [
        if (perfil?.ehLiderDeAlgumMinisterio ?? false)
          IconButton(
            tooltip: 'Ferramentas de escala e liderança',
            icon: const Icon(Icones.ferramentas),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ServirScreen())),
          ),
      ],
      slivers: [
        SliverTela.box(const TituloSecao('Minhas escalas')),
        if (carregando && minhas.isEmpty)
          SliverTela.box(const EsqueletoLista(itens: 2))
        else if (erro != null && minhas.isEmpty)
          SliverTela.box(EstadoErro(mensagem: mensagemDeErroAmigavel(erro), onTentarDeNovo: _atualizar))
        else if (minhas.isEmpty)
          SliverTela.box(
            Cartao(
              child: Text(
                'Você não está em nenhuma escala nos próximos dias.',
                style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
              ),
            ),
          )
        else
          SliverTela(
            sliver: SliverList.separated(
              itemCount: minhas.length,
              separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
              itemBuilder: (_, i) {
                final it = minhas[i];
                return _CartaoEscala(
                  item: it,
                  acao: it.inscricao == null
                      ? null
                      : IconButton(
                          tooltip: 'Opções',
                          icon: Icon(Icones.maisOpcoes, size: 20, color: context.cores.textoSecundario),
                          onPressed: () => _sair(it.inscricao!, it.titulo),
                        ),
                );
              },
            ),
          ),
        SliverTela.box(const TituloSecao('Escalas disponíveis'), topo: Espaco.xl),
        // Escala de Servico: marcar em quais cultos pode servir.
        if (cartoesResponder.isNotEmpty) SliverTela.box(Column(children: cartoesResponder)),
        if (podeSeInscrever && vagasAsync.isLoading)
          SliverTela.box(const EsqueletoLista(itens: 2))
        else if (disponiveis.isEmpty && cartoesResponder.isNotEmpty)
          const SliverToBoxAdapter(child: SizedBox.shrink())
        else if (disponiveis.isEmpty)
          SliverTela.box(
            Cartao(
              child: Text(
                podeSeInscrever
                    ? 'Nenhuma escala com vaga aberta agora.'
                    : 'Quando houver escalas abertas para os seus ministérios, elas aparecem aqui.',
                style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
              ),
            ),
          )
        else
          SliverTela(
            sliver: SliverList.separated(
              itemCount: disponiveis.length,
              separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
              itemBuilder: (_, i) {
                final it = disponiveis[i];
                final occ = it.vaga!;
                final processando = _processando.contains('${occ.shift.id}_${occ.data}');
                final restantes = occ.shift.vagas - occ.inscritosCount;
                return _CartaoEscala(
                  item: it,
                  rodape: Row(
                    children: [
                      Expanded(
                        child: Text(
                          restantes == 1 ? '1 vaga' : '$restantes vagas',
                          style: context.textos.bodySmall,
                        ),
                      ),
                      FilledButton(
                        onPressed: processando ? null : () => _entrar(occ),
                        child: Text(processando ? 'Entrando…' : 'Entrar na escala'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        // Lider: convocar o ministerio (compartilhar no grupo do WhatsApp).
        if (liderados.isNotEmpty) ...[
          SliverTela.box(const TituloSecao('Convocar'), topo: Espaco.xl),
          SliverTela.box(
            Column(children: [for (final m in liderados) CartaoConvocacao(ministerio: m)]),
          ),
        ],
      ],
    );
  }
}

class _CartaoEscala extends StatelessWidget {
  final _ItemEscala item;
  final Widget? acao;
  final Widget? rodape;
  const _CartaoEscala({required this.item, this.acao, this.rodape});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final detalhe = [
      quandoRelativo(item.data),
      if (item.horario.isNotEmpty) item.horario,
      if (item.local != null && item.local!.trim().isNotEmpty) item.local!.trim(),
    ].join(' · ');

    return Cartao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bloco da data (dia + dia da semana).
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
                decoration: BoxDecoration(color: c.chipNeutro, borderRadius: Raio.botaoBr),
                child: Column(
                  children: [
                    Text(
                      '${item.data.day}',
                      style: context.textos.titleLarge?.copyWith(height: 1.1),
                    ),
                    Text(
                      DateFormat('EEE', 'pt_BR').format(item.data).replaceAll('.', '').toUpperCase(),
                      style: context.textos.labelSmall?.copyWith(color: c.textoSecundario),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Espaco.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tag(item.funcao),
                    const SizedBox(height: Espaco.xs),
                    Text(item.titulo, style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(detalhe, style: context.textos.bodySmall),
                  ],
                ),
              ),
              if (acao != null) acao!,
            ],
          ),
          if (rodape != null) ...[
            const SizedBox(height: Espaco.sm),
            rodape!,
          ],
        ],
      ),
    );
  }
}
