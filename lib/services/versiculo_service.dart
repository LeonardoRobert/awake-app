import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_service.dart';

class Versiculo {
  final String texto;
  final String referencia; // ex: "Tiago 1:2-4"
  final String versao; // ex: "NVI"
  final DateTime data;

  const Versiculo({
    required this.texto,
    required this.referencia,
    required this.versao,
    required this.data,
  });

  /// Chave estavel pra salvar/dessalvar (itens_salvos.chave).
  String get chave => '$referencia|$versao';

  Map<String, dynamic> toMap() => {
        'texto': texto,
        'referencia': referencia,
        'versao': versao,
        'data': data.toIso8601String(),
      };

  factory Versiculo.fromMap(Map<String, dynamic> m) => Versiculo(
        texto: m['texto'] as String,
        referencia: m['referencia'] as String,
        versao: m['versao'] as String? ?? 'NVI',
        data: DateTime.tryParse(m['data'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Versiculo do Dia em NVI (Nova Versao Internacional), vindo do
/// "verse of the day" publico do Bible Gateway (nao precisa de chave).
///
/// - App (Android/iOS): chama o Bible Gateway direto.
/// - Web: o Bible Gateway nao libera CORS pro navegador, entao passa
///   pela Edge Function `versiculo-do-dia` (supabase/functions/), que
///   faz a mesma chamada do lado do servidor.
///
/// O resultado fica guardado no aparelho ate o dia virar -- abre
/// instantaneo nas proximas vezes e nao depende de rede.
class VersiculoService {
  static const _chaveCache = 'versiculo_do_dia_cache';
  static const _urlBibleGateway =
      'https://www.biblegateway.com/votd/get/?format=json&version=NVI-PT';

  Future<Versiculo> buscarDoDia() async {
    final hoje = DateTime.now();
    final prefs = await SharedPreferences.getInstance();

    final cache = prefs.getString(_chaveCache);
    if (cache != null) {
      try {
        final v = Versiculo.fromMap(jsonDecode(cache) as Map<String, dynamic>);
        if (_mesmoDia(v.data, hoje)) return v;
      } catch (_) {/* cache corrompido: busca de novo */}
    }

    final versiculo = kIsWeb ? await _viaEdgeFunction() : await _direto();
    await prefs.setString(_chaveCache, jsonEncode(versiculo.toMap()));
    return versiculo;
  }

  Future<Versiculo> _direto() async {
    final resposta = await http.get(Uri.parse(_urlBibleGateway));
    if (resposta.statusCode != 200) {
      throw Exception('Não foi possível carregar o versículo do dia.');
    }
    final votd = (jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, dynamic>)['votd']
        as Map<String, dynamic>;
    return Versiculo(
      texto: _limpar(votd['rawtext'] as String? ?? votd['text'] as String? ?? ''),
      referencia: _limpar(votd['display_ref'] as String? ?? ''),
      versao: 'NVI',
      data: DateTime.now(),
    );
  }

  Future<Versiculo> _viaEdgeFunction() async {
    final resposta = await SupabaseService.client.functions.invoke('versiculo-do-dia');
    final dados = resposta.data as Map<String, dynamic>;
    return Versiculo(
      texto: dados['texto'] as String,
      referencia: dados['referencia'] as String,
      versao: dados['versao'] as String? ?? 'NVI',
      data: DateTime.now(),
    );
  }

  static bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Tira aspas tipograficas das pontas e decodifica as entidades HTML
  /// mais comuns que o Bible Gateway as vezes manda.
  static String _limpar(String s) {
    var t = s
        .replaceAll('&ldquo;', '')
        .replaceAll('&rdquo;', '')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)))
        .trim();
    t = t.replaceAll(RegExp(r'^[“"]+|[”"]+$'), '').trim();
    return t;
  }
}
