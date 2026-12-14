import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';
import 'icones.dart';

/// Simbolo da pomba da Shallom. O PNG e' uma silhueta, entao e'
/// tingido pelo codigo: azul escuro sobre fundo claro, off-white sobre
/// fundo escuro (segue o tema automaticamente, ou force com [cor]).
class LogoPomba extends StatelessWidget {
  final double tamanho;
  final Color? cor;
  const LogoPomba({super.key, this.tamanho = 32, this.cor});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/shallom_pomba_branca.png',
      width: tamanho,
      height: tamanho,
      color: cor ?? context.cores.textoPrimario,
      colorBlendMode: BlendMode.srcIn,
      semanticLabel: 'Shallom',
    );
  }
}

/// Avatar redondo: foto da pessoa ou a inicial do nome.
class Avatar extends StatelessWidget {
  final String? fotoUrl;
  final String nome;
  final double tamanho;
  const Avatar({super.key, required this.nome, this.fotoUrl, this.tamanho = 40});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final inicial = nome.trim().isNotEmpty ? nome.trim()[0].toUpperCase() : '?';
    final fallback = Center(
      child: Text(
        inicial,
        style: TextStyle(
          fontFamily: fonteApp,
          fontWeight: FontWeight.w700,
          fontSize: tamanho * 0.42,
          color: c.sobreDestaqueSuave,
        ),
      ),
    );
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(color: c.destaqueSuave, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: fotoUrl == null
          ? fallback
          : Image.network(
              fotoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

/// Card padrao: superficie branca (claro) / camada (escuro), canto 20,
/// sem sombra e sem borda. Se tiver [onTap], ganha feedback de toque.
class Cartao extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? cor;
  final BorderRadius raio;
  final String? rotuloSemantico;

  const Cartao({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Espaco.md),
    this.onTap,
    this.onLongPress,
    this.cor,
    this.raio = Raio.cardBr,
    this.rotuloSemantico,
  });

  const Cartao.compacto({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: Espaco.md, vertical: Espaco.sm),
    this.onTap,
    this.onLongPress,
    this.cor,
    this.rotuloSemantico,
  }) : raio = Raio.cardCompactoBr;

  @override
  Widget build(BuildContext context) {
    final conteudo = Padding(padding: padding, child: child);
    return Semantics(
      label: rotuloSemantico,
      button: onTap != null,
      child: Material(
        color: cor ?? context.cores.superficie,
        borderRadius: raio,
        clipBehavior: Clip.antiAlias,
        child: onTap == null && onLongPress == null
            ? conteudo
            : InkWell(onTap: onTap, onLongPress: onLongPress, child: conteudo),
      ),
    );
  }
}

/// Etiqueta pequena (ministerio, categoria). Azul claro + texto azul
/// escuro no modo claro; azul claro em baixa opacidade no escuro.
class Tag extends StatelessWidget {
  final String texto;
  final bool neutra;
  const Tag(this.texto, {super.key, this.neutra = false});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: neutra ? c.chipNeutro : c.destaqueSuave,
        borderRadius: BorderRadius.circular(Raio.chip),
      ),
      child: Text(
        texto,
        style: context.textos.labelSmall?.copyWith(
          color: neutra ? c.textoSecundario : c.sobreDestaqueSuave,
        ),
      ),
    );
  }
}

/// Chip de filtro (selecionavel), com area de toque de 44px.
class ChipFiltro extends StatelessWidget {
  final String rotulo;
  final bool selecionado;
  final VoidCallback onTap;
  const ChipFiltro({super.key, required this.rotulo, required this.selecionado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Semantics(
      selected: selecionado,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Raio.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: alvoToqueMinimo),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selecionado ? c.destaqueSuave : c.chipNeutro,
                borderRadius: BorderRadius.circular(Raio.chip),
              ),
              child: Text(
                rotulo,
                style: context.textos.labelMedium?.copyWith(
                  color: selecionado ? c.sobreDestaqueSuave : c.textoPrimario,
                  fontWeight: selecionado ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa horizontal rolavel de chips de filtro.
class BarraChips<T> extends StatelessWidget {
  final List<(T, String)> opcoes;
  final T selecionado;
  final ValueChanged<T> onSelecionar;
  final EdgeInsetsGeometry padding;

  const BarraChips({
    super.key,
    required this.opcoes,
    required this.selecionado,
    required this.onSelecionar,
    this.padding = const EdgeInsets.symmetric(horizontal: Espaco.tela),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final (valor, rotulo) in opcoes) ...[
            ChipFiltro(
              rotulo: rotulo,
              selecionado: valor == selecionado,
              onTap: () => onSelecionar(valor),
            ),
            const SizedBox(width: Espaco.xs),
          ],
        ],
      ),
    );
  }
}

/// Titulo de secao ("Hoje na Shallom") com acao opcional a direita.
class TituloSecao extends StatelessWidget {
  final String titulo;
  final String? acao;
  final VoidCallback? onAcao;
  const TituloSecao(this.titulo, {super.key, this.acao, this.onAcao});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Espaco.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(titulo, style: context.textos.titleMedium),
            ),
          ),
          if (acao != null)
            TextButton(
              onPressed: onAcao,
              style: TextButton.styleFrom(
                foregroundColor: context.cores.textoSecundario,
                padding: const EdgeInsets.symmetric(horizontal: Espaco.xs),
              ),
              child: Text(acao!),
            ),
        ],
      ),
    );
  }
}

/// Item de lista (menus do Perfil, Servir, Configuracoes). Altura
/// minima confortavel e chevron discreto.
class ItemLista extends StatelessWidget {
  final IconData? icone;
  final String titulo;
  final String? subtitulo;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destrutivo;
  final bool mostrarSeta;

  const ItemLista({
    super.key,
    this.icone,
    required this.titulo,
    this.subtitulo,
    this.trailing,
    this.onTap,
    this.destrutivo = false,
    this.mostrarSeta = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final cor = destrutivo ? c.aoVivo : c.textoPrimario;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaco.md, vertical: Espaco.sm),
          child: Row(
            children: [
              if (icone != null) ...[
                Icon(icone, size: 22, color: cor),
                const SizedBox(width: Espaco.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(titulo, style: context.textos.bodyLarge?.copyWith(color: cor)),
                    if (subtitulo != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitulo!, style: context.textos.bodySmall),
                    ],
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null && mostrarSeta && !destrutivo)
                Icon(Icones.avancar, size: 18, color: c.textoSecundario),
            ],
          ),
        ),
      ),
    );
  }
}

/// Agrupa itens de lista num unico card (estilo "grupo de ajustes" do
/// iOS), separados por um divisor bem suave -- evita card dentro de
/// card.
class GrupoLista extends StatelessWidget {
  final String? titulo;
  final List<Widget> itens;
  const GrupoLista({super.key, this.titulo, required this.itens});

  @override
  Widget build(BuildContext context) {
    final visiveis = itens.where((w) => w is! SizedBox).toList();
    if (visiveis.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titulo != null)
          Padding(
            padding: const EdgeInsets.only(left: Espaco.xxs, bottom: Espaco.xs),
            child: Text(
              titulo!.toUpperCase(),
              style: context.textos.labelSmall?.copyWith(
                color: context.cores.textoSecundario,
                letterSpacing: 0.8,
              ),
            ),
          ),
        Material(
          color: context.cores.superficie,
          borderRadius: Raio.cardCompactoBr,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < visiveis.length; i++) ...[
                visiveis[i],
                if (i < visiveis.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(left: Espaco.md),
                    child: Divider(height: 1, color: context.cores.borda),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Estado vazio: texto simples, sem ilustracao.
class EstadoVazio extends StatelessWidget {
  final String titulo;
  final String? mensagem;
  final String? rotuloAcao;
  final VoidCallback? onAcao;
  const EstadoVazio({super.key, required this.titulo, this.mensagem, this.rotuloAcao, this.onAcao});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Espaco.lg, vertical: Espaco.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo, style: context.textos.titleMedium, textAlign: TextAlign.center),
          if (mensagem != null) ...[
            const SizedBox(height: Espaco.xs),
            Text(
              mensagem!,
              style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
              textAlign: TextAlign.center,
            ),
          ],
          if (rotuloAcao != null) ...[
            const SizedBox(height: Espaco.md),
            OutlinedButton(onPressed: onAcao, child: Text(rotuloAcao!)),
          ],
        ],
      ),
    );
  }
}

/// Mensagem de erro com botao de tentar de novo.
class EstadoErro extends StatelessWidget {
  final String mensagem;
  final VoidCallback? onTentarDeNovo;
  const EstadoErro({super.key, required this.mensagem, this.onTentarDeNovo});

  @override
  Widget build(BuildContext context) {
    return EstadoVazio(
      titulo: 'Não foi possível carregar',
      mensagem: mensagem,
      rotuloAcao: onTentarDeNovo != null ? 'Tentar de novo' : null,
      onAcao: onTentarDeNovo,
    );
  }
}

/// Indicador "Ao vivo" com o ponto pulsando (unico uso do vermelho).
class IndicadorAoVivo extends StatefulWidget {
  final bool comTexto;
  const IndicadorAoVivo({super.key, this.comTexto = true});

  @override
  State<IndicadorAoVivo> createState() => _IndicadorAoVivoState();
}

class _IndicadorAoVivoState extends State<IndicadorAoVivo> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cor = context.cores.aoVivo;
    final reduzirMovimento = MediaQuery.of(context).disableAnimations;
    final ponto = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
    );
    return Semantics(
      label: 'Ao vivo',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          reduzirMovimento
              ? ponto
              : FadeTransition(
                  opacity: Tween(begin: 0.35, end: 1.0).animate(_ctrl),
                  child: ponto,
                ),
          if (widget.comTexto) ...[
            const SizedBox(width: 6),
            ExcludeSemantics(
              child: Text(
                'AO VIVO',
                style: context.textos.labelSmall?.copyWith(
                  color: cor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
