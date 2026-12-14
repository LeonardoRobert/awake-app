import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/oracao_provider.dart';
import 'oracao_comum.dart';

/// Oracao: pedidos de oracao e testemunhos da igreja.
class OracaoScreen extends ConsumerStatefulWidget {
  const OracaoScreen({super.key});

  @override
  ConsumerState<OracaoScreen> createState() => _OracaoScreenState();
}

class _OracaoScreenState extends ConsumerState<OracaoScreen> {
  bool _testemunhos = false;

  @override
  Widget build(BuildContext context) {
    return TelaTituloGrande(
      titulo: 'Oração',
      onRefresh: () async {
        atualizarOracao(ref);
        await (_testemunhos ? ref.read(muralTestemunhosProvider.future) : ref.read(muralPedidosProvider.future));
      },
      slivers: [
        SliverTela.box(
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Pedidos')),
              ButtonSegment(value: true, label: Text('Testemunhos')),
            ],
            selected: {_testemunhos},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _testemunhos = s.first),
          ),
        ),
        SliverTela.box(
          FilledButton.icon(
            onPressed: () => _testemunhos ? abrirNovoTestemunho(context) : abrirNovoPedido(context),
            icon: Icon(_testemunhos ? Icones.biblia : Icones.oracao, size: 20),
            label: Text(_testemunhos ? 'Compartilhar um testemunho' : 'Fazer um pedido'),
          ),
          topo: Espaco.md,
        ),
        ...(_testemunhos ? _slivTestemunhos() : _slivPedidos()),
      ],
    );
  }

  List<Widget> _slivPedidos() {
    return ref.watch(muralPedidosProvider).when(
          loading: () => [SliverTela.box(const EsqueletoLista(), topo: Espaco.lg)],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(muralPedidosProvider),
            )),
          ],
          data: (pedidos) => pedidos.isEmpty
              ? [
                  SliverTela.box(
                    const EstadoVazio(
                      titulo: 'Nenhum pedido no mural',
                      mensagem: 'Compartilhe um pedido e a igreja vai orar com você.',
                    ),
                    topo: Espaco.md,
                  ),
                ]
              : [
                  SliverTela(
                    topo: Espaco.lg,
                    sliver: SliverList.separated(
                      itemCount: pedidos.length,
                      separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                      itemBuilder: (_, i) => CartaoPedido(pedido: pedidos[i]),
                    ),
                  ),
                ],
        );
  }

  List<Widget> _slivTestemunhos() {
    return ref.watch(muralTestemunhosProvider).when(
          loading: () => [SliverTela.box(const EsqueletoLista(), topo: Espaco.lg)],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(muralTestemunhosProvider),
            )),
          ],
          data: (lista) => lista.isEmpty
              ? [
                  SliverTela.box(
                    const EstadoVazio(
                      titulo: 'Nenhum testemunho por enquanto',
                      mensagem: 'Os testemunhos aprovados pela liderança aparecem aqui.',
                    ),
                    topo: Espaco.md,
                  ),
                ]
              : [
                  SliverTela(
                    topo: Espaco.lg,
                    sliver: SliverList.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                      itemBuilder: (_, i) => CartaoTestemunho(testemunho: lista[i]),
                    ),
                  ),
                ],
        );
  }
}
