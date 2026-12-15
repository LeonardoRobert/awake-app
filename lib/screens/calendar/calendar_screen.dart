import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/agenda_util.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/event_model.dart';
import '../../models/profile_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/event_provider.dart';
import '../../services/escala_servico_service.dart';
import '../../widgets/escala_fluxo.dart';
import '../home/inicio_screen.dart' show LinhaEvento;
import 'outdoor_form_screen.dart';

enum _ModoAgenda { mes, lista }

/// Agenda geral da igreja (aba central). Mes compacto com pontinho nos
/// dias com evento + lista do dia selecionado, ou lista corrida dos
/// proximos eventos. Filtro por ministerio em chips.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _ModoAgenda _modo = _ModoAgenda.mes;
  DateTime _mesFocado = DateTime.now();
  DateTime _diaSelecionado = soData(DateTime.now());
  EventoEscopo? _filtro; // null = Todos

  List<EventModel> _filtrar(List<EventModel> eventos) =>
      _filtro == null ? eventos : eventos.where((e) => e.escopo == _filtro).toList();

  // -------------------------------------------------------------------
  // Acoes de lideranca (mesmas regras de antes, reunidas num so botao)
  // -------------------------------------------------------------------
  Future<void> _abrirCriar(ProfileModel perfil, List<EventModel> eventos) async {
    final ministeriosServico =
        perfil.ministerios.where((m) => m.ehLider && ministeriosComEscalaServico.contains(m.ministerio)).toList();
    final eventosIgreja = eventos.where((e) => e.escopo == EventoEscopo.igreja).toList();

    final agora = DateTime.now();
    final dataComHora =
        DateTime(_diaSelecionado.year, _diaSelecionado.month, _diaSelecionado.day, agora.hour, agora.minute);
    final rotaEvento = '/eventos/novo?data=${Uri.encodeComponent(dataComHora.toIso8601String())}';

    final escolha = await mostrarFolha<String>(
      context,
      builder: (ctx) => ConteudoFolha(
        titulo: 'Criar',
        padding: const EdgeInsets.fromLTRB(Espaco.xs, 0, Espaco.xs, Espaco.lg),
        children: [
          ItemLista(
            icone: Icones.agenda,
            titulo: 'Novo evento',
            subtitulo: 'Em ${DateFormat("d 'de' MMMM", 'pt_BR').format(_diaSelecionado)}',
            onTap: () => Navigator.of(ctx).pop('evento'),
          ),
          if (ministeriosServico.isNotEmpty)
            ItemLista(
              icone: Icones.escala,
              titulo: 'Escala de serviço',
              subtitulo: ministeriosServico.map((m) => m.ministerio.labelMinisterio).join(', '),
              onTap: () => Navigator.of(ctx).pop('escala'),
            ),
          if (perfil.isAdmin)
            ItemLista(
              icone: Icones.banner,
              titulo: 'Outdoor',
              subtitulo: 'Banner de divulgação',
              onTap: () => Navigator.of(ctx).pop('outdoor'),
            ),
        ],
      ),
    );

    if (!mounted) return;
    switch (escolha) {
      case 'evento':
        context.push(rotaEvento);
      case 'escala':
        abrirFluxoEscala(context, ministeriosLiderados: ministeriosServico, eventosIgreja: eventosIgreja);
      case 'outdoor':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OutdoorFormScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventosAsync = ref.watch(upcomingEventsProvider);
    final perfil = ref.watch(currentProfileProvider).valueOrNull;
    final eventos = eventosAsync.valueOrNull ?? const <EventModel>[];

    // Chips: so os ministerios que tem evento visivel pra pessoa.
    final escoposPresentes = ordemEscopos.where((s) => eventos.any((e) => e.escopo == s)).toList();
    final opcoesFiltro = <(EventoEscopo?, String)>[
      (null, 'Todos'),
      for (final s in escoposPresentes) (s, nomeMinisterioDoEscopo(s)),
    ];

    return TelaTituloGrande(
      titulo: 'Agenda',
      onRefresh: () => ref.refresh(upcomingEventsProvider.future),
      botaoFlutuante: (perfil?.ehLiderDeAlgumMinisterio ?? false)
          ? FloatingActionButton(
              tooltip: 'Criar',
              onPressed: () => _abrirCriar(perfil!, eventos),
              child: const Icon(Icones.mais),
            )
          : null,
      slivers: [
        SliverTela.box(
          SegmentedButton<_ModoAgenda>(
            segments: const [
              ButtonSegment(value: _ModoAgenda.mes, label: Text('Mês'), icon: Icon(Icones.mes, size: 18)),
              ButtonSegment(value: _ModoAgenda.lista, label: Text('Lista'), icon: Icon(Icones.lista, size: 18)),
            ],
            selected: {_modo},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _modo = s.first),
            style: const ButtonStyle(visualDensity: VisualDensity.standard),
          ),
        ),
        if (opcoesFiltro.length > 2)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: Espaco.sm),
              child: BarraChips<EventoEscopo?>(
                opcoes: opcoesFiltro,
                selecionado: _filtro,
                onSelecionar: (v) => setState(() => _filtro = v),
              ),
            ),
          ),
        ...eventosAsync.when(
          loading: () => [SliverTela.box(const EsqueletoLista(itens: 5), topo: Espaco.md)],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(upcomingEventsProvider),
            )),
          ],
          data: (todos) {
            final filtrados = _filtrar(todos);
            return _modo == _ModoAgenda.mes ? _slivMes(filtrados) : _slivLista(filtrados);
          },
        ),
      ],
    );
  }

  // -------------------------------------------------------------------
  // Modo Mes
  // -------------------------------------------------------------------
  List<Widget> _slivMes(List<EventModel> eventos) {
    final c = context.cores;
    final inicio = DateTime(_mesFocado.year, _mesFocado.month - 1, 20);
    final fim = DateTime(_mesFocado.year, _mesFocado.month + 1, 12, 23, 59);
    final porDia = <DateTime, List<Ocorrencia>>{};
    for (final oc in ocorrenciasEntre(eventos, inicio, fim)) {
      porDia.putIfAbsent(soData(oc.data), () => []).add(oc);
    }
    final doDia = porDia[_diaSelecionado] ?? const <Ocorrencia>[];
    final ehHoje = mesmoDia(_diaSelecionado, DateTime.now());

    final estiloDia = context.textos.bodyMedium!;
    return [
      SliverTela.box(
        Container(
          padding: const EdgeInsets.fromLTRB(Espaco.xs, Espaco.xxs, Espaco.xs, Espaco.xs),
          decoration: BoxDecoration(color: c.superficie, borderRadius: Raio.cardBr),
          child: Column(
            children: [
              _CabecalhoMes(
                mes: _mesFocado,
                onAnterior: () => setState(() => _mesFocado = DateTime(_mesFocado.year, _mesFocado.month - 1, 1)),
                onProximo: () => setState(() => _mesFocado = DateTime(_mesFocado.year, _mesFocado.month + 1, 1)),
              ),
              TableCalendar<Ocorrencia>(
                headerVisible: false,
                locale: 'pt_BR',
                firstDay: DateTime(2020, 1, 1),
                lastDay: DateTime(2035, 12, 31),
                focusedDay: _mesFocado,
                startingDayOfWeek: StartingDayOfWeek.sunday,
                availableGestures: AvailableGestures.horizontalSwipe,
                rowHeight: 46,
                daysOfWeekHeight: 28,
                selectedDayPredicate: (d) => isSameDay(d, _diaSelecionado),
                eventLoader: (d) => porDia[soData(d)] ?? const [],
                onDaySelected: (sel, foco) => setState(() {
                  _diaSelecionado = soData(sel);
                  _mesFocado = foco;
                }),
                onPageChanged: (foco) => setState(() => _mesFocado = foco),
                daysOfWeekStyle: DaysOfWeekStyle(
                  dowTextFormatter: (d, _) => DateFormat('EEEEE', 'pt_BR').format(d).toUpperCase(),
                  weekdayStyle: context.textos.labelSmall!.copyWith(color: c.textoSecundario),
                  weekendStyle: context.textos.labelSmall!.copyWith(color: c.textoSecundario),
                ),
                calendarStyle: CalendarStyle(
                  outsideDaysVisible: false,
                  cellMargin: const EdgeInsets.all(6),
                  defaultTextStyle: estiloDia,
                  weekendTextStyle: estiloDia,
                  todayTextStyle: estiloDia.copyWith(fontWeight: FontWeight.w700),
                  todayDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: c.textoPrimario, width: 1.2),
                  ),
                  selectedTextStyle: estiloDia.copyWith(color: c.sobreDestaque, fontWeight: FontWeight.w700),
                  selectedDecoration: BoxDecoration(color: c.destaque, shape: BoxShape.circle),
                ),
                calendarBuilders: CalendarBuilders<Ocorrencia>(
                  markerBuilder: (context, dia, ocs) {
                    if (ocs.isEmpty) return null;
                    final selecionado = isSameDay(dia, _diaSelecionado);
                    return Positioned(
                      bottom: 0,
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: selecionado ? c.textoPrimario : c.textoSecundario,
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        topo: Espaco.md,
      ),
      SliverTela.box(
        TituloSecao(
          ehHoje
              ? 'Hoje'
              : dataPorExtenso(_diaSelecionado).replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()),
          acao: ehHoje ? null : 'Ir para hoje',
          onAcao: () => setState(() {
            _diaSelecionado = soData(DateTime.now());
            _mesFocado = DateTime.now();
          }),
        ),
        topo: Espaco.lg,
      ),
      SliverTela.box(
        doDia.isEmpty
            ? Cartao(
                child: Text('Nenhum evento neste dia.',
                    style: context.textos.bodyMedium?.copyWith(color: c.textoSecundario)))
            : _GrupoEventos(ocorrencias: doDia),
      ),
    ];
  }

  // -------------------------------------------------------------------
  // Modo Lista (proximos 60 dias, agrupados por dia)
  // -------------------------------------------------------------------
  List<Widget> _slivLista(List<EventModel> eventos) {
    final agora = DateTime.now();
    final ocs = ocorrenciasEntre(eventos, soData(agora), soData(agora).add(const Duration(days: 60)))
        .where((o) => o.data.isAfter(agora.subtract(const Duration(hours: 2))))
        .toList();

    if (ocs.isEmpty) {
      return [
        SliverTela.box(
          const EstadoVazio(titulo: 'Nenhum evento por aqui', mensagem: 'Não há eventos nos próximos 60 dias.'),
          topo: Espaco.lg,
        ),
      ];
    }

    final grupos = <DateTime, List<Ocorrencia>>{};
    for (final o in ocs) {
      grupos.putIfAbsent(soData(o.data), () => []).add(o);
    }
    final dias = grupos.keys.toList()..sort();

    return [
      SliverTela(
        topo: Espaco.md,
        sliver: SliverList.builder(
          itemCount: dias.length,
          itemBuilder: (context, i) {
            final dia = dias[i];
            final rel = quandoRelativo(dia);
            final titulo = (rel == 'hoje' || rel == 'amanhã')
                ? '${rel[0].toUpperCase()}${rel.substring(1)} · ${DateFormat("d 'de' MMMM", 'pt_BR').format(dia)}'
                : dataPorExtenso(dia).replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());
            return Padding(
              padding: EdgeInsets.only(top: i == 0 ? Espaco.xs : Espaco.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TituloSecao(titulo),
                  _GrupoEventos(ocorrencias: grupos[dia]!),
                ],
              ),
            );
          },
        ),
      ),
    ];
  }
}

class _CabecalhoMes extends StatelessWidget {
  final DateTime mes;
  final VoidCallback onAnterior;
  final VoidCallback onProximo;
  const _CabecalhoMes({required this.mes, required this.onAnterior, required this.onProximo});

  @override
  Widget build(BuildContext context) {
    final t = DateFormat("MMMM 'de' y", 'pt_BR').format(mes);
    return Padding(
      padding: const EdgeInsets.only(left: Espaco.sm, bottom: Espaco.xxs),
      child: Row(
        children: [
          Expanded(child: Text(t[0].toUpperCase() + t.substring(1), style: context.textos.titleMedium)),
          IconButton(tooltip: 'Mês anterior', onPressed: onAnterior, icon: const Icon(Icones.voltar, size: 20)),
          IconButton(tooltip: 'Próximo mês', onPressed: onProximo, icon: const Icon(Icones.avancar, size: 20)),
        ],
      ),
    );
  }
}

class _GrupoEventos extends StatelessWidget {
  final List<Ocorrencia> ocorrencias;
  const _GrupoEventos({required this.ocorrencias});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cores.superficie,
      borderRadius: Raio.cardCompactoBr,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < ocorrencias.length; i++) ...[
            LinhaEvento(ocorrencia: ocorrencias[i]),
            if (i < ocorrencias.length - 1) Divider(height: 1, indent: 88, color: context.cores.borda),
          ],
        ],
      ),
    );
  }
}
