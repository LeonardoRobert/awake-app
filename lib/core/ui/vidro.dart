import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Filtro do vidro: desfoque de 32 + saturacao de 190% (mesmo efeito
/// do `backdrop-filter: blur(32px) saturate(190%)` do prototipo v2).
final ui.ImageFilter filtroVidro = ui.ImageFilter.compose(
  outer: _saturacao(1.9),
  inner: ui.ImageFilter.blur(sigmaX: 32, sigmaY: 32, tileMode: TileMode.mirror),
);

ColorFilter _saturacao(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  return ColorFilter.matrix(<double>[
    r * (1 - s) + s, g * (1 - s), b * (1 - s), 0, 0, //
    r * (1 - s), g * (1 - s) + s, b * (1 - s), 0, 0, //
    r * (1 - s), g * (1 - s), b * (1 - s) + s, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}

/// Peca de vidro fosco arredondada (tab bar flutuante, sheets, pills
/// sobre foto). Da pra ver o conteudo passando por tras, desfocado.
///
/// [opacidade] sobe o fundo so onde a legibilidade pedir (ex: sheets
/// com formulario), sem voltar ao branco chapado.
class Vidro extends StatelessWidget {
  final Widget child;
  final BorderRadius raio;
  final EdgeInsetsGeometry? padding;
  final bool sombra;
  final double? opacidade;

  const Vidro({
    super.key,
    required this.child,
    this.raio = const BorderRadius.all(Radius.circular(Raio.card)),
    this.padding,
    this.sombra = true,
    this.opacidade,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final escuro = Theme.of(context).brightness == Brightness.dark;
    final fundo = opacidade == null ? c.vidroFundo : c.vidroFundo.withValues(alpha: opacidade);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: raio,
        boxShadow: sombra ? [BoxShadow(color: c.vidroSombra, blurRadius: 32, offset: const Offset(0, 8))] : null,
      ),
      child: ClipRRect(
        borderRadius: raio,
        child: BackdropFilter(
          filter: filtroVidro,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: fundo,
              borderRadius: raio,
              border: Border.all(color: c.vidroBorda),
              // Luz batendo no vidro: um pouco mais claro em cima.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(Paleta.branco.withValues(alpha: escuro ? 0.04 : 0.18), fundo),
                  fundo,
                ],
              ),
            ),
            child: Stack(
              children: [
                child,
                // Brilho interno no topo (volume de vidro).
                Positioned(
                  top: 0,
                  left: raio.topLeft.x * 0.7,
                  right: raio.topRight.x * 0.7,
                  child: IgnorePointer(child: Container(height: 1, color: c.vidroBrilho)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa de vidro reta (header que vira vidro ao rolar): so a borda de
/// baixo, sem sombra.
class FaixaVidro extends StatelessWidget {
  final bool visivel;
  const FaixaVidro({super.key, this.visivel = true});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return AnimatedOpacity(
      opacity: visivel ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: ClipRect(
        child: BackdropFilter(
          filter: filtroVidro,
          child: Container(
            decoration: BoxDecoration(
              color: c.vidroFundo,
              border: Border(bottom: BorderSide(color: c.vidroBorda)),
            ),
          ),
        ),
      ),
    );
  }
}
