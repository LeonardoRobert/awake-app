import '../models/culto_model.dart';
import 'supabase_service.dart';

/// Regras de categoria, informacoes de culto (pregador/passagem) e
/// anotacoes pessoais -- tabelas da Fase 2 (ver
/// supabase/sql/2026_12_redesign_fase2_explorar.sql).
class CultosService {
  final _client = SupabaseService.client;

  Future<List<RegraCategoria>> listarRegras() async {
    try {
      final data = await _client
          .from('cultos_categorias_regras')
          .select()
          .eq('ativo', true)
          .order('prioridade');
      final regras = (data as List).map((e) => RegraCategoria.fromMap(e as Map<String, dynamic>)).toList();
      return regras.isEmpty ? regrasCategoriaPadrao : regras;
    } catch (_) {
      // Tabela ainda nao criada: usa as regras padrao (mesmas do SQL).
      return regrasCategoriaPadrao;
    }
  }

  Future<Map<String, CultoInfo>> buscarInfos(List<String> videoIds) async {
    if (videoIds.isEmpty) return {};
    try {
      final data = await _client.from('cultos_info').select().inFilter('video_id', videoIds);
      return {
        for (final e in data as List)
          (e as Map<String, dynamic>)['video_id'] as String: CultoInfo.fromMap(e),
      };
    } catch (_) {
      return {};
    }
  }

  /// So admin (RLS). Campos vazios viram null.
  Future<void> salvarInfo({
    required String videoId,
    String? pregador,
    String? passagem,
    String? categoria,
  }) async {
    String? limpo(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
    await _client.from('cultos_info').upsert({
      'video_id': videoId,
      'pregador': limpo(pregador),
      'passagem': limpo(passagem),
      'categoria': limpo(categoria),
      'atualizado_por': _client.auth.currentUser!.id,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // ------------------------------------------------------------------
  // Anotacoes
  // ------------------------------------------------------------------
  Future<List<AnotacaoCulto>> listarAnotacoes({String? videoId}) async {
    var query = _client.from('anotacoes_culto').select();
    if (videoId != null) query = query.eq('video_id', videoId);
    final data = await query.order('criado_em', ascending: false);
    return (data as List).map((e) => AnotacaoCulto.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<void> criarAnotacao({
    required Culto culto,
    required String texto,
    String? passagem,
    CorAnotacao cor = CorAnotacao.nenhuma,
  }) async {
    await _client.from('anotacoes_culto').insert({
      'profile_id': _client.auth.currentUser!.id,
      'video_id': culto.id,
      'culto_titulo': culto.titulo,
      'culto_categoria': culto.categoria,
      'culto_data': culto.data.toUtc().toIso8601String(),
      'texto': texto.trim(),
      'passagem': (passagem == null || passagem.trim().isEmpty) ? null : passagem.trim(),
      'cor': cor.name,
    });
  }

  Future<void> atualizarAnotacao({
    required String id,
    required String texto,
    String? passagem,
    CorAnotacao cor = CorAnotacao.nenhuma,
  }) async {
    await _client.from('anotacoes_culto').update({
      'texto': texto.trim(),
      'passagem': (passagem == null || passagem.trim().isEmpty) ? null : passagem.trim(),
      'cor': cor.name,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> apagarAnotacao(String id) async {
    await _client.from('anotacoes_culto').delete().eq('id', id);
  }
}
