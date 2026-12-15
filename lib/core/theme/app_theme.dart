import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'app_tokens.dart';
import '../ui/icones.dart';

export 'app_tokens.dart';

/// ---------------------------------------------------------------
/// COMPATIBILIDADE: a identidade Awake (amarelo) acabou no redesign de
/// dez/2026 -- o app inteiro usa a paleta unica de [Paleta]. Estas duas
/// classes ficam so pra telas antigas (Escala, Metas, Dashboard...)
/// continuarem compilando enquanto nao sao redesenhadas: cada nome
/// antigo agora aponta pra cor equivalente da paleta nova.
/// Codigo NOVO deve usar `context.cores` (tokens semanticos).
/// ---------------------------------------------------------------
class AwakeColors {
  static const offWhite = Paleta.offWhite;
  static const yellow = Paleta.azulClaro;
  static const lightBlueGrey = Color(0x739BB0C7); // azul claro 45%
  static const navy = Paleta.azulEscuro;
  static const black = Paleta.azulEscuro;
  static const darkSurface = Paleta.azulEscuroCamada1;
  static const darkBackground = Paleta.azulEscuro;
  static const amoledSurface = Paleta.azulEscuroCamada1;
  static const amoledBackground = Paleta.azulEscuro;
}

class ShallomColors {
  static const azul = Paleta.azulClaro;
  static const creme = Paleta.offWhite;
  static const dourado = Paleta.azulClaro;
}

/// Tema do app (claro e escuro), montado 100% a partir dos tokens de
/// [AppCores], [Espaco] e [Raio].
class AppTheme {
  static ThemeData? _claro;
  static ThemeData? _escuro;

  static ThemeData light() => _claro ??= _construir(AppCores.claro, Brightness.light);
  static ThemeData dark() => _escuro ??= _construir(AppCores.escuro, Brightness.dark);

  static TextTheme _textos(Color cor, Color corSecundaria) {
    TextStyle s(double size, FontWeight w, {double? altura, double espacamento = 0, Color? c}) =>
        TextStyle(
          fontFamily: fonteApp,
          fontFamilyFallback: fontesEmojiSistema,
          fontSize: size,
          fontWeight: w,
          height: altura,
          letterSpacing: espacamento,
          color: c ?? cor,
        );

    return TextTheme(
      // Large title (estilo iOS) dos headers das abas.
      displaySmall: s(32, FontWeight.w700, altura: 1.15, espacamento: -0.4),
      headlineMedium: s(28, FontWeight.w700, altura: 1.2, espacamento: -0.3),
      headlineSmall: s(22, FontWeight.w700, altura: 1.25, espacamento: -0.2),
      titleLarge: s(19, FontWeight.w700, altura: 1.3),
      titleMedium: s(16, FontWeight.w700, altura: 1.35),
      titleSmall: s(15, FontWeight.w500, altura: 1.35),
      bodyLarge: s(16, FontWeight.w400, altura: 1.5),
      bodyMedium: s(15, FontWeight.w400, altura: 1.45),
      bodySmall: s(13, FontWeight.w400, altura: 1.4, c: corSecundaria),
      labelLarge: s(15, FontWeight.w700),
      labelMedium: s(13, FontWeight.w500),
      labelSmall: s(12, FontWeight.w500, espacamento: 0.2),
    );
  }

  static ThemeData _construir(AppCores c, Brightness brilho) {
    final textos = _textos(c.textoPrimario, c.textoSecundario);
    final escuro = brilho == Brightness.dark;

    final esquema = ColorScheme(
      brightness: brilho,
      primary: c.destaque,
      onPrimary: c.sobreDestaque,
      secondary: c.destaqueSuave,
      onSecondary: c.sobreDestaqueSuave,
      secondaryContainer: c.destaqueSuave,
      onSecondaryContainer: c.sobreDestaqueSuave,
      tertiary: c.destaque,
      onTertiary: c.sobreDestaque,
      error: c.aoVivo,
      onError: Paleta.branco,
      surface: c.superficie,
      onSurface: c.textoPrimario,
      onSurfaceVariant: c.textoSecundario,
      surfaceContainerLowest: c.superficie,
      surfaceContainerLow: c.superficie,
      surfaceContainer: c.superficieElevada,
      surfaceContainerHigh: c.superficieElevada,
      surfaceContainerHighest: c.chipNeutro,
      outline: c.borda,
      outlineVariant: c.borda,
      shadow: Colors.transparent,
      scrim: Paleta.azulEscuro.withValues(alpha: 0.4),
      inverseSurface: escuro ? Paleta.offWhite : Paleta.azulEscuro,
      onInverseSurface: escuro ? Paleta.azulEscuro : Paleta.offWhite,
      inversePrimary: c.destaqueSuave,
      surfaceTint: Colors.transparent,
    );

    final formaBotao = RoundedRectangleBorder(borderRadius: Raio.botaoBr);
    const paddingBotao = EdgeInsets.symmetric(horizontal: Espaco.lg, vertical: Espaco.sm);
    const tamanhoBotao = Size(alvoToqueMinimo, 48);

    final bordaInput = OutlineInputBorder(
      borderRadius: BorderRadius.circular(Raio.input),
      borderSide: BorderSide(color: c.borda),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brilho,
      colorScheme: esquema,
      fontFamily: fonteApp,
      textTheme: textos,
      scaffoldBackgroundColor: c.fundo,
      canvasColor: c.fundo,
      splashFactory: InkSparkle.splashFactory,
      splashColor: c.textoPrimario.withValues(alpha: 0.06),
      highlightColor: c.textoPrimario.withValues(alpha: 0.04),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      extensions: [c],
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: c.fundo,
        foregroundColor: c.textoPrimario,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textos.titleMedium,
        iconTheme: IconThemeData(color: c.textoPrimario, size: 24),
      ),
      iconTheme: IconThemeData(color: c.textoPrimario, size: 22),
      // Seta de voltar (e o X de fechar) automaticas das telas internas
      // no mesmo estilo de linha dos outros icones.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(Icones.voltar),
        closeButtonIconBuilder: (_) => const Icon(Icones.fechar),
      ),
      dividerTheme: DividerThemeData(color: c.borda, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: c.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: Raio.cardBr),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.destaque,
          foregroundColor: c.sobreDestaque,
          disabledBackgroundColor: c.chipNeutro,
          disabledForegroundColor: c.textoSecundario,
          textStyle: textos.labelLarge,
          padding: paddingBotao,
          minimumSize: tamanhoBotao,
          shape: formaBotao,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.destaque,
          foregroundColor: c.sobreDestaque,
          textStyle: textos.labelLarge,
          padding: paddingBotao,
          minimumSize: tamanhoBotao,
          shape: formaBotao,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textoPrimario,
          side: BorderSide(color: c.borda),
          textStyle: textos.labelLarge,
          padding: paddingBotao,
          minimumSize: tamanhoBotao,
          shape: formaBotao,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.textoPrimario,
          textStyle: textos.labelLarge,
          minimumSize: const Size(alvoToqueMinimo, alvoToqueMinimo),
          shape: formaBotao,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.textoPrimario,
          minimumSize: const Size(alvoToqueMinimo, alvoToqueMinimo),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.destaque,
        foregroundColor: c.sobreDestaque,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: const StadiumBorder(),
        extendedTextStyle: textos.labelLarge,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.chipNeutro,
        selectedColor: c.destaqueSuave,
        labelStyle: textos.labelMedium,
        secondaryLabelStyle: textos.labelMedium?.copyWith(color: c.sobreDestaqueSuave),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: Espaco.xs, vertical: Espaco.xxs),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.chipNeutro,
          foregroundColor: c.textoSecundario,
          selectedBackgroundColor: escuro ? c.superficieElevada : c.superficie,
          selectedForegroundColor: c.textoPrimario,
          side: BorderSide.none,
          textStyle: textos.labelMedium,
          shape: formaBotao,
          minimumSize: const Size(0, alvoToqueMinimo),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.superficie,
        hintStyle: textos.bodyMedium?.copyWith(color: c.textoSecundario),
        labelStyle: textos.bodyMedium?.copyWith(color: c.textoSecundario),
        floatingLabelStyle: textos.bodySmall?.copyWith(color: c.textoPrimario),
        contentPadding: const EdgeInsets.symmetric(horizontal: Espaco.md, vertical: 14),
        border: bordaInput,
        enabledBorder: bordaInput,
        focusedBorder: bordaInput.copyWith(
          borderSide: BorderSide(color: c.textoPrimario, width: 1.5),
        ),
        errorBorder: bordaInput.copyWith(borderSide: BorderSide(color: c.aoVivo)),
        focusedErrorBorder: bordaInput.copyWith(borderSide: BorderSide(color: c.aoVivo, width: 1.5)),
        prefixIconColor: c.textoSecundario,
        suffixIconColor: c.textoSecundario,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.superficieElevada,
        modalBackgroundColor: c.superficieElevada,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: c.textoSecundario.withValues(alpha: 0.4),
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Raio.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.superficieElevada,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textos.titleLarge,
        contentTextStyle: textos.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Raio.sheet)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.superficieElevada,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        textStyle: textos.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Raio.cardCompacto),
          side: BorderSide(color: c.borda),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: escuro ? Paleta.offWhite : Paleta.azulEscuro,
        contentTextStyle: textos.bodyMedium?.copyWith(
          color: escuro ? Paleta.azulEscuro : Paleta.offWhite,
        ),
        actionTextColor: escuro ? Paleta.azulEscuro : Paleta.azulClaro,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: Raio.botaoBr),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textoPrimario,
        textColor: c.textoPrimario,
        titleTextStyle: textos.bodyLarge,
        subtitleTextStyle: textos.bodySmall,
        minVerticalPadding: Espaco.sm,
        contentPadding: const EdgeInsets.symmetric(horizontal: Espaco.md),
        shape: const RoundedRectangleBorder(borderRadius: Raio.cardCompactoBr),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.sobreDestaque : c.textoSecundario),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.destaque : c.chipNeutro),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.transparent : c.borda),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.destaque : c.textoSecundario),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.destaque : Colors.transparent),
        checkColor: WidgetStatePropertyAll(c.sobreDestaque),
        side: BorderSide(color: c.textoSecundario, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.destaque,
        linearTrackColor: c.chipNeutro,
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.textoPrimario,
        unselectedLabelColor: c.textoSecundario,
        labelStyle: textos.labelLarge,
        unselectedLabelStyle: textos.labelLarge?.copyWith(fontWeight: FontWeight.w500),
        indicatorColor: c.textoPrimario,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: c.borda,
      ),
      // Telas antigas que ainda usam NavigationBar do Material.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.superficie,
        indicatorColor: c.destaqueSuave,
        elevation: 0,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.superficieElevada,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.superficieElevada,
        headerForegroundColor: c.textoPrimario,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Raio.sheet)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: c.superficieElevada,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Raio.sheet)),
      ),
    );
  }
}
