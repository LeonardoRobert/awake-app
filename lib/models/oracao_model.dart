/// Quem pode ver o pedido de oracao.
enum VisibilidadePedido { publico, anonimo, lideranca }

extension VisibilidadePedidoTexto on VisibilidadePedido {
  String get rotulo => switch (this) {
        VisibilidadePedido.publico => 'Público',
        VisibilidadePedido.anonimo => 'Anônimo',
        VisibilidadePedido.lideranca => 'Só a liderança pastoral',
      };

  String get descricao => switch (this) {
        VisibilidadePedido.publico => 'A igreja vê o pedido e o seu nome.',
        VisibilidadePedido.anonimo => 'A igreja vê o pedido, sem o seu nome.',
        VisibilidadePedido.lideranca => 'Privado. Só a liderança pastoral vê.',
      };
}

class PessoaResumo {
  final String? id;
  final String nome;
  final String? fotoUrl;
  const PessoaResumo({this.id, required this.nome, this.fotoUrl});

  factory PessoaResumo.fromMap(Map<String, dynamic> m) =>
      PessoaResumo(id: m['id'] as String?, nome: m['nome'] as String? ?? '', fotoUrl: m['foto_url'] as String?);
}

class PedidoOracao {
  final String id;
  final String texto;
  final DateTime criadoEm;
  final VisibilidadePedido visibilidade;
  final bool respondido;
  final PessoaResumo? autor; // null = anonimo
  final int totalOrei;
  final bool euOrei;
  final bool ehMeu;
  final bool virouTestemunho;

  const PedidoOracao({
    required this.id,
    required this.texto,
    required this.criadoEm,
    required this.visibilidade,
    this.respondido = false,
    this.autor,
    this.totalOrei = 0,
    this.euOrei = false,
    this.ehMeu = false,
    this.virouTestemunho = false,
  });

  factory PedidoOracao.fromMap(Map<String, dynamic> m) => PedidoOracao(
        id: m['id'] as String,
        texto: m['texto'] as String,
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        visibilidade: VisibilidadePedido.values
            .firstWhere((v) => v.name == m['visibilidade'], orElse: () => VisibilidadePedido.lideranca),
        respondido: m['respondido'] as bool? ?? false,
        autor: m['autor'] == null ? null : PessoaResumo.fromMap(m['autor'] as Map<String, dynamic>),
        totalOrei: (m['total_orei'] as num?)?.toInt() ?? 0,
        euOrei: m['eu_orei'] as bool? ?? false,
        ehMeu: m['eh_meu'] as bool? ?? false,
        virouTestemunho: m['virou_testemunho'] as bool? ?? false,
      );

  PedidoOracao comOrei({required bool euOrei, required int total}) => PedidoOracao(
        id: id,
        texto: texto,
        criadoEm: criadoEm,
        visibilidade: visibilidade,
        respondido: respondido,
        autor: autor,
        totalOrei: total,
        euOrei: euOrei,
        ehMeu: ehMeu,
        virouTestemunho: virouTestemunho,
      );
}

class Testemunho {
  final String id;
  final String texto;
  final DateTime criadoEm;
  final PessoaResumo? autor; // null = anonimo
  final bool anonimo;
  final bool ehMeu;

  const Testemunho({
    required this.id,
    required this.texto,
    required this.criadoEm,
    this.autor,
    this.anonimo = false,
    this.ehMeu = false,
  });

  factory Testemunho.fromMap(Map<String, dynamic> m) => Testemunho(
        id: m['id'] as String,
        texto: m['texto'] as String,
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        autor: m['autor'] == null ? null : PessoaResumo.fromMap(m['autor'] as Map<String, dynamic>),
        anonimo: m['anonimo'] as bool? ?? m['autor'] == null,
        ehMeu: m['eh_meu'] as bool? ?? false,
      );
}

class DenunciaComentario {
  final String comentarioId;
  final String avisoId;
  final String texto;
  final DateTime criadoEm;
  final PessoaResumo autor;
  final int totalDenuncias;

  const DenunciaComentario({
    required this.comentarioId,
    required this.avisoId,
    required this.texto,
    required this.criadoEm,
    required this.autor,
    required this.totalDenuncias,
  });

  factory DenunciaComentario.fromMap(Map<String, dynamic> m) => DenunciaComentario(
        comentarioId: m['comentario_id'] as String,
        avisoId: m['aviso_id'] as String,
        texto: m['texto'] as String,
        criadoEm: DateTime.parse(m['criado_em'] as String).toLocal(),
        autor: PessoaResumo.fromMap((m['autor'] as Map?)?.cast<String, dynamic>() ?? const {'nome': '—'}),
        totalDenuncias: (m['total_denuncias'] as num?)?.toInt() ?? 1,
      );
}

/// Ministerio ou grupo pequeno com seus lideres (telas de admin).
class EquipeAdmin {
  final String chave; // slug do ministerio ou id do grupo
  final String nome;
  final int totalMembros;
  final List<PessoaResumo> lideres;
  final bool ativo;
  final String? categoriaVinculada;

  const EquipeAdmin({
    required this.chave,
    required this.nome,
    required this.totalMembros,
    required this.lideres,
    this.ativo = true,
    this.categoriaVinculada,
  });
}
