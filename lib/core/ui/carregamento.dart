import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Bloco de skeleton (no lugar de spinner). Pulsa de leve; respeita a
/// opcao de reduzir movimento do sistema.
class Esqueleto extends StatefulWidget {
  final double? largura;
  final double altura;
  final double raio;
  const Esqueleto({super.key, this.largura, this.altura = 14, this.raio = 8});

  const Esqueleto.cartao({super.key, this.largura, this.altura = 120}) : raio = Raio.card;

  @override
  State<Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<Esqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caixa = Container(
      width: widget.largura,
      height: widget.altura,
      decoration: BoxDecoration(
        color: context.cores.esqueleto,
        borderRadius: BorderRadius.circular(widget.raio),
      ),
    );
    if (MediaQuery.of(context).disableAnimations) return caixa;
    return FadeTransition(opacity: Tween(begin: 0.55, end: 1.0).animate(_ctrl), child: caixa);
  }
}

/// Esqueleto de uma linha de lista (titulo + subtitulo).
class EsqueletoLinha extends StatelessWidget {
  final bool comMiniatura;
  const EsqueletoLinha({super.key, this.comMiniatura = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
      child: Row(
        children: [
          if (comMiniatura) ...[
            const Esqueleto(largura: 112, altura: 64, raio: 12),
            const SizedBox(width: Espaco.sm),
          ],
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Esqueleto(largura: 72, altura: 10),
                SizedBox(height: Espaco.xs),
                Esqueleto(altura: 14),
                SizedBox(height: 6),
                Esqueleto(largura: 140, altura: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista de esqueletos (estado de carregando de uma lista).
class EsqueletoLista extends StatelessWidget {
  final int itens;
  final bool comMiniatura;
  const EsqueletoLista({super.key, this.itens = 4, this.comMiniatura = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: Column(
        children: List.generate(itens, (_) => EsqueletoLinha(comMiniatura: comMiniatura)),
      ),
    );
  }
}
