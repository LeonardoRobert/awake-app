import 'video_youtube_model.dart';

/// Categorias de culto mostradas nos chips do Explorar, nessa ordem.
const categoriasCulto = [
  'Culto da Família',
  'EBD',
  'Culto de Celebração',
  'Santa Ceia',
  'Outros eventos',
];
const categoriaPadrao = 'Outros eventos';

/// Minusculo e sem acento -- pra comparar titulos e palavras-chave.
String normalizar(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  const para = 'aaaaaeeeeiiiiooooouuuucaaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Le o padrao de titulo do canal: "Tema | 19:30h - 09/12/2026".
/// Devolve o tema (antes do "|") e a data/hora do culto, quando houver.
(String tema, DateTime? data) lerTituloCulto(String titulo) {
  final partes = titulo.split('|');
  var tema = partes.first.trim();
  DateTime? data;
  if (partes.length > 1) {
    final m = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*h?\s*-\s*(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(partes[1]);
    if (m != null) {
      data = DateTime(
        int.parse(m[5]!),
        int.parse(m[4]!),
        int.parse(m[3]!),
        int.parse(m[1]!),
        int.tryParse(m[2] ?? '') ?? 0,
      );
    }
  }
  // "Fé e Saúde Emocional - EBD" -> "Fé e Saúde Emocional"
  tema = tema.replaceFirst(RegExp(r'\s*-\s*EBD\s*$', caseSensitive: false), '').trim();
  return (tema.isEmpty ? titulo.trim() : tema, data);
}

class RegraCategoria {
  final String categoria;
  final String? palavraChave;
  final String? playlistId;
  final int? diaSemana; // 0=domingo ... 6=sabado
  final int? horaMin;
  final int? horaMax;
  final int prioridade;

  const RegraCategoria({
    required this.categoria,
    this.palavraChave,
    this.playlistId,
    this.diaSemana,
    this.horaMin,
    this.horaMax,
    this.prioridade = 100,
  });

  factory RegraCategoria.fromMap(Map<String, dynamic> m) => RegraCategoria(
        categoria: m['categoria'] as String,
        palavraChave: m['palavra_chave'] as String?,
        playlistId: m['playlist_id'] as String?,
        diaSemana: m['dia_semana'] as int?,
        horaMin: m['hora_min'] as int?,
        horaMax: m['hora_max'] as int?,
        prioridade: m['prioridade'] as int? ?? 100,
      );

  bool bate({
    required String tituloNormalizado,
    required DateTime? data,
    required Set<String> playlistsDoVideo,
  }) {
    if (palavraChave != null && !tituloNormalizado.contains(normalizar(palavraChave!))) return false;
    if (playlistId != null && !playlistsDoVideo.contains(playlistId)) return false;
    if (diaSemana != null || horaMin != null || horaMax != null) {
      if (data == null) return false;
      if (diaSemana != null && data.weekday % 7 != diaSemana) return false;
      if (horaMin != null && data.hour < horaMin!) return false;
      if (horaMax != null && data.hour > horaMax!) return false;
    }
    return true;
  }
}

/// Regras usadas quando a tabela cultos_categorias_regras ainda nao
/// existe/esta vazia -- as mesmas do SQL da Fase 2.
const regrasCategoriaPadrao = [
  RegraCategoria(categoria: 'Santa Ceia', palavraChave: 'santa ceia', prioridade: 10),
  RegraCategoria(categoria: 'EBD', palavraChave: 'ebd', prioridade: 20),
  RegraCategoria(categoria: 'EBD', palavraChave: 'escola biblica', prioridade: 21),
  RegraCategoria(categoria: 'Culto da Família', palavraChave: 'culto da familia', prioridade: 30),
  RegraCategoria(categoria: 'Culto de Celebração', palavraChave: 'celebracao', prioridade: 40),
  RegraCategoria(categoria: 'Culto de Celebração', diaSemana: 0, horaMin: 16, horaMax: 21, prioridade: 50),
  RegraCategoria(categoria: 'Culto da Família', diaSemana: 3, horaMin: 18, horaMax: 21, prioridade: 60),
];

/// Informacoes extras de um culto, preenchidas pelo admin (cultos_info).
class CultoInfo {
  final String videoId;
  final String? pregador;
  final String? passagem;
  final String? categoria;

  const CultoInfo({required this.videoId, this.pregador, this.passagem, this.categoria});

  factory CultoInfo.fromMap(Map<String, dynamic> m) => CultoInfo(
        videoId: m['video_id'] as String,
        pregador: (m['pregador'] as String?)?.trim().isEmpty ?? true ? null : (m['pregador'] as String).trim(),
        passagem: (m['passagem'] as String?)?.trim().isEmpty ?? true ? null : (m['passagem'] as String).trim(),
        categoria: (m['categoria'] as String?)?.trim().isEmpty ?? true ? null : (m['categoria'] as String).trim(),
      );
}

/// Um culto do canal, ja com categoria, data e titulo de exibicao.
class Culto {
  final VideoYoutube video;
  final String titulo; // tema da mensagem (ou o nome do culto)
  final String categoria;
  final DateTime data; // data/hora local do culto
  final String? pregador;
  final String? passagem;

  const Culto({
    required this.video,
    required this.titulo,
    required this.categoria,
    required this.data,
    this.pregador,
    this.passagem,
  });

  String get id => video.id;
  bool get aoVivo => video.aoVivo;

  /// Texto usado pela busca (titulo, pregador e passagem).
  String get textoBusca => normalizar('${video.titulo} ${pregador ?? ''} ${passagem ?? ''} $categoria');

  /// Monta o culto a partir do video do YouTube + regras + info do admin.
  factory Culto.montar(
    VideoYoutube v, {
    required List<RegraCategoria> regras,
    CultoInfo? info,
    Set<String> playlistsDoVideo = const {},
  }) {
    final (tema, dataTitulo) = lerTituloCulto(v.titulo);
    // publishedAt vem em UTC; o canal e' de Brasilia (UTC-3, sem
    // horario de verao).
    final brasilia = v.publicadoEm.toUtc().subtract(const Duration(hours: 3));
    final data = dataTitulo ??
        DateTime(brasilia.year, brasilia.month, brasilia.day, brasilia.hour, brasilia.minute);

    var categoria = info?.categoria;
    if (categoria == null) {
      final tituloNorm = normalizar(v.titulo);
      final ordenadas = [...regras]..sort((a, b) => a.prioridade.compareTo(b.prioridade));
      for (final r in ordenadas) {
        if (r.bate(tituloNormalizado: tituloNorm, data: data, playlistsDoVideo: playlistsDoVideo)) {
          categoria = r.categoria;
          break;
        }
      }
    }
    categoria ??= categoriaPadrao;

    // Titulo que e' so o nome do culto ("Culto Da Família") vira o nome
    // bonito da categoria ("Culto da Família").
    final titulo = normalizar(tema) == normalizar(categoria) ? categoria : tema;

    return Culto(
      video: v,
      titulo: titulo,
      categoria: categoria,
      data: data,
      pregador: info?.pregador,
      passagem: info?.passagem,
    );
  }
}

/// Destaque por cor da anotacao (so tons da paleta).
enum CorAnotacao { nenhuma, clara, escura }

class AnotacaoCulto {
  final String id;
  final String videoId;
  final String cultoTitulo;
  final String cultoCategoria;
  final DateTime? cultoData;
  final String texto;
  final String? passagem;
  final CorAnotacao cor;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  const AnotacaoCulto({
    required this.id,
    required this.videoId,
    required this.cultoTitulo,
    required this.cultoCategoria,
    this.cultoData,
    required this.texto,
    this.passagem,
    this.cor = CorAnotacao.nenhuma,
    required this.criadoEm,
    required this.atualizadoEm,
  });

  factory AnotacaoCulto.fromMap(Map<String, dynamic> m) => AnotacaoCulto(
        id: m['id'] as String,
        videoId: m['video_id'] as String,
        cultoTitulo: m['culto_titulo'] as String,
        cultoCategoria: m['culto_categoria'] as String,
        cultoData: DateTime.tryParse(m['culto_data'] as String? ?? '')?.toLocal(),
        texto: m['texto'] as String,
        passagem: m['passagem'] as String?,
        cor: CorAnotacao.values.firstWhere((c) => c.name == m['cor'], orElse: () => CorAnotacao.nenhuma),
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        atualizadoEm: DateTime.parse(m['atualizado_em'] as String).toLocal(),
      );
}
