import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../theme/app_tokens.dart';
import 'basicos.dart';

/// Avatar da pessoa logada no canto do header. Tocar abre o Perfil.
class AvatarCabecalho extends ConsumerWidget {
  const AvatarCabecalho({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(currentProfileProvider).value;
    return Semantics(
      button: true,
      label: 'Abrir perfil',
      child: InkResponse(
        onTap: () => context.push('/perfil'),
        radius: 24,
        child: SizedBox(
          width: alvoToqueMinimo,
          height: alvoToqueMinimo,
          child: Center(
            child: Avatar(nome: perfil?.nome ?? '', fotoUrl: perfil?.fotoUrl, tamanho: 34),
          ),
        ),
      ),
    );
  }
}

/// Estrutura padrao das telas: titulo grande alinhado a esquerda (estilo
/// iOS "large title") que encolhe ao rolar, avatar no canto (nas abas),
/// pull-to-refresh opcional e conteudo em slivers.
///
/// Comportamento iOS: o titulo grande (32px) rola junto com o conteudo;
/// quando ele some, o mesmo titulo aparece pequeno e centralizado na
/// barra fixa do topo, com uma linha bem suave embaixo.
class TelaTituloGrande extends StatefulWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;
  final List<Widget> acoes;
  final bool mostrarAvatar;
  final Widget? botaoFlutuante;
  final Widget? rodape;

  const TelaTituloGrande({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.slivers,
    this.onRefresh,
    this.acoes = const [],
    this.mostrarAvatar = true,
    this.botaoFlutuante,
    this.rodape,
  });

  @override
  State<TelaTituloGrande> createState() => _TelaTituloGrandeState();
}

class _TelaTituloGrandeState extends State<TelaTituloGrande> {
  bool _recolhido = false;

  bool _aoRolar(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final recolhido = n.metrics.pixels > 40;
    if (recolhido != _recolhido) setState(() => _recolhido = recolhido);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final podeVoltar = Navigator.of(context).canPop();

    Widget corpo = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: c.fundo,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          toolbarHeight: 52,
          centerTitle: true,
          automaticallyImplyLeading: podeVoltar,
          title: AnimatedOpacity(
            opacity: _recolhido ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: Text(widget.titulo, style: context.textos.titleMedium),
          ),
          shape: Border(
            bottom: BorderSide(color: _recolhido ? c.borda : Colors.transparent),
          ),
          actions: [
            ...widget.acoes,
            if (widget.mostrarAvatar) const AvatarCabecalho(),
            const SizedBox(width: Espaco.xs),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Espaco.tela, 0, Espaco.tela, Espaco.md),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(widget.titulo, style: context.textos.displaySmall),
                ),
                if (widget.subtitulo != null) ...[
                  const SizedBox(height: Espaco.xxs),
                  Text(
                    widget.subtitulo!,
                    style: context.textos.bodyLarge?.copyWith(color: c.textoSecundario),
                  ),
                ],
              ],
            ),
          ),
        ),
        ...widget.slivers,
        const SliverToBoxAdapter(child: SizedBox(height: Espaco.xxl)),
      ],
    );

    if (widget.onRefresh != null) {
      corpo = RefreshIndicator(
        onRefresh: widget.onRefresh!,
        color: c.textoPrimario,
        backgroundColor: c.superficie,
        edgeOffset: 52,
        child: corpo,
      );
    }

    return Scaffold(
      backgroundColor: c.fundo,
      floatingActionButton: widget.botaoFlutuante,
      bottomNavigationBar: widget.rodape,
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(onNotification: _aoRolar, child: corpo),
      ),
    );
  }
}

/// Padding lateral padrao pra conteudo dentro de um CustomScrollView.
class SliverTela extends StatelessWidget {
  final Widget sliver;
  final double topo;
  const SliverTela({super.key, required this.sliver, this.topo = 0});

  factory SliverTela.box(Widget child, {double topo = 0}) =>
      SliverTela(sliver: SliverToBoxAdapter(child: child), topo: topo);

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(Espaco.tela, topo, Espaco.tela, 0),
      sliver: sliver,
    );
  }
}

/// Abre um bottom sheet padrao (canto 24 no topo, alca de arrastar,
/// sobe junto com o teclado).
Future<T?> mostrarFolha<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool telaCheia = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final conteudo = Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: builder(ctx),
      );
      return telaCheia
          ? SizedBox(height: MediaQuery.of(ctx).size.height * 0.9, child: conteudo)
          : conteudo;
    },
  );
}

/// Conteudo padrao de um bottom sheet: titulo + corpo com respiro.
class ConteudoFolha extends StatelessWidget {
  final String? titulo;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  const ConteudoFolha({
    super.key,
    this.titulo,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(Espaco.tela, 0, Espaco.tela, Espaco.lg),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (titulo != null) ...[
            Text(titulo!, style: context.textos.titleLarge),
            const SizedBox(height: Espaco.md),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// Snackbar curta padrao.
void avisar(BuildContext context, String mensagem) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensagem)));
}
