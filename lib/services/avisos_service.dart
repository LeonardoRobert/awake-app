import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/aviso_model.dart';
import 'supabase_service.dart';

/// Avisos, reacoes, comentarios e preferencias de notificacao (tabelas e
/// funcoes de supabase/sql/2026_12_redesign_fase3_avisos.sql).
class AvisosService {
  final _client = SupabaseService.client;
  String get _uid => _client.auth.currentUser!.id;

  Future<List<Aviso>> feed({int limite = 100}) async {
    final data = await _client.rpc('feed_avisos', params: {'p_limite': limite});
    return ((data as List?) ?? const []).map((e) => Aviso.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<Aviso?> detalhe(String id) async {
    final data = await _client.rpc('aviso_detalhe', params: {'p_aviso': id});
    return data == null ? null : Aviso.fromMap(data as Map<String, dynamic>);
  }

  Future<List<ComentarioAviso>> comentarios(String avisoId) async {
    final data = await _client.rpc('comentarios_do_aviso', params: {'p_aviso': avisoId});
    return ((data as List?) ?? const []).map((e) => ComentarioAviso.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<PublicosDisponiveis> publicosDisponiveis() async {
    final data = await _client.rpc('publicos_disponiveis');
    return PublicosDisponiveis.fromMap((data as Map?)?.cast<String, dynamic>() ?? const {});
  }

  Future<String> enviarImagem(Uint8List bytes, String nomeArquivo) async {
    final ext = nomeArquivo.contains('.') ? nomeArquivo.split('.').last.toLowerCase() : 'jpg';
    final caminho = '$_uid/${const Uuid().v4()}.$ext';
    await _client.storage.from('avisos').uploadBinary(
          caminho,
          bytes,
          fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
        );
    return _client.storage.from('avisos').getPublicUrl(caminho);
  }

  Future<String> publicar({
    required String texto,
    String? titulo,
    String? imagemUrl,
    String? linkUrl,
    bool igreja = false,
    List<String> ministerios = const [],
    List<String> grupos = const [],
    bool fixado = false,
  }) async {
    final id = await _client.rpc('publicar_aviso', params: {
      'p_texto': texto,
      'p_titulo': titulo,
      'p_imagem_url': imagemUrl,
      'p_link_url': linkUrl,
      'p_igreja': igreja,
      'p_ministerios': ministerios,
      'p_grupos': grupos,
      'p_fixado': fixado,
    });
    return id as String;
  }

  Future<void> apagar(String id) => _client.from('avisos').delete().eq('id', id);

  Future<void> definirComentariosAtivos(String id, bool ativos) =>
      _client.from('avisos').update({'comentarios_ativos': ativos}).eq('id', id);

  Future<void> definirFixado(String id, bool fixado) =>
      _client.from('avisos').update({'fixado': fixado}).eq('id', id);

  Future<void> marcarLidos(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client.rpc('marcar_avisos_lidos', params: {'p_ids': ids});
  }

  /// emoji == null remove a reacao.
  Future<void> reagirAviso(String avisoId, String? emoji) async {
    if (emoji == null) {
      await _client.from('aviso_reacoes').delete().eq('aviso_id', avisoId).eq('profile_id', _uid);
    } else {
      await _client
          .from('aviso_reacoes')
          .upsert({'aviso_id': avisoId, 'profile_id': _uid, 'emoji': emoji}, onConflict: 'aviso_id,profile_id');
    }
  }

  Future<void> reagirComentario(String comentarioId, String? emoji) async {
    if (emoji == null) {
      await _client.from('comentario_reacoes').delete().eq('comentario_id', comentarioId).eq('profile_id', _uid);
    } else {
      await _client.from('comentario_reacoes').upsert(
          {'comentario_id': comentarioId, 'profile_id': _uid, 'emoji': emoji},
          onConflict: 'comentario_id,profile_id');
    }
  }

  Future<List<PessoaReacao>> quemReagiu({required bool comentario, required String id}) async {
    final data = await _client.rpc('quem_reagiu', params: {'p_tipo': comentario ? 'comentario' : 'aviso', 'p_id': id});
    return ((data as List?) ?? const []).map((e) => PessoaReacao.fromMap(e as Map<String, dynamic>)).toList();
  }

  Future<void> comentar(String avisoId, String texto) async {
    await _client.from('aviso_comentarios').insert({'aviso_id': avisoId, 'autor_id': _uid, 'texto': texto.trim()});
  }

  Future<void> apagarComentario(String id) => _client.from('aviso_comentarios').delete().eq('id', id);

  Future<void> denunciarComentario(String id, String? motivo) async {
    await _client.from('comentario_denuncias').upsert(
      {'comentario_id': id, 'denunciante_id': _uid, 'motivo': motivo},
      onConflict: 'comentario_id,denunciante_id',
    );
  }

  Future<PreferenciasNotificacao> preferencias() async {
    final data = await _client.from('preferencias_notificacao').select().eq('profile_id', _uid).maybeSingle();
    return PreferenciasNotificacao.fromMap(data);
  }

  Future<void> salvarPreferencias(PreferenciasNotificacao p) async {
    await _client.from('preferencias_notificacao').upsert({
      'profile_id': _uid,
      'avisos': p.avisos,
      'comentarios': p.comentarios,
      'eventos': p.eventos,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
