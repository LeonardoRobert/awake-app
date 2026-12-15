import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/aviso_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/avisos_provider.dart';
import 'avisos_comum.dart';

/// Aviso aberto: texto completo, reacoes e comentarios (campo de
/// comentario fixo embaixo, estilo chat).
class AvisoDetalheScreen extends ConsumerStatefulWidget {
  final String avisoId;
  const AvisoDetalheScreen({super.key, required this.avisoId});

  @override
  ConsumerState<AvisoDetalheScreen> createState() => _AvisoDetalheScreenState();
}

class _AvisoDetalheScreenState extends ConsumerState<AvisoDetalheScreen> {
  final _comentario = TextEditingController();
  bool _enviando = false;
  bool _marcouLido = false;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  void _marcarLido(Aviso a) {
    if (_marcouLido || a.lido) return;
    _marcouLido = true;
    ref.read(avisosServiceProvider).marcarLidos([a.id]).then((_) {
      ref.invalidate(feedAvisosProvider);
    }).catchError((_) {});
  }

  Future<void> _enviarComentario() async {
    final texto = _comentario.text.trim();
    if (texto.isEmpty) return;
    setState(() => _enviando = true);
    try {
      await ref.read(avisosServiceProvider).comentar(widget.avisoId, texto);
      _comentario.clear();
      ref.invalidate(comentariosProvider(widget.avisoId));
      atualizarAviso(ref, widget.avisoId);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível comentar: ${mensagemDeErroAmigavel(e)}');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _acao(String acao, Aviso a) async {
    final servico = ref.read(avisosServiceProvider);
    try {
      switch (acao) {
        case 'whatsapp':
          await enviarAvisoNoWhatsApp(context, a);
          return;
        case 'comentarios':
          await servico.definirComentariosAtivos(a.id, !a.comentariosAtivos);
          if (mounted) avisar(context, a.comentariosAtivos ? 'Comentários desativados.' : 'Comentários ativados.');
        case 'fixar':
          await servico.definirFixado(a.id, !a.fixado);
          if (mounted) avisar(context, a.fixado ? 'Aviso desafixado.' : 'Aviso fixado no topo.');
        case 'apagar':
          final ok = await _confirmar('Apagar aviso?', 'O aviso, as reações e os comentários serão apagados.');
          if (ok != true) return;
          await servico.apagar(a.id);
          ref.invalidate(feedAvisosProvider);
          if (mounted) Navigator.of(context).pop();
          return;
      }
      atualizarAviso(ref, a.id);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível concluir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  Future<bool?> _confirmar(String titulo, String texto) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(titulo),
          content: Text(texto),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: ctx.cores.aoVivo),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Apagar'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final avisoAsync = ref.watch(avisoDetalheProvider(widget.avisoId));
    final aviso = avisoAsync.valueOrNull;
    final ehAdmin = ref.watch(currentProfileProvider).valueOrNull?.isAdmin ?? false;
    if (aviso != null) _marcarLido(aviso);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aviso'),
        actions: [
          if (aviso != null && aviso.podeModerar) ...[
            IconButton(
              tooltip: 'Enviar no WhatsApp',
              icon: const Icon(Icones.whatsapp),
              onPressed: () => _acao('whatsapp', aviso),
            ),
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              icon: const Icon(Icones.maisOpcoes),
              onSelected: (v) => _acao(v, aviso),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'comentarios',
                  child: Text(aviso.comentariosAtivos ? 'Desativar comentários' : 'Ativar comentários'),
                ),
                if (ehAdmin) PopupMenuItem(value: 'fixar', child: Text(aviso.fixado ? 'Desafixar' : 'Fixar no topo')),
                const PopupMenuItem(value: 'apagar', child: Text('Apagar aviso')),
              ],
            ),
          ] else if (aviso != null)
            IconButton(
              tooltip: 'Compartilhar',
              icon: const Icon(Icones.compartilhar),
              onPressed: () => enviarAvisoNoWhatsApp(context, aviso),
            ),
          const SizedBox(width: Espaco.xxs),
        ],
      ),
      body: avisoAsync.when(
        loading: () => const Padding(padding: EdgeInsets.all(Espaco.tela), child: Esqueleto.cartao(altura: 220)),
        error: (e, _) => EstadoErro(
          mensagem: mensagemDeErroAmigavel(e),
          onTentarDeNovo: () => ref.invalidate(avisoDetalheProvider(widget.avisoId)),
        ),
        data: (a) {
          if (a == null) {
            return const EstadoVazio(
              titulo: 'Aviso indisponível',
              mensagem: 'Ele pode ter sido apagado, ou não é para os seus ministérios.',
            );
          }
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(comentariosProvider(a.id));
                    ref.invalidate(avisoDetalheProvider(a.id));
                    await ref.read(avisoDetalheProvider(a.id).future);
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.xs, Espaco.tela, Espaco.lg),
                    children: [
                      CartaoAviso(aviso: a, resumido: false),
                      const SizedBox(height: Espaco.lg),
                      _ListaComentarios(aviso: a),
                    ],
                  ),
                ),
              ),
              if (a.comentariosAtivos)
                _CampoComentario(controller: _comentario, enviando: _enviando, onEnviar: _enviarComentario)
              else
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(Espaco.md),
                    child: Text(
                      'Os comentários estão desativados neste aviso.',
                      style: context.textos.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ListaComentarios extends ConsumerWidget {
  final Aviso aviso;
  const _ListaComentarios({required this.aviso});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comentariosAsync = ref.watch(comentariosProvider(aviso.id));
    return comentariosAsync.when(
      loading: () => const EsqueletoLista(itens: 2),
      error: (e, _) => EstadoErro(
        mensagem: mensagemDeErroAmigavel(e),
        onTentarDeNovo: () => ref.invalidate(comentariosProvider(aviso.id)),
      ),
      data: (lista) {
        if (lista.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: Espaco.lg),
            child: Text(
              aviso.comentariosAtivos ? 'Nenhum comentário ainda.' : '',
              style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
              textAlign: TextAlign.center,
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TituloSecao('${lista.length} ${lista.length == 1 ? 'comentário' : 'comentários'}'),
            for (final c in lista) _ItemComentario(avisoId: aviso.id, comentario: c),
          ],
        );
      },
    );
  }
}

class _ItemComentario extends ConsumerWidget {
  final String avisoId;
  final ComentarioAviso comentario;
  const _ItemComentario({required this.avisoId, required this.comentario});

  Future<void> _reagir(BuildContext context, WidgetRef ref, Offset posicao) async {
    final escolha = await mostrarBarraReacoes(context, posicao: posicao, atual: comentario.minhaReacao);
    if (escolha == null) return;
    try {
      await ref.read(avisosServiceProvider).reagirComentario(comentario.id, escolha.isEmpty ? null : escolha);
      ref.invalidate(comentariosProvider(avisoId));
    } catch (e) {
      if (context.mounted) avisar(context, 'Não foi possível reagir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  Future<void> _opcoes(BuildContext context, WidgetRef ref) async {
    final acao = await mostrarFolha<String>(
      context,
      builder: (ctx) => ConteudoFolha(
        padding: const EdgeInsets.fromLTRB(Espaco.xs, 0, Espaco.xs, Espaco.lg),
        children: [
          if (comentario.podeApagar)
            ItemLista(
                icone: Icones.apagar,
                titulo: 'Apagar comentário',
                destrutivo: true,
                onTap: () => Navigator.of(ctx).pop('apagar')),
          ItemLista(
              icone: Icones.denunciar,
              titulo: 'Denunciar comentário',
              mostrarSeta: false,
              onTap: () => Navigator.of(ctx).pop('denunciar')),
        ],
      ),
    );
    if (acao == null || !context.mounted) return;
    final servico = ref.read(avisosServiceProvider);
    try {
      if (acao == 'apagar') {
        await servico.apagarComentario(comentario.id);
        ref.invalidate(comentariosProvider(avisoId));
        ref.invalidate(avisoDetalheProvider(avisoId));
        ref.invalidate(feedAvisosProvider);
      } else {
        await servico.denunciarComentario(comentario.id, null);
        if (context.mounted) avisar(context, 'Obrigado. A liderança vai analisar.');
      }
    } catch (e) {
      if (context.mounted) avisar(context, 'Não foi possível concluir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.cores;
    return GestureDetector(
      onLongPressStart: (d) => _reagir(context, ref, d.globalPosition),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Avatar(nome: comentario.autor.nome, fotoUrl: comentario.autor.fotoUrl, tamanho: 34),
            const SizedBox(width: Espaco.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(Espaco.sm, Espaco.xs, Espaco.sm, Espaco.sm),
                    decoration: BoxDecoration(color: c.superficie, borderRadius: Raio.cardCompactoBr),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(comentario.autor.nome,
                                  style: context.textos.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            const SizedBox(width: 6),
                            Text(tempoRelativo(comentario.criadoEm), style: context.textos.bodySmall),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(comentario.texto, style: context.textos.bodyMedium),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Builder(
                        builder: (bCtx) => TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: c.textoSecundario,
                            padding: const EdgeInsets.symmetric(horizontal: Espaco.xs),
                          ),
                          onPressed: () {
                            final caixa = bCtx.findRenderObject() as RenderBox?;
                            final pos =
                                caixa == null ? Offset.zero : caixa.localToGlobal(caixa.size.center(Offset.zero));
                            _reagir(context, ref, pos);
                          },
                          child: comentario.minhaReacao != null
                              ? Text(comentario.minhaReacao!, style: estiloEmoji(16))
                              : const Text('Reagir'),
                        ),
                      ),
                      if (comentario.reacoes.isNotEmpty)
                        Expanded(
                          child: ReacoesAgrupadas(
                            reacoes: comentario.reacoes,
                            minhaReacao: comentario.minhaReacao,
                            compacto: true,
                            onVerQuem: () => mostrarQuemReagiu(context, ref, comentario: true, id: comentario.id),
                          ),
                        )
                      else
                        const Spacer(),
                      IconButton(
                        tooltip: 'Opções do comentário',
                        icon: Icon(Icones.maisOpcoes, size: 18, color: c.textoSecundario),
                        onPressed: () => _opcoes(context, ref),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampoComentario extends StatelessWidget {
  final TextEditingController controller;
  final bool enviando;
  final VoidCallback onEnviar;
  const _CampoComentario({required this.controller, required this.enviando, required this.onEnviar});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      decoration: BoxDecoration(color: c.fundo, border: Border(top: BorderSide(color: c.borda))),
      padding: const EdgeInsets.fromLTRB(Espaco.md, Espaco.xs, Espaco.xs, Espaco.xs),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Escreva um comentário', counterText: ''),
              ),
            ),
            const SizedBox(width: Espaco.xxs),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, v, __) => IconButton.filled(
                tooltip: 'Enviar comentário',
                onPressed: enviando || v.text.trim().isEmpty ? null : onEnviar,
                icon: const Icon(Icones.enviar, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
