import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/agenda_util.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/auth_provider.dart';
import '../../providers/event_provider.dart';
import '../../services/disponibilidade_service.dart';

final disponibilidadeServiceProvider = Provider((ref) => DisponibilidadeService());

typedef ParamsMes = ({String ministerio, int ano, int mes});

final minhasRespostasProvider = FutureProvider.autoDispose.family<Map<String, bool>, ParamsMes>((ref, p) {
  return ref.watch(disponibilidadeServiceProvider).minhasRespostas(p.ministerio, p.ano, p.mes);
});

/// Membro: em quais cultos do mes pode servir no ministerio. Aberta pelo
/// link que o lider manda no grupo do WhatsApp, ou pela aba Escalas.
class DisponibilidadeScreen extends ConsumerStatefulWidget {
  final String ministerio;
  final int ano;
  final int mes;
  const DisponibilidadeScreen({super.key, required this.ministerio, required this.ano, required this.mes});

  @override
  ConsumerState<DisponibilidadeScreen> createState() => _DisponibilidadeScreenState();
}

class _DisponibilidadeScreenState extends ConsumerState<DisponibilidadeScreen> {
  final _local = <String, bool>{}; // respostas otimistas

  ParamsMes get _p => (ministerio: widget.ministerio, ano: widget.ano, mes: widget.mes);

  Future<void> _responder(CultoEscala culto, bool disponivel) async {
    HapticFeedback.selectionClick();
    final anterior = _local[culto.chave];
    setState(() => _local[culto.chave] = disponivel);
    try {
      await ref.read(disponibilidadeServiceProvider).responder(widget.ministerio, culto, disponivel);
    } catch (e) {
      if (!mounted) return;
      setState(() => anterior == null ? _local.remove(culto.chave) : _local[culto.chave] = anterior);
      avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final perfil = ref.watch(currentProfileProvider).valueOrNull;
    final participa = perfil?.ministerios.any((m) => m.ministerio == widget.ministerio) ?? false;
    final eventosAsync = ref.watch(upcomingEventsProvider);
    final respostasAsync = ref.watch(minhasRespostasProvider(_p));
    final m = nomeDoMes(widget.ano, widget.mes);

    final List<Widget> conteudo;
    if (perfil != null && !participa) {
      conteudo = [
        SliverTela.box(
          EstadoVazio(
            titulo: 'Essa escala é de outro ministério',
            mensagem: 'Só quem participa de ${nomeMinisterio(widget.ministerio)} responde a disponibilidade.',
          ),
          topo: Espaco.lg,
        ),
      ];
    } else if (eventosAsync.isLoading || respostasAsync.isLoading) {
      conteudo = [SliverTela.box(const EsqueletoLista())];
    } else if (eventosAsync.hasError || respostasAsync.hasError) {
      conteudo = [
        SliverTela.box(EstadoErro(
          mensagem: mensagemDeErroAmigavel(eventosAsync.error ?? respostasAsync.error!),
          onTentarDeNovo: () {
            ref.invalidate(upcomingEventsProvider);
            ref.invalidate(minhasRespostasProvider(_p));
          },
        )),
      ];
    } else {
      final cultos = cultosDoMes(eventosAsync.valueOrNull!, widget.ano, widget.mes);
      final respostas = {...respostasAsync.valueOrNull!, ..._local};
      final respondidos = cultos.where((cu) => respostas.containsKey(cu.chave)).length;
      conteudo = cultos.isEmpty
          ? [
              SliverTela.box(
                const EstadoVazio(titulo: 'Nenhum culto pela frente neste mês'),
                topo: Espaco.lg,
              ),
            ]
          : [
              SliverTela.box(
                Text(
                  respondidos == cultos.length
                      ? 'Tudo respondido. Obrigado! A liderança monta a escala e você vê em Escalas › Minhas escalas.'
                      : 'Toque em cada culto. Você pode mudar até a escala ser montada.',
                  style: context.textos.bodyMedium?.copyWith(color: c.textoSecundario),
                ),
              ),
              SliverTela(
                topo: Espaco.md,
                sliver: SliverList.separated(
                  itemCount: cultos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                  itemBuilder: (_, i) {
                    final cu = cultos[i];
                    final r = respostas[cu.chave];
                    return Cartao(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${diaSemana(cu.data)[0].toUpperCase()}${diaSemana(cu.data).substring(1)}, '
                            '${DateFormat("d 'de' MMMM", 'pt_BR').format(cu.data)} · ${horaCurta(cu.data)}',
                            style: context.textos.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(cu.evento.titulo,
                              style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: Espaco.sm),
                          Row(
                            children: [
                              ChipFiltro(
                                  rotulo: 'Posso servir', selecionado: r == true, onTap: () => _responder(cu, true)),
                              const SizedBox(width: Espaco.xs),
                              ChipFiltro(
                                  rotulo: 'Não posso', selecionado: r == false, onTap: () => _responder(cu, false)),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ];
    }

    return TelaTituloGrande(
      titulo: 'Disponibilidade',
      subtitulo: '${nomeMinisterio(widget.ministerio)} · ${m[0].toUpperCase()}${m.substring(1)}',
      mostrarAvatar: false,
      onRefresh: () async => ref.invalidate(minhasRespostasProvider(_p)),
      slivers: conteudo,
    );
  }
}
