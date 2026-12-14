import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/oracao_provider.dart';
import '../oracao/oracao_comum.dart';

/// Perfil > Meus pedidos de oracao (inclusive os privados).
class MeusPedidosScreen extends ConsumerWidget {
  const MeusPedidosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(meusPedidosProvider);
    return TelaTituloGrande(
      titulo: 'Meus pedidos',
      mostrarAvatar: false,
      onRefresh: () => ref.refresh(meusPedidosProvider.future),
      slivers: [
        ...async.when(
          loading: () => [SliverTela.box(const EsqueletoLista())],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(meusPedidosProvider),
            )),
          ],
          data: (lista) => lista.isEmpty
              ? [
                  SliverTela.box(
                    EstadoVazio(
                      titulo: 'Você ainda não fez pedidos',
                      mensagem: 'Seus pedidos de oração aparecem aqui, inclusive os privados.',
                      rotuloAcao: 'Fazer um pedido',
                      onAcao: () => abrirNovoPedido(context),
                    ),
                    topo: Espaco.lg,
                  ),
                ]
              : [
                  SliverTela(
                    sliver: SliverList.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                      itemBuilder: (_, i) => CartaoPedido(pedido: lista[i], mostrarVisibilidade: true),
                    ),
                  ),
                ],
        ),
      ],
    );
  }
}
