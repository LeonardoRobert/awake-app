import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/agenda_util.dart';
import '../../core/calendario_externo.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/contribuicao_model.dart';
import '../../models/event_model.dart';
import '../../models/profile_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/event_provider.dart';
import '../../services/contribuicao_service.dart';
import '../../services/escala_servico_service.dart';
import '../../widgets/evento_semana_card.dart' show montarTextoCompartilharEvento;
import '../../widgets/quem_esta_escalado.dart';
import 'escala_servico_screen.dart';

/// Acha a proxima ocorrencia de um evento a partir de hoje (ou a data
/// de criacao dele, se nao houver nenhuma futura) -- usado so como
/// ultimo recurso, quando a data exata clicada nao foi informada.
DateTime _proximaOcorrencia(EventModel event) {
  final hoje = DateTime.now();
  final futuras = event.occurrencesBetween(
    DateTime(hoje.year, hoje.month, hoje.day),
    hoje.add(const Duration(days: 60)),
  );
  return futuras.isNotEmpty ? futuras.first : event.dataInicio;
}

class EventDetailScreen extends ConsumerWidget {
  final String eventId;
  final DateTime? occurrenceDate;

  const EventDetailScreen({
    super.key,
    required this.eventId,
    this.occurrenceDate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(upcomingEventsProvider);
    final profile = ref.watch(currentProfileProvider).valueOrNull;

    // Editar/excluir: admin, ou lider do MINISTERIO DAQUELE EVENTO
    // (mesma regra do banco: pode_gerenciar_evento).
    bool podeEditarEsteEvento(EventModel evento) {
      if (profile == null) return false;
      if (profile.isAdmin) return true;
      final ministerio = evento.escopo.ministerioCorrespondente;
      if (ministerio == null) return false;
      return profile.ministerios.any((m) => m.ehLider && m.ministerio == ministerio);
    }

    // Admin pode criar escala de QUALQUER ministerio de servico (igual
    // no banco) -- os demais so veem os que realmente lideram.
    final ministeriosServicoLiderados = profile == null
        ? <String>[]
        : profile.isAdmin
            ? ministeriosComEscalaServico
            : profile.ministerios
                .where((m) => m.ehLider && ministeriosComEscalaServico.contains(m.ministerio))
                .map((m) => m.ministerio)
                .toList();

    final event = eventsAsync.valueOrNull?.where((e) => e.id == eventId).firstOrNull;
    final dataExibida = event == null ? null : (occurrenceDate ?? _proximaOcorrencia(event));

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (event != null && dataExibida != null)
            _BotaoCompartilharEvento(evento: event, data: dataExibida),
          if (event != null && podeEditarEsteEvento(event))
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              icon: const Icon(Icones.maisOpcoes),
              onSelected: (v) {
                if (v == 'editar') _editarEvento(context, event, dataExibida!);
                if (v == 'excluir') {
                  _confirmarExclusao(context, ref, eventId, event.titulo, event.recorrente, dataExibida!);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'editar', child: Text('Editar')),
                PopupMenuItem(value: 'excluir', child: Text('Excluir')),
              ],
            ),
          const SizedBox(width: Espaco.xxs),
        ],
      ),
      body: eventsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(Espaco.tela),
          child: EsqueletoLista(itens: 3),
        ),
        error: (err, _) => EstadoErro(
          mensagem: mensagemDeErroAmigavel(err),
          onTentarDeNovo: () => ref.invalidate(upcomingEventsProvider),
        ),
        data: (_) {
          if (event == null || dataExibida == null) {
            return const EstadoVazio(
              titulo: 'Evento não encontrado',
              mensagem: 'Ele pode ter sido removido da agenda.',
            );
          }
          final c = context.cores;
          final recorrencia = event.recorrente
              ? 'Toda ${diaSemana(event.dataInicio)}'
                  '${event.recorrenciaFim != null ? ' até ${DateFormat('dd/MM/yyyy').format(event.recorrenciaFim!)}' : ''}'
              : null;

          return ListView(
            padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.xs, Espaco.tela, Espaco.xxl),
            children: [
              if (rotuloEvento(event).toLowerCase() != event.titulo.trim().toLowerCase()) ...[
                Align(alignment: Alignment.centerLeft, child: Tag(rotuloEvento(event))),
                const SizedBox(height: Espaco.sm),
              ],
              Text(event.titulo, style: context.textos.headlineMedium),
              const SizedBox(height: Espaco.lg),
              GrupoLista(itens: [
                ItemLista(
                  icone: Icones.horario,
                  titulo: '${dataPorExtenso(dataExibida).replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase())} · ${horaCurta(dataExibida)}',
                  subtitulo: recorrencia,
                ),
                if (event.local != null && event.local!.trim().isNotEmpty)
                  ItemLista(
                    icone: Icones.local,
                    titulo: event.local!.trim(),
                    onTap: () => launchUrl(
                      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': event.local!.trim()}),
                      mode: LaunchMode.externalApplication,
                    ),
                    trailing: Icon(Icones.linkExterno, size: 18, color: c.textoSecundario),
                  ),
                ItemLista(
                  icone: Icones.grupo,
                  titulo: nomeMinisterioDoEscopo(event.escopo),
                  subtitulo: 'Ministério responsável',
                ),
              ]),
              if (event.descricao != null && event.descricao!.trim().isNotEmpty) ...[
                const SizedBox(height: Espaco.lg),
                Text(event.descricao!.trim(), style: context.textos.bodyLarge),
              ],
              const SizedBox(height: Espaco.lg),
              FilledButton.icon(
                onPressed: () async {
                  try {
                    await adicionarAoCalendario(event, dataExibida);
                  } catch (_) {
                    if (context.mounted) avisar(context, 'Não foi possível abrir o calendário.');
                  }
                },
                icon: const Icon(Icones.adicionarCalendario, size: 20),
                label: const Text('Adicionar ao meu calendário'),
              ),
              if (event.fotoUrl != null) ...[
                const SizedBox(height: Espaco.lg),
                ClipRRect(
                  borderRadius: Raio.cardCompactoBr,
                  child: Image.network(
                    event.fotoUrl!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const AspectRatio(aspectRatio: 16 / 9, child: Esqueleto(raio: 0)),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(Uri.parse(event.fotoUrl!), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icones.baixar, size: 18),
                    label: const Text('Baixar imagem'),
                  ),
                ),
              ],
              if (event.ingressado) ...[
                const SizedBox(height: Espaco.lg),
                _SecaoPagamentosEvento(evento: event),
              ],
              if (event.escopo == EventoEscopo.igreja)
                QuemEstaEscalado(eventoId: event.id, dataOcorrencia: dataExibida),
              if (event.escopo == EventoEscopo.igreja && ministeriosServicoLiderados.isNotEmpty) ...[
                const SizedBox(height: Espaco.lg),
                GrupoLista(
                  titulo: 'Liderança',
                  itens: [
                    for (final ministerio in ministeriosServicoLiderados)
                      ItemLista(
                        icone: Icones.escala,
                        titulo: 'Escala de ${ministerio.labelMinisterio}',
                        subtitulo: 'Criar ou editar para esta data',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => EscalaServicoScreen(
                            ministerio: ministerio,
                            ocorrencias: [(dataExibida, event)],
                          ),
                        )),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Se o evento nao for recorrente, edita normal. Se for, pergunta se
  /// e pra editar so essa data (vira um evento avulso novo, e a serie
  /// original ganha uma excecao nessa data) ou a serie inteira.
  Future<void> _editarEvento(BuildContext context, EventModel event, DateTime dataOcorrencia) async {
    if (!event.recorrente) {
      context.push('/eventos/novo', extra: event);
      return;
    }

    final escopo = await _perguntarEscopo(context, 'evento', acao: 'editar', destrutivo: false);
    if (escopo == null || !context.mounted) return;

    if (escopo == 'uma') {
      context.push(
        '/eventos/novo',
        extra: EdicaoOcorrenciaUnica(evento: event, dataOcorrencia: dataOcorrencia),
      );
    } else {
      context.push('/eventos/novo', extra: event);
    }
  }

  Future<void> _confirmarExclusao(
    BuildContext context,
    WidgetRef ref,
    String eventId,
    String titulo,
    bool recorrente,
    DateTime dataOcorrencia,
  ) async {
    if (recorrente) {
      final escopo = await _perguntarEscopo(context, 'evento');
      if (escopo == null) return;

      if (escopo == 'uma') {
        try {
          await ref.read(eventServiceProvider).deleteOccurrence(eventId, dataOcorrencia);
          ref.invalidate(upcomingEventsProvider);
          if (context.mounted) Navigator.of(context).pop();
        } catch (e) {
          if (context.mounted) avisar(context, 'Erro ao excluir: ${mensagemDeErroAmigavel(e)}');
        }
        return;
      }
    }

    if (!context.mounted) return;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir evento?'),
        content: Text(
          'Isso vai apagar "$titulo" permanentemente'
          '${recorrente ? ' (todas as ocorrências da série)' : ''}. '
          'Essa ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: dialogContext.cores.aoVivo),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmou != true) return;

    try {
      await ref.read(eventServiceProvider).delete(eventId);
      ref.invalidate(upcomingEventsProvider);
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) avisar(context, 'Erro ao excluir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  Future<String?> _perguntarEscopo(
    BuildContext context,
    String tipoItem, {
    String acao = 'excluir',
    bool destrutivo = true,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Esse $tipoItem se repete toda semana'),
        content: Text('O que você quer $acao?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('uma'),
            child: const Text('Só esta data'),
          ),
          TextButton(
            style: destrutivo ? TextButton.styleFrom(foregroundColor: dialogContext.cores.aoVivo) : null,
            onPressed: () => Navigator.of(dialogContext).pop('todas'),
            child: const Text('Toda a série'),
          ),
        ],
      ),
    );
  }
}

/// Compartilhar: manda a foto do evento (se houver) junto com o texto
/// (titulo, data/hora, local, descricao) -- mesmo texto do card antigo
/// da Inicio (montarTextoCompartilharEvento).
class _BotaoCompartilharEvento extends StatefulWidget {
  final EventModel evento;
  final DateTime data;
  const _BotaoCompartilharEvento({required this.evento, required this.data});

  @override
  State<_BotaoCompartilharEvento> createState() => _BotaoCompartilharEventoState();
}

class _BotaoCompartilharEventoState extends State<_BotaoCompartilharEvento> {
  bool _compartilhando = false;

  Future<void> _compartilhar() async {
    final texto = montarTextoCompartilharEvento(widget.evento, widget.data);

    setState(() => _compartilhando = true);
    try {
      if (widget.evento.fotoUrl != null) {
        final resposta = await http.get(Uri.parse(widget.evento.fotoUrl!));
        final arquivo = XFile.fromData(
          resposta.bodyBytes,
          name: 'convite.jpg',
          mimeType: 'image/jpeg',
        );
        await Share.shareXFiles([arquivo], text: texto);
      } else {
        await Share.share(texto);
      }
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível compartilhar: ${mensagemDeErroAmigavel(e)}');
    } finally {
      if (mounted) setState(() => _compartilhando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Compartilhar',
      onPressed: _compartilhando ? null : _compartilhar,
      icon: _compartilhando
          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icones.compartilhar),
    );
  }
}

/// Evento com inscricao (retiro, conferencia): valor, parcelas, formas
/// de pagamento, progresso e os MEUS pagamentos pra esse evento.
class _SecaoPagamentosEvento extends StatefulWidget {
  final EventModel evento;
  const _SecaoPagamentosEvento({required this.evento});

  @override
  State<_SecaoPagamentosEvento> createState() => _SecaoPagamentosEventoState();
}

class _SecaoPagamentosEventoState extends State<_SecaoPagamentosEvento> {
  late Future<List<ContribuicaoModel>> _futuroPagamentos;

  @override
  void initState() {
    super.initState();
    _futuroPagamentos = ContribuicaoService().listarMeusPagamentosDoEvento(widget.evento.id);
  }

  static const _labelMetodo = {
    'pix': 'Pix',
    'cartao': 'Cartão',
    'dinheiro': 'Dinheiro',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final valorTotal = widget.evento.valorTotal ?? 0;
    final formatoMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    return FutureBuilder<List<ContribuicaoModel>>(
      future: _futuroPagamentos,
      builder: (context, snapshot) {
        final pagamentos = snapshot.data ?? [];
        final totalPago = pagamentos.fold<double>(0, (soma, p) => soma + p.valor);
        final progresso = valorTotal > 0 ? (totalPago / valorTotal).clamp(0.0, 1.0) : 0.0;
        final porcentagem = (progresso * 100).round();

        return Cartao(
          padding: const EdgeInsets.all(Espaco.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icones.ingresso, size: 22),
                  const SizedBox(width: Espaco.xs),
                  Text('Inscrição', style: context.textos.titleMedium),
                ],
              ),
              const SizedBox(height: Espaco.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(Raio.chip),
                child: LinearProgressIndicator(value: progresso, minHeight: 8),
              ),
              const SizedBox(height: Espaco.xs),
              Text(
                '$porcentagem% pago · ${formatoMoeda.format(totalPago)} de ${formatoMoeda.format(valorTotal)}',
                style: context.textos.bodySmall,
              ),
              if (widget.evento.parcelasSugeridas != null) ...[
                const SizedBox(height: Espaco.sm),
                Text(
                  'Parcelas sugeridas: ${widget.evento.parcelasSugeridas}x de '
                  '${formatoMoeda.format(valorTotal / widget.evento.parcelasSugeridas!)}',
                  style: context.textos.bodyMedium,
                ),
              ],
              if (widget.evento.metodosPagamento != null && widget.evento.metodosPagamento!.isNotEmpty) ...[
                const SizedBox(height: Espaco.xxs),
                Text(
                  'Formas de pagamento: ${widget.evento.metodosPagamento!.map((m) => _labelMetodo[m] ?? m).join(', ')}',
                  style: context.textos.bodyMedium,
                ),
              ],
              const SizedBox(height: Espaco.md),
              Divider(color: c.borda),
              const SizedBox(height: Espaco.sm),
              Text('Meus pagamentos', style: context.textos.titleSmall),
              const SizedBox(height: Espaco.xs),
              if (snapshot.connectionState == ConnectionState.waiting)
                const EsqueletoLista(itens: 1)
              else if (pagamentos.isEmpty)
                Text(
                  'Nenhum pagamento registrado ainda. Fale com a administração.',
                  style: context.textos.bodyMedium?.copyWith(color: c.textoSecundario),
                )
              else
                ...pagamentos.map((p) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: Espaco.xxs),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(DateFormat('dd/MM/yyyy').format(p.data), style: context.textos.bodyMedium),
                          Text(formatoMoeda.format(p.valor),
                              style: context.textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    )),
            ],
          ),
        );
      },
    );
  }
}
