import '../core/agenda_util.dart' show nomeMinisterio;

class AutorResumo {
  final String id;
  final String nome;
  final String? fotoUrl;
  const AutorResumo({required this.id, required this.nome, this.fotoUrl});

  factory AutorResumo.fromMap(Map<String, dynamic>? m) => AutorResumo(
        id: m?['id'] as String? ?? '',
        nome: m?['nome'] as String? ?? 'Liderança',
        fotoUrl: m?['foto_url'] as String?,
      );
}

/// Um alvo do aviso: ministerio OU grupo pequeno.
class PublicoAviso {
  final String? ministerio;
  final String? ministerioNome; // so vem pra grupos de casais
  final String? grupoId;
  final String? grupoNome;
  const PublicoAviso({this.ministerio, this.ministerioNome, this.grupoId, this.grupoNome});

  factory PublicoAviso.fromMap(Map<String, dynamic> m) => PublicoAviso(
        ministerio: m['ministerio'] as String?,
        ministerioNome: m['ministerio_nome'] as String?,
        grupoId: m['grupo_id'] as String?,
        grupoNome: m['grupo_nome'] as String?,
      );

  /// Chave estavel pra filtro: "m:danca" / "g:<uuid>".
  String get chave => ministerio != null ? 'm:$ministerio' : 'g:$grupoId';

  String get nome {
    if (ministerio != null) return ministerioNome ?? nomeMinisterio(ministerio!);
    return grupoNome ?? 'Grupo';
  }
}

class ReacaoResumo {
  final String emoji;
  final int total;
  const ReacaoResumo(this.emoji, this.total);

  factory ReacaoResumo.fromMap(Map<String, dynamic> m) =>
      ReacaoResumo(m['emoji'] as String, (m['total'] as num).toInt());
}

List<ReacaoResumo> _reacoes(dynamic l) =>
    ((l as List?) ?? const []).map((e) => ReacaoResumo.fromMap(e as Map<String, dynamic>)).toList();

class Aviso {
  final String id;
  final String? titulo;
  final String texto;
  final String? imagemUrl;
  final String? linkUrl;
  final bool publicoIgreja;
  final bool fixado;
  final bool comentariosAtivos;
  final DateTime criadoEm;
  final AutorResumo autor;
  final List<PublicoAviso> publicos;
  final bool lido;
  final String? minhaReacao;
  final List<ReacaoResumo> reacoes;
  final int totalComentarios;
  final bool podeModerar;
  final bool ehAutor;

  const Aviso({
    required this.id,
    this.titulo,
    required this.texto,
    this.imagemUrl,
    this.linkUrl,
    this.publicoIgreja = false,
    this.fixado = false,
    this.comentariosAtivos = true,
    required this.criadoEm,
    required this.autor,
    this.publicos = const [],
    this.lido = true,
    this.minhaReacao,
    this.reacoes = const [],
    this.totalComentarios = 0,
    this.podeModerar = false,
    this.ehAutor = false,
  });

  factory Aviso.fromMap(Map<String, dynamic> m) => Aviso(
        id: m['id'] as String,
        titulo: (m['titulo'] as String?)?.trim().isEmpty ?? true ? null : (m['titulo'] as String).trim(),
        texto: m['texto'] as String,
        imagemUrl: m['imagem_url'] as String?,
        linkUrl: m['link_url'] as String?,
        publicoIgreja: m['publico_igreja'] as bool? ?? false,
        fixado: m['fixado'] as bool? ?? false,
        comentariosAtivos: m['comentarios_ativos'] as bool? ?? true,
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        autor: AutorResumo.fromMap(m['autor'] as Map<String, dynamic>?),
        publicos: ((m['publicos'] as List?) ?? const [])
            .map((e) => PublicoAviso.fromMap(e as Map<String, dynamic>))
            .toList(),
        lido: m['lido'] as bool? ?? true,
        minhaReacao: m['minha_reacao'] as String?,
        reacoes: _reacoes(m['reacoes']),
        totalComentarios: (m['total_comentarios'] as num?)?.toInt() ?? 0,
        podeModerar: m['pode_moderar'] as bool? ?? false,
        ehAutor: m['eh_autor'] as bool? ?? false,
      );

  /// Rotulos de publico pra mostrar como tag.
  List<String> get rotulosPublico => [
        if (publicoIgreja) 'Igreja',
        ...publicos.map((p) => p.nome),
      ];
}

class ComentarioAviso {
  final String id;
  final String texto;
  final DateTime criadoEm;
  final AutorResumo autor;
  final String? minhaReacao;
  final List<ReacaoResumo> reacoes;
  final bool podeApagar;

  const ComentarioAviso({
    required this.id,
    required this.texto,
    required this.criadoEm,
    required this.autor,
    this.minhaReacao,
    this.reacoes = const [],
    this.podeApagar = false,
  });

  factory ComentarioAviso.fromMap(Map<String, dynamic> m) => ComentarioAviso(
        id: m['id'] as String,
        texto: m['texto'] as String,
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        autor: AutorResumo.fromMap(m['autor'] as Map<String, dynamic>?),
        minhaReacao: m['minha_reacao'] as String?,
        reacoes: _reacoes(m['reacoes']),
        podeApagar: m['pode_apagar'] as bool? ?? false,
      );
}

class PessoaReacao {
  final String nome;
  final String? fotoUrl;
  final String emoji;
  const PessoaReacao({required this.nome, this.fotoUrl, required this.emoji});

  factory PessoaReacao.fromMap(Map<String, dynamic> m) =>
      PessoaReacao(nome: m['nome'] as String? ?? '', fotoUrl: m['foto_url'] as String?, emoji: m['emoji'] as String);
}

/// Opcoes de publico que a pessoa pode escolher ao criar um aviso.
class PublicosDisponiveis {
  final bool igreja;
  final List<(String slug, String nome)> ministerios;
  final List<(String id, String nome)> grupos;
  const PublicosDisponiveis({this.igreja = false, this.ministerios = const [], this.grupos = const []});

  bool get podePublicar => igreja || ministerios.isNotEmpty || grupos.isNotEmpty;

  factory PublicosDisponiveis.fromMap(Map<String, dynamic> m) => PublicosDisponiveis(
        igreja: m['igreja'] as bool? ?? false,
        ministerios: [
          for (final e in (m['ministerios'] as List?) ?? const [])
            (
              (e as Map<String, dynamic>)['slug'] as String,
              (e['nome'] as String?) ?? nomeMinisterio(e['slug'] as String),
            ),
        ],
        grupos: [
          for (final e in (m['grupos'] as List?) ?? const [])
            ((e as Map<String, dynamic>)['id'] as String, e['nome'] as String),
        ],
      );
}

class PreferenciasNotificacao {
  final bool avisos;
  final bool comentarios;
  final bool eventos;
  const PreferenciasNotificacao({this.avisos = true, this.comentarios = true, this.eventos = true});

  factory PreferenciasNotificacao.fromMap(Map<String, dynamic>? m) => PreferenciasNotificacao(
        avisos: m?['avisos'] as bool? ?? true,
        comentarios: m?['comentarios'] as bool? ?? true,
        eventos: m?['eventos'] as bool? ?? true,
      );
}
