import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencia de aparencia. O padrao e' [automatico] (segue o sistema
/// do celular); a pessoa pode fixar Claro ou Escuro em Perfil >
/// Configuracoes > Aparencia.
enum PreferenciaTema { automatico, claro, escuro }

extension PreferenciaTemaLabel on PreferenciaTema {
  String get label {
    switch (this) {
      case PreferenciaTema.automatico:
        return 'Automático';
      case PreferenciaTema.claro:
        return 'Claro';
      case PreferenciaTema.escuro:
        return 'Escuro';
    }
  }

  String get descricao {
    switch (this) {
      case PreferenciaTema.automatico:
        return 'Acompanha o modo do seu celular.';
      case PreferenciaTema.claro:
        return 'Fundo claro o tempo todo.';
      case PreferenciaTema.escuro:
        return 'Fundo escuro o tempo todo.';
    }
  }

  ThemeMode get themeMode {
    switch (this) {
      case PreferenciaTema.automatico:
        return ThemeMode.system;
      case PreferenciaTema.claro:
        return ThemeMode.light;
      case PreferenciaTema.escuro:
        return ThemeMode.dark;
    }
  }
}

// Chave antiga (bool: escuro ou nao) -- mantida so pra migrar quem ja
// tinha escolhido um tema antes, sem resetar a preferencia de ninguem.
const _chaveTemaEscuroAntiga = 'tema_escuro';
const _chavePreferenciaTema = 'preferencia_tema';

/// Guarda a escolha no proprio aparelho (SharedPreferences).
class ThemeModeNotifier extends StateNotifier<PreferenciaTema> {
  ThemeModeNotifier() : super(PreferenciaTema.automatico) {
    _carregarPreferencia();
  }

  Future<void> _carregarPreferencia() async {
    final prefs = await SharedPreferences.getInstance();
    final salvo = prefs.getString(_chavePreferenciaTema);
    if (salvo != null) {
      // 'maisEscuro' (AMOLED, preto puro) deixou de existir no
      // redesign -- quem tinha escolhido vira Escuro.
      if (salvo == 'maisEscuro') {
        state = PreferenciaTema.escuro;
        return;
      }
      state = PreferenciaTema.values.firstWhere(
        (v) => v.name == salvo,
        orElse: () => PreferenciaTema.automatico,
      );
      return;
    }

    final escuroAntigo = prefs.getBool(_chaveTemaEscuroAntiga);
    if (escuroAntigo == true) state = PreferenciaTema.escuro;
  }

  Future<void> definir(PreferenciaTema preferencia) async {
    state = preferencia;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chavePreferenciaTema, preferencia.name);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, PreferenciaTema>(
  (ref) => ThemeModeNotifier(),
);
