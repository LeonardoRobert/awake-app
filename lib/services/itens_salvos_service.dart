import 'supabase_service.dart';

/// Um item salvo (tabela itens_salvos -- ver
/// supabase/sql/2026_12_redesign_fase1_itens_salvos.sql).
class ItemSalvo {
  final String id;
  final String tipo; // 'versiculo' | 'culto'
  final String chave;
  final Map<String, dynamic> dados;
  final DateTime criadoEm;

  ItemSalvo({
    required this.id,
    required this.tipo,
    required this.chave,
    required this.dados,
    required this.criadoEm,
  });

  factory ItemSalvo.fromMap(Map<String, dynamic> m) => ItemSalvo(
        id: m['id'] as String,
        tipo: m['tipo'] as String,
        chave: m['chave'] as String,
        dados: (m['dados'] as Map?)?.cast<String, dynamic>() ?? const {},
        criadoEm: DateTime.parse(m['criado_em'] as String),
      );
}

class ItensSalvosService {
  final _client = SupabaseService.client;

  Future<List<ItemSalvo>> listar({String? tipo}) async {
    var query = _client.from('itens_salvos').select();
    if (tipo != null) query = query.eq('tipo', tipo);
    final data = await query.order('criado_em', ascending: false);
    return (data as List).map((e) => ItemSalvo.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<void> salvar({
    required String tipo,
    required String chave,
    required Map<String, dynamic> dados,
  }) async {
    await _client.from('itens_salvos').upsert(
      {
        'profile_id': _client.auth.currentUser!.id,
        'tipo': tipo,
        'chave': chave,
        'dados': dados,
      },
      onConflict: 'profile_id,tipo,chave',
    );
  }

  Future<void> remover({required String tipo, required String chave}) async {
    await _client
        .from('itens_salvos')
        .delete()
        .eq('profile_id', _client.auth.currentUser!.id)
        .eq('tipo', tipo)
        .eq('chave', chave);
  }
}
