class VideoYoutube {
  final String id;
  final String titulo;
  final DateTime publicadoEm;
  final String descricao;

  /// true quando a transmissao esta acontecendo agora
  /// (liveBroadcastContent == 'live' na API do YouTube).
  final bool aoVivo;

  VideoYoutube({
    required this.id,
    required this.titulo,
    required this.publicadoEm,
    this.descricao = '',
    this.aoVivo = false,
  });

  String get thumbnailUrl => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  String get thumbnailGrandeUrl => 'https://i.ytimg.com/vi/$id/maxresdefault.jpg';
  String get url => 'https://www.youtube.com/watch?v=$id';
}
