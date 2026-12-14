import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/agenda_util.dart' show diaSemana;
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/culto_model.dart';
import '../../providers/explorar_provider.dart';
import '../../providers/inicio_provider.dart';

/// "13 de dez." (com o ano so quando nao for o ano atual).
String dataCurtaCulto(DateTime d) {
  final base = DateFormat("d 'de' MMM", 'pt_BR').format(d);
  return d.year == DateTime.now().year ? base : '$base de ${d.year}';
}

/// "Domingo, 13 de dezembro · 18h".
String dataLongaCulto(DateTime d) {
  final dia = diaSemana(d);
  final hora = d.hour == 0 && d.minute == 0
      ? ''
      : ' · ${d.minute == 0 ? '${d.hour}h' : '${d.hour}h${d.minute.toString().padLeft(2, '0')}'}';
  return '${dia[0].toUpperCase()}${dia.substring(1)}, ${DateFormat("d 'de' MMMM", 'pt_BR').format(d)}$hora';
}

/// Salva/remove um culto em Perfil > Salvos.
Future<void> alternarCultoSalvo(WidgetRef ref, BuildContext context, Culto culto, bool salvoAgora) async {
  final servico = ref.read(itensSalvosServiceProvider);
  try {
    if (salvoAgora) {
      await servico.remover(tipo: 'culto', chave: culto.id);
    } else {
      await servico.salvar(tipo: 'culto', chave: culto.id, dados: {
        'titulo': culto.titulo,
        'categoria': culto.categoria,
        'publicadoEm': culto.data.toIso8601String(),
      });
    }
    ref.invalidate(itensSalvosProvider('culto'));
    if (context.mounted) avisar(context, salvoAgora ? 'Removido dos salvos.' : 'Culto salvo em Perfil › Salvos.');
  } catch (e) {
    if (context.mounted) avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
  }
}

/// Linha da lista de cultos: miniatura a esquerda; categoria, titulo,
/// pregador e data a direita; botao de salvar.
class LinhaCulto extends ConsumerWidget {
  final Culto culto;
  final bool salvo;
  const LinhaCulto({super.key, required this.culto, required this.salvo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.cores;
    final detalhe = [
      if (culto.pregador != null) culto.pregador!,
      dataCurtaCulto(culto.data),
    ].join(' · ');

    return InkWell(
      onTap: () => context.push('/culto/${culto.id}'),
      borderRadius: Raio.cardCompactoBr,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Miniatura(url: culto.video.thumbnailUrl, largura: 128, aoVivo: culto.aoVivo),
            const SizedBox(width: Espaco.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    culto.categoria.toUpperCase(),
                    style: context.textos.labelSmall?.copyWith(color: c.textoSecundario, letterSpacing: 0.6),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    culto.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(detalhe, style: context.textos.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            IconButton(
              tooltip: salvo ? 'Remover dos salvos' : 'Salvar culto',
              icon: Icon(salvo ? Icones.salvo : Icones.salvar, size: 20),
              color: salvo ? c.textoPrimario : c.textoSecundario,
              onPressed: () => alternarCultoSalvo(ref, context, culto, salvo),
            ),
          ],
        ),
      ),
    );
  }
}

/// Miniatura 16:9 com cantos arredondados.
class Miniatura extends StatelessWidget {
  final String url;
  final double largura;
  final bool aoVivo;
  const Miniatura({super.key, required this.url, required this.largura, this.aoVivo = false});

  @override
  Widget build(BuildContext context) {
    final altura = largura * 9 / 16;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: largura,
        height: altura,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => ColoredBox(color: context.cores.esqueleto),
              loadingBuilder: (_, child, p) => p == null ? child : Esqueleto(largura: largura, altura: altura, raio: 0),
            ),
            if (aoVivo)
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: context.cores.superficie,
                    borderRadius: BorderRadius.circular(Raio.chip),
                  ),
                  child: const IndicadorAoVivo(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cor da barrinha lateral do destaque da anotacao.
Color? corDaAnotacao(BuildContext context, CorAnotacao cor) {
  switch (cor) {
    case CorAnotacao.nenhuma:
      return null;
    case CorAnotacao.clara:
      return Paleta.azulClaro;
    case CorAnotacao.escura:
      return context.cores.textoPrimario;
  }
}

String rotuloCorAnotacao(CorAnotacao cor) => switch (cor) {
      CorAnotacao.nenhuma => 'Sem destaque',
      CorAnotacao.clara => 'Suave',
      CorAnotacao.escura => 'Forte',
    };

/// Card de uma anotacao: barra de destaque a esquerda, passagem, texto.
class CartaoAnotacao extends StatelessWidget {
  final AnotacaoCulto anotacao;
  final VoidCallback? onTap;
  const CartaoAnotacao({super.key, required this.anotacao, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final barra = corDaAnotacao(context, anotacao.cor);
    return Cartao(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: barra ?? Colors.transparent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Espaco.md - 4, Espaco.md, Espaco.md, Espaco.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (anotacao.passagem != null) ...[
                      Row(
                        children: [
                          Icon(Icones.biblia, size: 16, color: c.textoSecundario),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              anotacao.passagem!,
                              style: context.textos.labelMedium?.copyWith(color: c.textoSecundario, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Espaco.xs),
                    ],
                    Text(anotacao.texto, style: context.textos.bodyLarge),
                    const SizedBox(height: Espaco.xs),
                    Text(
                      DateFormat("d 'de' MMM, HH:mm", 'pt_BR').format(anotacao.atualizadoEm),
                      style: context.textos.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet de nova anotacao / editar anotacao.
Future<void> abrirFolhaAnotacao(BuildContext context, {required Culto culto, AnotacaoCulto? existente}) {
  return mostrarFolha(context, builder: (_) => _FolhaAnotacao(culto: culto, existente: existente));
}

class _FolhaAnotacao extends ConsumerStatefulWidget {
  final Culto culto;
  final AnotacaoCulto? existente;
  const _FolhaAnotacao({required this.culto, this.existente});

  @override
  ConsumerState<_FolhaAnotacao> createState() => _FolhaAnotacaoState();
}

class _FolhaAnotacaoState extends ConsumerState<_FolhaAnotacao> {
  late final _texto = TextEditingController(text: widget.existente?.texto);
  late final _passagem = TextEditingController(text: widget.existente?.passagem);
  late CorAnotacao _cor = widget.existente?.cor ?? CorAnotacao.nenhuma;
  bool _salvando = false;

  @override
  void dispose() {
    _texto.dispose();
    _passagem.dispose();
    super.dispose();
  }

  void _atualizarListas() {
    ref.invalidate(anotacoesDoCultoProvider(widget.culto.id));
    ref.invalidate(minhasAnotacoesProvider);
  }

  Future<void> _salvar() async {
    if (_texto.text.trim().isEmpty) return;
    setState(() => _salvando = true);
    final servico = ref.read(cultosServiceProvider);
    try {
      if (widget.existente == null) {
        await servico.criarAnotacao(culto: widget.culto, texto: _texto.text, passagem: _passagem.text, cor: _cor);
      } else {
        await servico.atualizarAnotacao(
            id: widget.existente!.id, texto: _texto.text, passagem: _passagem.text, cor: _cor);
      }
      _atualizarListas();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  Future<void> _apagar() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar anotação?'),
        content: const Text('Essa ação não pode ser desfeita.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.cores.aoVivo),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmou != true) return;
    try {
      await ref.read(cultosServiceProvider).apagarAnotacao(widget.existente!.id);
      _atualizarListas();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível apagar: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return ConteudoFolha(
      titulo: widget.existente == null ? 'Nova anotação' : 'Editar anotação',
      children: [
        TextField(
          controller: _texto,
          autofocus: widget.existente == null,
          minLines: 5,
          maxLines: 12,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'O que Deus falou com você neste culto?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Espaco.sm),
        TextField(
          controller: _passagem,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Passagem (opcional). Ex.: Tiago 1:2-4',
            prefixIcon: Icon(Icones.biblia, size: 20),
          ),
        ),
        const SizedBox(height: Espaco.md),
        Text('Destaque', style: context.textos.labelMedium?.copyWith(color: c.textoSecundario)),
        const SizedBox(height: Espaco.xs),
        Wrap(
          spacing: Espaco.xs,
          children: [
            for (final cor in CorAnotacao.values)
              ChoiceChip(
                selected: _cor == cor,
                onSelected: (_) => setState(() => _cor = cor),
                avatar: corDaAnotacao(context, cor) == null
                    ? null
                    : CircleAvatar(radius: 7, backgroundColor: corDaAnotacao(context, cor)),
                label: Text(rotuloCorAnotacao(cor)),
              ),
          ],
        ),
        const SizedBox(height: Espaco.lg),
        FilledButton(
          onPressed: _salvando || _texto.text.trim().isEmpty ? null : _salvar,
          child: Text(_salvando ? 'Salvando…' : 'Salvar'),
        ),
        if (widget.existente != null) ...[
          const SizedBox(height: Espaco.xs),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.aoVivo),
            onPressed: _salvando ? null : _apagar,
            child: const Text('Apagar anotação'),
          ),
        ],
      ],
    );
  }
}
