import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/culto_model.dart';
import '../../providers/explorar_provider.dart';
import '../explorar/culto_comum.dart';

/// Perfil > Minhas anotacoes: todas as anotacoes de culto da pessoa,
/// agrupadas por culto (mais recentes primeiro), com filtro por
/// categoria. Tocar no culto abre o video direto na aba de anotacoes.
class MinhasAnotacoesScreen extends ConsumerStatefulWidget {
  const MinhasAnotacoesScreen({super.key});

  @override
  ConsumerState<MinhasAnotacoesScreen> createState() => _MinhasAnotacoesScreenState();
}

class _MinhasAnotacoesScreenState extends ConsumerState<MinhasAnotacoesScreen> {
  String? _categoria; // null = Todas

  @override
  Widget build(BuildContext context) {
    final anotacoesAsync = ref.watch(minhasAnotacoesProvider);

    return TelaTituloGrande(
      titulo: 'Minhas anotações',
      mostrarAvatar: false,
      onRefresh: () => ref.refresh(minhasAnotacoesProvider.future),
      slivers: [
        ...anotacoesAsync.when(
          loading: () => [SliverTela.box(const EsqueletoLista())],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(minhasAnotacoesProvider),
            )),
          ],
          data: (todas) {
            if (todas.isEmpty) {
              return [
                SliverTela.box(
                  const EstadoVazio(
                    titulo: 'Nenhuma anotação ainda',
                    mensagem: 'Abra um culto na aba Explorar e toque em "Minhas anotações".',
                  ),
                  topo: Espaco.lg,
                ),
              ];
            }

            final presentes = categoriasCulto.where((c) => todas.any((a) => a.cultoCategoria == c)).toList();
            final filtradas = _categoria == null ? todas : todas.where((a) => a.cultoCategoria == _categoria).toList();

            // Agrupa por culto, mantendo a ordem da anotacao mais recente.
            final grupos = <String, List<AnotacaoCulto>>{};
            for (final a in filtradas) {
              grupos.putIfAbsent(a.videoId, () => []).add(a);
            }
            final ids = grupos.keys.toList();

            return [
              if (presentes.length > 1)
                SliverToBoxAdapter(
                  child: BarraChips<String?>(
                    opcoes: [(null, 'Todas'), for (final c in presentes) (c, c)],
                    selecionado: _categoria,
                    onSelecionar: (v) => setState(() => _categoria = v),
                  ),
                ),
              SliverTela(
                topo: Espaco.sm,
                sliver: SliverList.builder(
                  itemCount: ids.length,
                  itemBuilder: (context, i) {
                    final notas = grupos[ids[i]]!;
                    final primeira = notas.first;
                    return Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : Espaco.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            borderRadius: Raio.botaoBr,
                            onTap: () => context.push('/culto/${primeira.videoId}?aba=anotacoes'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
                              child: Row(
                                children: [
                                  Miniatura(url: 'https://i.ytimg.com/vi/${primeira.videoId}/mqdefault.jpg', largura: 72),
                                  const SizedBox(width: Espaco.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(primeira.cultoTitulo,
                                            style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis),
                                        Text(
                                          [
                                            primeira.cultoCategoria,
                                            if (primeira.cultoData != null) dataCurtaCulto(primeira.cultoData!),
                                          ].join(' · '),
                                          style: context.textos.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icones.avancar, size: 18, color: context.cores.textoSecundario),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: Espaco.xs),
                          for (final n in notas) ...[
                            CartaoAnotacao(
                              anotacao: n,
                              onTap: () => context.push('/culto/${n.videoId}?aba=anotacoes'),
                            ),
                            const SizedBox(height: Espaco.xs),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ];
          },
        ),
      ],
    );
  }
}
