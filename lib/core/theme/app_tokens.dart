import 'package:flutter/material.dart';

/// =========================================================
/// TOKENS DO DESIGN (redesign dez/2026)
///
/// Paleta do prototipo "Shallom App v2": branco, azul claro e azul
/// escuro, com fundo cinza-azulado no modo claro. A unica cor fora
/// disso e o vermelho do indicador "ao vivo" (codigo universal).
///
/// Componentes NUNCA usam hex solto -- sempre `context.cores.<token>`
/// (ver [AppCores]). Os valores de contraste abaixo foram calculados
/// (WCAG) e todos passam AA:
///   claro:  texto sobre #E6EBF1 14.7:1 · secundario #4E5B6E 5.8:1
///           (6.9:1 no branco, 6.2:1 sobre o vidro) · navy sobre azul
///           claro (chip) 7.9:1
///   escuro: off-white sobre #13233D 14:1 · azul claro 7:1
/// =========================================================
class Paleta {
  static const azulEscuro = Color(0xFF0C192E);
  static const azulClaro = Color(0xFF9BB0C7);
  static const branco = Color(0xFFFFFFFF);
  static const offWhite = Color(0xFFF7F2DD);

  // Modo claro do v2.
  static const fundoClaro = Color(0xFFE6EBF1);
  static const textoSecundarioClaro = Color(0xFF4E5B6E);

  // Camadas do modo escuro (o proprio azul escuro, um pouco mais claro).
  static const azulEscuroCamada1 = Color(0xFF13233D);
  static const azulEscuroCamada2 = Color(0xFF1A2C48);

  // Excecao permitida: indicador "ao vivo".
  static const aoVivoClaro = Color(0xFFB3261E);
  static const aoVivoEscuro = Color(0xFFE5484D);
}

/// Tokens semanticos de cor. Acesse com `context.cores`.
@immutable
class AppCores extends ThemeExtension<AppCores> {
  final Color fundo; // background
  final Color superficie; // surface (cards)
  final Color superficieElevada; // surface 2 (sheets, input, skeleton)
  final Color textoPrimario; // text-primary
  final Color textoSecundario; // text-secondary
  final Color destaque; // accent (botao primario, aba ativa)
  final Color sobreDestaque; // texto em cima do accent
  final Color destaqueSuave; // accent-soft (chip/tag/selecionado)
  final Color sobreDestaqueSuave; // texto em cima do accent-soft
  final Color chipNeutro; // chip nao selecionado
  final Color borda; // border (1px bem suave)
  final Color abaInativa;
  final Color aoVivo;
  final Color esqueleto; // skeleton loading
  /// Card de destaque da tela (ex: Versiculo do Dia) -- 1 por tela.
  final Color cartaoDestaque;
  final Color sobreCartaoDestaque;
  final Color sobreCartaoDestaqueSecundario;

  /// Vidro fosco (tab bar flutuante, header ao rolar, sheets, pills
  /// sobre foto): fundo translucido + blur 32 + saturacao 190%.
  final Color vidroFundo;
  final Color vidroBorda;
  final Color vidroBrilho; // brilho interno no topo
  final Color vidroSombra;

  const AppCores({
    required this.fundo,
    required this.superficie,
    required this.superficieElevada,
    required this.textoPrimario,
    required this.textoSecundario,
    required this.destaque,
    required this.sobreDestaque,
    required this.destaqueSuave,
    required this.sobreDestaqueSuave,
    required this.chipNeutro,
    required this.borda,
    required this.abaInativa,
    required this.aoVivo,
    required this.esqueleto,
    required this.cartaoDestaque,
    required this.sobreCartaoDestaque,
    required this.sobreCartaoDestaqueSecundario,
    required this.vidroFundo,
    required this.vidroBorda,
    required this.vidroBrilho,
    required this.vidroSombra,
  });

  static final claro = AppCores(
    fundo: Paleta.fundoClaro,
    superficie: Paleta.branco,
    superficieElevada: Paleta.branco,
    textoPrimario: Paleta.azulEscuro,
    textoSecundario: Paleta.textoSecundarioClaro,
    destaque: Paleta.azulEscuro,
    sobreDestaque: Paleta.branco,
    destaqueSuave: Paleta.azulClaro,
    sobreDestaqueSuave: Paleta.azulEscuro,
    chipNeutro: Paleta.azulEscuro.withValues(alpha: 0.06),
    borda: Paleta.azulEscuro.withValues(alpha: 0.10),
    abaInativa: Paleta.textoSecundarioClaro,
    aoVivo: Paleta.aoVivoClaro,
    esqueleto: Paleta.azulEscuro.withValues(alpha: 0.07),
    cartaoDestaque: Paleta.azulEscuro, // off-white 15.6:1 · azul claro 7.9:1
    sobreCartaoDestaque: Paleta.offWhite,
    sobreCartaoDestaqueSecundario: Paleta.azulClaro,
    vidroFundo: Paleta.branco.withValues(alpha: 0.42),
    vidroBorda: Paleta.branco.withValues(alpha: 0.55),
    vidroBrilho: Paleta.branco.withValues(alpha: 0.7),
    vidroSombra: Paleta.azulEscuro.withValues(alpha: 0.12),
  );

  static final escuro = AppCores(
    fundo: Paleta.azulEscuro,
    superficie: Paleta.azulEscuroCamada1,
    superficieElevada: Paleta.azulEscuroCamada2,
    textoPrimario: Paleta.offWhite,
    textoSecundario: Paleta.azulClaro,
    destaque: Paleta.azulClaro,
    sobreDestaque: Paleta.azulEscuro,
    destaqueSuave: Paleta.azulClaro.withValues(alpha: 0.16),
    sobreDestaqueSuave: Paleta.azulClaro,
    chipNeutro: Paleta.offWhite.withValues(alpha: 0.06),
    borda: Paleta.offWhite.withValues(alpha: 0.10),
    abaInativa: Paleta.azulClaro,
    aoVivo: Paleta.aoVivoEscuro,
    esqueleto: Paleta.offWhite.withValues(alpha: 0.07),
    cartaoDestaque: Paleta.azulEscuroCamada2, // off-white 12.5:1 · azul claro 6.3:1
    sobreCartaoDestaque: Paleta.offWhite,
    sobreCartaoDestaqueSecundario: Paleta.azulClaro,
    vidroFundo: Paleta.azulEscuroCamada1.withValues(alpha: 0.5),
    vidroBorda: Paleta.branco.withValues(alpha: 0.12),
    vidroBrilho: Paleta.branco.withValues(alpha: 0.08),
    vidroSombra: const Color(0x59000000), // preto 35%
  );

  @override
  AppCores copyWith() => this;

  @override
  AppCores lerp(ThemeExtension<AppCores>? other, double t) {
    if (other is! AppCores) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppCores(
      fundo: l(fundo, other.fundo),
      superficie: l(superficie, other.superficie),
      superficieElevada: l(superficieElevada, other.superficieElevada),
      textoPrimario: l(textoPrimario, other.textoPrimario),
      textoSecundario: l(textoSecundario, other.textoSecundario),
      destaque: l(destaque, other.destaque),
      sobreDestaque: l(sobreDestaque, other.sobreDestaque),
      destaqueSuave: l(destaqueSuave, other.destaqueSuave),
      sobreDestaqueSuave: l(sobreDestaqueSuave, other.sobreDestaqueSuave),
      chipNeutro: l(chipNeutro, other.chipNeutro),
      borda: l(borda, other.borda),
      abaInativa: l(abaInativa, other.abaInativa),
      aoVivo: l(aoVivo, other.aoVivo),
      esqueleto: l(esqueleto, other.esqueleto),
      cartaoDestaque: l(cartaoDestaque, other.cartaoDestaque),
      sobreCartaoDestaque: l(sobreCartaoDestaque, other.sobreCartaoDestaque),
      sobreCartaoDestaqueSecundario: l(sobreCartaoDestaqueSecundario, other.sobreCartaoDestaqueSecundario),
      vidroFundo: l(vidroFundo, other.vidroFundo),
      vidroBorda: l(vidroBorda, other.vidroBorda),
      vidroBrilho: l(vidroBrilho, other.vidroBrilho),
      vidroSombra: l(vidroSombra, other.vidroSombra),
    );
  }
}

/// Espacamento -- grid de 8px (4 so pra ajustes finos).
class Espaco {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Margem lateral padrao das telas.
  static const double tela = 20;
}

/// Raios de canto.
class Raio {
  static const double card = 20;
  static const double cardCompacto = 16;
  static const double botao = 12;
  static const double chip = 999; // pill
  static const double sheet = 24;
  static const double input = 12;

  static const BorderRadius cardBr = BorderRadius.all(Radius.circular(card));
  static const BorderRadius cardCompactoBr = BorderRadius.all(Radius.circular(cardCompacto));
  static const BorderRadius botaoBr = BorderRadius.all(Radius.circular(botao));
}

/// Area minima de toque (acessibilidade).
const double alvoToqueMinimo = 44;

const String fonteApp = 'ClearSans';

/// Fonte dos versiculos e citacoes biblicas (sempre em italico).
const String fonteVersiculo = 'InstrumentSerif';

/// Fonte de emoji do SISTEMA -- emoji e' sempre texto Unicode, nunca
/// imagem, pra cada aparelho mostrar o proprio desenho (iPhone, Android,
/// Xiaomi...). Use como fontFamilyFallback em textos com emoji.
const List<String> fontesEmojiSistema = [
  'Apple Color Emoji',
  'Segoe UI Emoji',
  'Noto Color Emoji',
];

extension AppCoresContext on BuildContext {
  AppCores get cores => Theme.of(this).extension<AppCores>()!;
  TextTheme get textos => Theme.of(this).textTheme;
}
