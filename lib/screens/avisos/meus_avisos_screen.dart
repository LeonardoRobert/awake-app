import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/avisos_provider.dart';
import 'avisos_comum.dart';
import 'novo_aviso_sheet.dart';

/// Perfil > Meus avisos publicados (lideres).
class MeusAvisosScreen extends ConsumerWidget {
  const MeusAvisosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(feedAvisosProvider);
    return TelaTituloGrande(
      titulo: 'Meus avisos',
      mostrarAvatar: false,
      onRefresh: () => ref.refresh(feedAvisosProvider.future),
      botaoFlutuante: FloatingActionButton.extended(
        onPressed: () => abrirNovoAviso(context),
        icon: const Icon(Icones.mais, size: 20),
        label: const Text('Novo aviso'),
      ),
      slivers: [
        ...async.when(
          loading: () => [SliverTela.box(const Esqueleto.cartao(altura: 160))],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(feedAvisosProvider),
            )),
          ],
          data: (todos) {
            final meus = todos.where((a) => a.ehAutor).toList();
            if (meus.isEmpty) {
              return [
                SliverTela.box(
                  const EstadoVazio(
                    titulo: 'Você ainda não publicou avisos',
                    mensagem: 'Os avisos que você publicar aparecem aqui, com o botão de enviar no WhatsApp.',
                  ),
                  topo: Espaco.lg,
                ),
              ];
            }
            return [
              SliverTela(
                sliver: SliverList.separated(
                  itemCount: meus.length,
                  separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                  itemBuilder: (_, i) => CartaoAviso(aviso: meus[i]),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 72)),
            ];
          },
        ),
      ],
    );
  }
}
