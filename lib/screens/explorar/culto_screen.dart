import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/culto_model.dart';
import '../../models/video_youtube_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/explorar_provider.dart';
import '../../providers/inicio_provider.dart';
import '../../widgets/player_youtube.dart';
import 'culto_comum.dart';

/// Culto: video no topo (fixo) e, embaixo, as abas "Sobre" e "Minhas
/// anotacoes".
class CultoScreen extends ConsumerWidget {
  final String videoId;
  final VideoYoutube? video; // mantido por compatibilidade (rota antiga)
  final bool abrirAnotacoes;
  const CultoScreen({super.key, required this.videoId, this.video, this.abrirAnotacoes = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cultoAsync = ref.watch(cultoPorIdProvider(videoId));
    final culto = cultoAsync.valueOrNull;
    final salvos = (ref.watch(itensSalvosProvider('culto')).valueOrNull ?? const []).map((s) => s.chave).toSet();
    final salvo = salvos.contains(videoId);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (culto != null) ...[
            IconButton(
              tooltip: salvo ? 'Remover dos salvos' : 'Salvar culto',
              icon: Icon(salvo ? Icones.salvo : Icones.salvar),
              onPressed: () => alternarCultoSalvo(ref, context, culto, salvo),
            ),
            IconButton(
              tooltip: 'Compartilhar',
              icon: const Icon(Icones.compartilhar),
              onPressed: () => Share.share('${culto.titulo}\n${culto.video.url}'),
            ),
          ],
          const SizedBox(width: Espaco.xxs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // O player so precisa do id: comeca a carregar na hora,
            // enquanto o resto das informacoes chega.
            PlayerYoutube(videoId: videoId),
            Expanded(
              child: cultoAsync.when(
                loading: () => const Padding(padding: EdgeInsets.all(Espaco.tela), child: EsqueletoLista(itens: 2)),
                error: (e, _) => EstadoErro(
                  mensagem: mensagemDeErroAmigavel(e),
                  onTentarDeNovo: () => ref.invalidate(cultoPorIdProvider(videoId)),
                ),
                data: (c) => c == null
                    ? const EstadoVazio(titulo: 'Culto não encontrado', mensagem: 'O vídeo pode ter sido removido.')
                    : _Conteudo(culto: c, abrirAnotacoes: abrirAnotacoes),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Conteudo extends StatelessWidget {
  final Culto culto;
  final bool abrirAnotacoes;
  const _Conteudo({required this.culto, required this.abrirAnotacoes});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: abrirAnotacoes ? 1 : 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.md, Espaco.tela, Espaco.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (culto.aoVivo) ...[const IndicadorAoVivo(), const SizedBox(width: Espaco.xs)],
                    Tag(culto.categoria),
                  ],
                ),
                const SizedBox(height: Espaco.xs),
                Text(culto.titulo, style: context.textos.headlineSmall, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: EdgeInsets.symmetric(horizontal: Espaco.xs),
            tabs: [Tab(text: 'Sobre'), Tab(text: 'Minhas anotações')],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _AbaSobre(culto: culto),
                _AbaAnotacoes(culto: culto),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Sobre
// ---------------------------------------------------------------------
class _AbaSobre extends ConsumerWidget {
  final Culto culto;
  const _AbaSobre({required this.culto});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ehAdmin = ref.watch(currentProfileProvider).valueOrNull?.isAdmin ?? false;
    final material = ref.watch(materialDoCultoProvider(culto.id)).valueOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.md, Espaco.tela, Espaco.xxl),
      children: [
        GrupoLista(itens: [
          ItemLista(icone: Icones.horario, titulo: dataLongaCulto(culto.data)),
          if (culto.pregador != null) ItemLista(icone: Icones.pessoa, titulo: culto.pregador!, subtitulo: 'Pregador'),
          if (culto.passagem != null) ItemLista(icone: Icones.biblia, titulo: culto.passagem!, subtitulo: 'Passagem'),
        ]),
        if (material != null) ...[
          const SizedBox(height: Espaco.md),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(material), mode: LaunchMode.externalApplication),
            icon: const Icon(Icones.material, size: 18),
            label: const Text('Material da mensagem'),
          ),
        ],
        const SizedBox(height: Espaco.xs),
        TextButton.icon(
          onPressed: () => launchUrl(Uri.parse(culto.video.url), mode: LaunchMode.externalApplication),
          icon: const Icon(Icones.linkExterno, size: 18),
          label: const Text('Abrir no YouTube'),
        ),
        if (ehAdmin) ...[
          const SizedBox(height: Espaco.lg),
          GrupoLista(titulo: 'Administração', itens: [
            ItemLista(
              icone: Icones.editar,
              titulo: 'Editar informações',
              subtitulo: 'Pregador, passagem e categoria',
              onTap: () => mostrarFolha(context, builder: (_) => _FolhaEditarInfo(culto: culto)),
            ),
          ]),
        ],
      ],
    );
  }
}

class _FolhaEditarInfo extends ConsumerStatefulWidget {
  final Culto culto;
  const _FolhaEditarInfo({required this.culto});

  @override
  ConsumerState<_FolhaEditarInfo> createState() => _FolhaEditarInfoState();
}

class _FolhaEditarInfoState extends ConsumerState<_FolhaEditarInfo> {
  late final _pregador = TextEditingController(text: widget.culto.pregador);
  late final _passagem = TextEditingController(text: widget.culto.passagem);
  late String _categoria = widget.culto.categoria;
  bool _salvando = false;

  @override
  void dispose() {
    _pregador.dispose();
    _passagem.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(cultosServiceProvider).salvarInfo(
            videoId: widget.culto.id,
            pregador: _pregador.text,
            passagem: _passagem.text,
            categoria: _categoria,
          );
      ref.invalidate(cultosProvider);
      ref.invalidate(cultoPorIdProvider(widget.culto.id));
      if (mounted) {
        Navigator.of(context).pop();
        avisar(context, 'Informações do culto atualizadas.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConteudoFolha(
      titulo: 'Informações do culto',
      children: [
        TextField(
          controller: _pregador,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Pregador'),
        ),
        const SizedBox(height: Espaco.sm),
        TextField(
          controller: _passagem,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Passagem', hintText: 'Ex.: Tiago 1:2-4'),
        ),
        const SizedBox(height: Espaco.md),
        Text('Categoria', style: context.textos.labelMedium?.copyWith(color: context.cores.textoSecundario)),
        const SizedBox(height: Espaco.xs),
        Wrap(
          spacing: Espaco.xs,
          runSpacing: Espaco.xs,
          children: [
            for (final cat in categoriasCulto)
              ChoiceChip(
                label: Text(cat),
                selected: _categoria == cat,
                onSelected: (_) => setState(() => _categoria = cat),
              ),
          ],
        ),
        const SizedBox(height: Espaco.lg),
        FilledButton(onPressed: _salvando ? null : _salvar, child: Text(_salvando ? 'Salvando…' : 'Salvar')),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Minhas anotacoes
// ---------------------------------------------------------------------
class _AbaAnotacoes extends ConsumerWidget {
  final Culto culto;
  const _AbaAnotacoes({required this.culto});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anotacoesAsync = ref.watch(anotacoesDoCultoProvider(culto.id));

    return Column(
      children: [
        Expanded(
          child: anotacoesAsync.when(
            loading: () => const Padding(padding: EdgeInsets.all(Espaco.tela), child: EsqueletoLista(itens: 2)),
            error: (e, _) => EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(anotacoesDoCultoProvider(culto.id)),
            ),
            data: (anotacoes) => anotacoes.isEmpty
                ? const SingleChildScrollView(
                    child: EstadoVazio(
                      titulo: 'Nenhuma anotação ainda',
                      mensagem: 'Anote o que tocou você durante ou depois do culto. Só você vê suas anotações.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.md, Espaco.tela, Espaco.md),
                    itemCount: anotacoes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                    itemBuilder: (_, i) => CartaoAnotacao(
                      anotacao: anotacoes[i],
                      onTap: () => abrirFolhaAnotacao(context, culto: culto, existente: anotacoes[i]),
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.xs, Espaco.tela, Espaco.md),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => abrirFolhaAnotacao(context, culto: culto),
              icon: const Icon(Icones.anotacoes, size: 20),
              label: const Text('Nova anotação'),
            ),
          ),
        ),
      ],
    );
  }
}
