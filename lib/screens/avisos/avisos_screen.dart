import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/aviso_model.dart';
import '../../providers/avisos_provider.dart';
import 'avisos_comum.dart';
import 'novo_aviso_sheet.dart';

/// Avisos: recados da igreja e dos lideres dos ministerios/grupos da
/// pessoa. Fixados no topo, filtro por ministerio/grupo, nao lidos com
/// indicador, e "Novo aviso" pra quem lidera.
class AvisosScreen extends ConsumerStatefulWidget {
  const AvisosScreen({super.key});

  @override
  ConsumerState<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends ConsumerState<AvisosScreen> {
  String? _filtro; // null = Todos | 'igreja' | 'm:slug' | 'g:id'

  bool _passaNoFiltro(Aviso a) {
    if (_filtro == null) return true;
    if (_filtro == 'igreja') return a.publicoIgreja;
    return a.publicos.any((p) => p.chave == _filtro);
  }

  Future<void> _marcarTodosLidos(List<Aviso> avisos) async {
    final ids = avisos.where((a) => !a.lido).map((a) => a.id).toList();
    try {
      await ref.read(avisosServiceProvider).marcarLidos(ids);
      ref.invalidate(feedAvisosProvider);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível marcar como lidos: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(feedAvisosProvider);
    final podePublicar = ref.watch(publicosDisponiveisProvider).valueOrNull?.podePublicar ?? false;
    final avisos = feedAsync.valueOrNull ?? const <Aviso>[];
    final naoLidos = avisos.where((a) => !a.lido).length;

    // Chips: so os publicos que aparecem no feed da pessoa.
    final opcoes = <(String?, String)>[(null, 'Todos')];
    if (avisos.any((a) => a.publicoIgreja)) opcoes.add(('igreja', 'Igreja'));
    final vistos = <String>{};
    for (final a in avisos) {
      for (final p in a.publicos) {
        if (vistos.add(p.chave)) opcoes.add((p.chave, p.nome));
      }
    }

    return TelaTituloGrande(
      titulo: 'Avisos',
      onRefresh: () async {
        ref.invalidate(publicosDisponiveisProvider);
        ref.invalidate(feedAvisosProvider);
        await ref.read(feedAvisosProvider.future);
      },
      acoes: [
        if (naoLidos > 0)
          IconButton(
            tooltip: 'Marcar todos como lidos',
            icon: const Icon(Icones.marcarLidos),
            onPressed: () => _marcarTodosLidos(avisos),
          ),
      ],
      botaoFlutuante: podePublicar
          ? FloatingActionButton.extended(
              onPressed: () => abrirNovoAviso(context),
              icon: const Icon(Icones.mais, size: 20),
              label: const Text('Novo aviso'),
            )
          : null,
      slivers: [
        if (opcoes.length > 2)
          SliverToBoxAdapter(
            child: BarraChips<String?>(
              opcoes: opcoes,
              selecionado: _filtro,
              onSelecionar: (v) => setState(() => _filtro = v),
            ),
          ),
        ...feedAsync.when(
          loading: () => [
            SliverTela.box(const Esqueleto.cartao(altura: 180)),
            SliverTela.box(const Esqueleto.cartao(altura: 140), topo: Espaco.sm)
          ],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(feedAvisosProvider),
            )),
          ],
          data: (todos) {
            final lista = todos.where(_passaNoFiltro).toList();
            if (lista.isEmpty) {
              return [
                SliverTela.box(
                  EstadoVazio(
                    titulo: 'Nenhum aviso por enquanto',
                    mensagem: _filtro == null
                        ? 'Os recados da igreja e dos seus ministérios vão aparecer aqui.'
                        : 'Nenhum aviso para este filtro.',
                  ),
                  topo: Espaco.lg,
                ),
              ];
            }
            return [
              SliverTela(
                topo: Espaco.sm,
                sliver: SliverList.separated(
                  itemCount: lista.length,
                  separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                  itemBuilder: (_, i) => CartaoAviso(aviso: lista[i]),
                ),
              ),
              // Espaco pro botao flutuante nao cobrir o ultimo card.
              if (podePublicar) const SliverToBoxAdapter(child: SizedBox(height: 72)),
            ];
          },
        ),
      ],
    );
  }
}
