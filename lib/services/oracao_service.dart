import '../core/agenda_util.dart' show nomeMinisterio;
import '../models/oracao_model.dart';
import 'supabase_service.dart';

/// Oracao (mural de pedidos, "Orei por voce", testemunhos) e as funcoes
/// de administracao da Fase 4 (ver
/// supabase/sql/2026_12_redesign_fase4_oracao_admin.sql).
class OracaoService {
  final _client = SupabaseService.client;
  String get _uid => _client.auth.currentUser!.id;

  List<T> _lista<T>(dynamic data, T Function(Map<String, dynamic>) f) =>
      ((data as List?) ?? const []).map((e) => f(e as Map<String, dynamic>)).toList();

  // --------------------------------------------------------------------
  // Pedidos
  // --------------------------------------------------------------------
  Future<List<PedidoOracao>> mural() async => _lista(await _client.rpc('mural_pedidos'), PedidoOracao.fromMap);

  Future<List<PedidoOracao>> meusPedidos() async => _lista(await _client.rpc('meus_pedidos'), PedidoOracao.fromMap);

  Future<void> enviarPedido(String texto, VisibilidadePedido visibilidade) async {
    await _client.from('pedidos_oracao').insert({
      'profile_id': _uid,
      'texto': texto.trim(),
      'visibilidade': visibilidade.name,
      // Mantem a coluna antiga coerente (Caixa de entrada do admin).
      'anonimo': visibilidade == VisibilidadePedido.anonimo,
    });
  }

  Future<(bool, int)> alternarOrei(String pedidoId) async {
    final r = (await _client.rpc('alternar_orei', params: {'p_pedido': pedidoId})) as Map<String, dynamic>;
    return (r['eu_orei'] as bool, (r['total_orei'] as num).toInt());
  }

  Future<void> marcarRespondido(String pedidoId, bool respondido) async {
    await _client.from('pedidos_oracao').update({
      'respondido': respondido,
      'respondido_em': respondido ? DateTime.now().toUtc().toIso8601String() : null,
    }).eq('id', pedidoId);
  }

  Future<void> apagarPedido(String pedidoId) => _client.from('pedidos_oracao').delete().eq('id', pedidoId);

  // --------------------------------------------------------------------
  // Testemunhos
  // --------------------------------------------------------------------
  Future<List<Testemunho>> muralTestemunhos() async =>
      _lista(await _client.rpc('mural_testemunhos'), Testemunho.fromMap);

  /// Vai pra aprovacao da lideranca antes de aparecer no mural.
  Future<void> enviarTestemunho(String texto, {required bool anonimo, String? pedidoId}) async {
    await _client.from('testemunhos').insert({
      'profile_id': _uid,
      'texto': texto.trim(),
      'anonimo': anonimo,
      if (pedidoId != null) 'pedido_id': pedidoId,
    });
  }

  // --------------------------------------------------------------------
  // Administracao
  // --------------------------------------------------------------------
  Future<List<Testemunho>> testemunhosPendentes() async =>
      _lista(await _client.rpc('testemunhos_pendentes'), Testemunho.fromMap);

  Future<void> aprovarTestemunho(String id, {bool aprovado = true}) =>
      _client.rpc('aprovar_testemunho', params: {'p_id': id, 'p_aprovado': aprovado});

  Future<void> recusarTestemunho(String id) => _client.from('testemunhos').delete().eq('id', id);

  Future<List<DenunciaComentario>> denunciasPendentes() async =>
      _lista(await _client.rpc('denuncias_pendentes'), DenunciaComentario.fromMap);

  Future<void> descartarDenuncias(String comentarioId) =>
      _client.rpc('descartar_denuncias', params: {'p_comentario': comentarioId});

  Future<List<PessoaResumo>> buscarPessoas(String termo) async =>
      _lista(await _client.rpc('admin_buscar_pessoas', params: {'p_termo': termo}), PessoaResumo.fromMap);

  Future<List<EquipeAdmin>> ministerios() async {
    final data = await _client.rpc('admin_ministerios');
    return _lista(
      data,
      (m) => EquipeAdmin(
        chave: m['slug'] as String,
        nome: (m['nome_casais'] as String?) ?? nomeMinisterio(m['slug'] as String),
        totalMembros: (m['total_membros'] as num?)?.toInt() ?? 0,
        lideres: _lista(m['lideres'], PessoaResumo.fromMap),
      ),
    );
  }

  Future<void> definirLiderMinisterio(String profileId, String ministerio, bool lider) =>
      _client.rpc('admin_definir_lider_ministerio',
          params: {'p_profile': profileId, 'p_ministerio': ministerio, 'p_lider': lider});

  Future<List<EquipeAdmin>> grupos() async {
    final data = await _client.rpc('admin_grupos_pequenos');
    return _lista(
      data,
      (m) => EquipeAdmin(
        chave: m['id'] as String,
        nome: m['nome'] as String,
        totalMembros: (m['total_membros'] as num?)?.toInt() ?? 0,
        lideres: _lista(m['lideres'], PessoaResumo.fromMap),
        ativo: m['ativo'] as bool? ?? true,
        categoriaVinculada: m['categoria_vinculada'] as String?,
      ),
    );
  }

  Future<void> definirLiderGrupo(String profileId, String grupoId, bool lider) =>
      _client.rpc('admin_definir_lider_grupo', params: {'p_profile': profileId, 'p_grupo': grupoId, 'p_lider': lider});

  Future<void> criarGrupo(String nome) => _client.rpc('admin_criar_grupo', params: {'p_nome': nome});

  Future<void> definirGrupoAtivo(String grupoId, bool ativo) =>
      _client.from('grupos_pequenos').update({'ativo': ativo}).eq('id', grupoId);
}
