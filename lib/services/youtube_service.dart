import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/video_youtube_model.dart';

/// Busca os videos mais recentes do canal usando a "playlist de
/// uploads" do canal -- diferente da busca por palavra-chave (que
/// usavamos antes), essa playlist e SEMPRE 100% cronologica (mais
/// recente primeiro), sem excecoes, e ainda gasta bem menos da cota
/// gratuita da API.
///
/// Toda playlist de uploads tem o mesmo ID do canal, so trocando o
/// prefixo "UC" por "UU" -- e uma convencao fixa do YouTube.
/// Canal: UCJjMlNpqp4JmorV6bCLprXg -> playlist: UUJjMlNpqp4JmorV6bCLprXg
class YoutubeService {
  static const _apiKey = String.fromEnvironment('YOUTUBE_API_KEY');
  static const _playlistUploads = 'UUJjMlNpqp4JmorV6bCLprXg';

  Future<List<VideoYoutube>> buscarVideosRecentes({int limite = 5}) async {
    if (_apiKey.isEmpty) {
      throw Exception('Chave da API do YouTube não configurada.');
    }

    final uri = Uri.parse(
      'https://www.googleapis.com/youtube/v3/playlistItems'
      '?key=$_apiKey'
      '&playlistId=$_playlistUploads'
      '&part=snippet'
      '&maxResults=$limite',
    );

    final resposta = await http.get(uri);
    if (resposta.statusCode != 200) {
      throw Exception('Não foi possível carregar os vídeos agora.');
    }

    final dados = jsonDecode(resposta.body) as Map<String, dynamic>;
    final itens = (dados['items'] as List?) ?? [];

    return itens.map((item) {
      final snippet = item['snippet'] as Map<String, dynamic>;
      final id = snippet['resourceId']['videoId'] as String;
      return VideoYoutube(
        id: id,
        titulo: snippet['title'] as String,
        publicadoEm: DateTime.tryParse(snippet['publishedAt'] as String) ?? DateTime.now(),
        descricao: snippet['description'] as String? ?? '',
      );
    }).toList();
  }

  /// Uma pagina (ate 50) da playlist de uploads, pro Explorar. Devolve
  /// tambem o token da proxima pagina (null = acabou). Custa 1 unidade
  /// da cota por pagina. Videos privados/apagados sao descartados.
  Future<(List<VideoYoutube>, String?)> buscarPagina({String? pageToken, int limite = 50}) async {
    if (_apiKey.isEmpty) {
      throw Exception('Chave da API do YouTube não configurada.');
    }
    final uri = Uri.parse(
      'https://www.googleapis.com/youtube/v3/playlistItems'
      '?key=$_apiKey'
      '&playlistId=$_playlistUploads'
      '&part=snippet'
      '&maxResults=$limite'
      '${pageToken != null ? '&pageToken=$pageToken' : ''}',
    );
    final resposta = await http.get(uri);
    if (resposta.statusCode != 200) {
      throw Exception('Não foi possível carregar os cultos agora.');
    }
    final dados = jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, dynamic>;
    final itens = (dados['items'] as List?) ?? [];
    final videos = <VideoYoutube>[];
    for (final item in itens) {
      final snippet = item['snippet'] as Map<String, dynamic>;
      final titulo = snippet['title'] as String? ?? '';
      if (titulo == 'Private video' || titulo == 'Deleted video') continue;
      videos.add(VideoYoutube(
        id: snippet['resourceId']['videoId'] as String,
        titulo: titulo,
        publicadoEm: DateTime.tryParse(snippet['publishedAt'] as String? ?? '') ?? DateTime.now(),
        descricao: snippet['description'] as String? ?? '',
      ));
    }
    return (videos, dados['nextPageToken'] as String?);
  }

  /// Um video especifico (ex: culto aberto a partir dos Salvos ou das
  /// anotacoes, que pode nao estar na primeira pagina). 1 unidade.
  Future<VideoYoutube?> buscarVideo(String id) async {
    if (_apiKey.isEmpty) return null;
    final uri = Uri.parse(
      'https://www.googleapis.com/youtube/v3/videos?key=$_apiKey&part=snippet&id=$id',
    );
    final resposta = await http.get(uri);
    if (resposta.statusCode != 200) return null;
    final itens = ((jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, dynamic>)['items'] as List?) ?? [];
    if (itens.isEmpty) return null;
    final snippet = itens.first['snippet'] as Map<String, dynamic>;
    return VideoYoutube(
      id: id,
      titulo: snippet['title'] as String? ?? '',
      publicadoEm: DateTime.tryParse(snippet['publishedAt'] as String? ?? '') ?? DateTime.now(),
      descricao: snippet['description'] as String? ?? '',
      aoVivo: snippet['liveBroadcastContent'] == 'live',
    );
  }

  /// IDs dos videos de uma playlist (ate 50 mais recentes) -- usado
  /// pelas regras de categoria por playlist. 1 unidade.
  Future<Set<String>> buscarIdsDaPlaylist(String playlistId) async {
    if (_apiKey.isEmpty) return {};
    final uri = Uri.parse(
      'https://www.googleapis.com/youtube/v3/playlistItems'
      '?key=$_apiKey&playlistId=$playlistId&part=contentDetails&maxResults=50',
    );
    final resposta = await http.get(uri);
    if (resposta.statusCode != 200) return {};
    final itens = ((jsonDecode(resposta.body) as Map<String, dynamic>)['items'] as List?) ?? [];
    return {for (final i in itens) (i['contentDetails'] as Map<String, dynamic>)['videoId'] as String};
  }

  /// Transmissao ao vivo acontecendo AGORA no canal, ou null.
  ///
  /// Nao usa search.list (eventType=live), que custa 100 unidades da
  /// cota por chamada: pega os ultimos itens da playlist de uploads
  /// (transmissoes agendadas/ao vivo tambem entram nela) e confere o
  /// status em videos.list -- 2 unidades no total.
  Future<VideoYoutube?> buscarAoVivo() async {
    if (_apiKey.isEmpty) return null;

    final recentes = await buscarVideosRecentes(limite: 5);
    if (recentes.isEmpty) return null;

    final uri = Uri.parse(
      'https://www.googleapis.com/youtube/v3/videos'
      '?key=$_apiKey'
      '&part=snippet'
      '&id=${recentes.map((v) => v.id).join(',')}',
    );
    final resposta = await http.get(uri);
    if (resposta.statusCode != 200) return null;

    final itens = ((jsonDecode(resposta.body) as Map<String, dynamic>)['items'] as List?) ?? [];
    for (final item in itens) {
      final snippet = item['snippet'] as Map<String, dynamic>;
      if (snippet['liveBroadcastContent'] == 'live') {
        return VideoYoutube(
          id: item['id'] as String,
          titulo: snippet['title'] as String,
          publicadoEm: DateTime.tryParse(snippet['publishedAt'] as String? ?? '') ?? DateTime.now(),
          descricao: snippet['description'] as String? ?? '',
          aoVivo: true,
        );
      }
    }
    return null;
  }
}
