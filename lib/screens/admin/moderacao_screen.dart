import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/avisos_provider.dart';
import '../../providers/oracao_provider.dart';
import '../../services/oracao_service.dart';
import '../avisos/avisos_comum.dart' show tempoRelativo;
import '../oracao/oracao_comum.dart';

/// Lideranca pastoral: aprovar testemunhos e tratar comentarios
/// denunciados.
class ModeracaoScreen extends ConsumerStatefulWidget {
  const ModeracaoScreen({super.key});

  @override
  ConsumerState<ModeracaoScreen> createState() => _ModeracaoScreenState();
}

class _ModeracaoScreenState extends ConsumerState<ModeracaoScreen> {
  bool _denuncias = false;

  // Criado so quando um botao e' tocado (nao no build).
  OracaoService get _servico => ref.read(oracaoServiceProvider);

  Future<void> _executar(Future<void> Function() acao, String ok) async {
    try {
      await acao();
      ref.invalidate(testemunhosPendentesProvider);
      ref.invalidate(denunciasPendentesProvider);
      ref.invalidate(muralTestemunhosProvider);
      ref.invalidate(feedAvisosProvider);
      if (mounted) avisar(context, ok);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível concluir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return TelaTituloGrande(
      titulo: 'Moderação',
      mostrarAvatar: false,
      onRefresh: () async {
        ref.invalidate(testemunhosPendentesProvider);
        ref.invalidate(denunciasPendentesProvider);
      },
      slivers: [
        SliverTela.box(
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Testemunhos')),
              ButtonSegment(value: true, label: Text('Denúncias')),
            ],
            selected: {_denuncias},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _denuncias = s.first),
          ),
        ),
        if (!_denuncias)
          ...ref.watch(testemunhosPendentesProvider).when(
                loading: () => [SliverTela.box(const EsqueletoLista(), topo: Espaco.md)],
                error: (e, _) => [SliverTela.box(EstadoErro(mensagem: mensagemDeErroAmigavel(e)))],
                data: (lista) => lista.isEmpty
                    ? [
                        SliverTela.box(
                          const EstadoVazio(
                              titulo: 'Nada para aprovar', mensagem: 'Os testemunhos novos aparecem aqui.'),
                          topo: Espaco.md,
                        ),
                      ]
                    : [
                        SliverTela(
                          topo: Espaco.md,
                          sliver: SliverList.separated(
                            itemCount: lista.length,
                            separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                            itemBuilder: (_, i) {
                              final t = lista[i];
                              return CartaoTestemunho(
                                testemunho: t,
                                rodape: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (t.anonimo)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: Espaco.xs),
                                        child: Text('Vai aparecer como anônimo.', style: context.textos.bodySmall),
                                      ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () => _executar(
                                                () => _servico.recusarTestemunho(t.id), 'Testemunho recusado.'),
                                            child: const Text('Recusar'),
                                          ),
                                        ),
                                        const SizedBox(width: Espaco.sm),
                                        Expanded(
                                          child: FilledButton(
                                            onPressed: () => _executar(
                                                () => _servico.aprovarTestemunho(t.id), 'Testemunho publicado.'),
                                            child: const Text('Aprovar'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
              )
        else
          ...ref.watch(denunciasPendentesProvider).when(
                loading: () => [SliverTela.box(const EsqueletoLista(), topo: Espaco.md)],
                error: (e, _) => [SliverTela.box(EstadoErro(mensagem: mensagemDeErroAmigavel(e)))],
                data: (lista) => lista.isEmpty
                    ? [
                        SliverTela.box(
                          const EstadoVazio(
                              titulo: 'Nenhuma denúncia', mensagem: 'Comentários denunciados aparecem aqui.'),
                          topo: Espaco.md,
                        ),
                      ]
                    : [
                        SliverTela(
                          topo: Espaco.md,
                          sliver: SliverList.separated(
                            itemCount: lista.length,
                            separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                            itemBuilder: (_, i) {
                              final d = lista[i];
                              return Cartao(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Avatar(nome: d.autor.nome, fotoUrl: d.autor.fotoUrl, tamanho: 32),
                                        const SizedBox(width: Espaco.sm),
                                        Expanded(
                                          child: Text('${d.autor.nome} · ${tempoRelativo(d.criadoEm)}',
                                              style: context.textos.labelMedium),
                                        ),
                                        Tag(d.totalDenuncias == 1 ? '1 denúncia' : '${d.totalDenuncias} denúncias'),
                                      ],
                                    ),
                                    const SizedBox(height: Espaco.sm),
                                    Text(d.texto, style: context.textos.bodyLarge),
                                    TextButton(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                      onPressed: () => context.push('/avisos/${d.avisoId}'),
                                      child: const Text('Ver o aviso'),
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () => _executar(() => _servico.descartarDenuncias(d.comentarioId),
                                                'Denúncia descartada. O comentário continua.'),
                                            child: const Text('Manter'),
                                          ),
                                        ),
                                        const SizedBox(width: Espaco.sm),
                                        Expanded(
                                          child: FilledButton(
                                            onPressed: () => _executar(
                                              () => ref.read(avisosServiceProvider).apagarComentario(d.comentarioId),
                                              'Comentário apagado.',
                                            ),
                                            child: const Text('Apagar'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
              ),
      ],
    );
  }
}
