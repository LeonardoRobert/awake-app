import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/oracao_model.dart';
import '../../providers/oracao_provider.dart';
import '../avisos/avisos_comum.dart' show tempoRelativo;

String _pessoas(int n) => n == 1 ? '1 pessoa orou' : '$n pessoas oraram';

/// Nome + avatar do autor, ou "Anônimo" (sem foto).
class _Autor extends StatelessWidget {
  final PessoaResumo? autor;
  final DateTime data;
  final Widget? extra;
  const _Autor({required this.autor, required this.data, this.extra});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final nome = autor?.nome ?? 'Anônimo';
    return Row(
      children: [
        if (autor != null)
          Avatar(nome: autor!.nome, fotoUrl: autor!.fotoUrl, tamanho: 36)
        else
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: c.chipNeutro, shape: BoxShape.circle),
            child: Icon(Icones.pessoa, size: 18, color: c.textoSecundario),
          ),
        const SizedBox(width: Espaco.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nome, style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(tempoRelativo(data), style: context.textos.bodySmall),
            ],
          ),
        ),
        if (extra != null) extra!,
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Pedido de oracao
// ---------------------------------------------------------------------
class CartaoPedido extends ConsumerStatefulWidget {
  final PedidoOracao pedido;
  final bool mostrarVisibilidade;
  const CartaoPedido({super.key, required this.pedido, this.mostrarVisibilidade = false});

  @override
  ConsumerState<CartaoPedido> createState() => _CartaoPedidoState();
}

class _CartaoPedidoState extends ConsumerState<CartaoPedido> {
  late PedidoOracao _p = widget.pedido;
  bool _enviando = false;

  @override
  void didUpdateWidget(covariant CartaoPedido old) {
    super.didUpdateWidget(old);
    if (old.pedido != widget.pedido) _p = widget.pedido;
  }

  Future<void> _orei() async {
    HapticFeedback.lightImpact();
    final antes = _p;
    // Resposta otimista: muda na hora, confirma com o banco.
    setState(() {
      _enviando = true;
      _p = _p.comOrei(euOrei: !_p.euOrei, total: _p.totalOrei + (_p.euOrei ? -1 : 1));
    });
    try {
      final (euOrei, total) = await ref.read(oracaoServiceProvider).alternarOrei(_p.id);
      if (mounted) setState(() => _p = _p.comOrei(euOrei: euOrei, total: total));
    } catch (e) {
      if (mounted) {
        setState(() => _p = antes);
        avisar(context, 'Não foi possível registrar: ${mensagemDeErroAmigavel(e)}');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final podeOrar = _p.visibilidade != VisibilidadePedido.lideranca;
    return Cartao(
      padding: const EdgeInsets.fromLTRB(Espaco.md, Espaco.md, Espaco.md, Espaco.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Autor(
            autor: _p.autor,
            data: _p.criadoEm,
            extra: _p.ehMeu
                ? IconButton(
                    tooltip: 'Opções do pedido',
                    icon: Icon(Icones.maisOpcoes, size: 20, color: c.textoSecundario),
                    onPressed: () => abrirOpcoesPedido(context, ref, _p),
                  )
                : null,
          ),
          const SizedBox(height: Espaco.sm),
          if (_p.respondido || widget.mostrarVisibilidade) ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (_p.respondido) const Tag('Respondido'),
                if (widget.mostrarVisibilidade) Tag(_p.visibilidade.rotulo, neutra: true),
              ],
            ),
            const SizedBox(height: Espaco.sm),
          ],
          Text(_p.texto, style: context.textos.bodyLarge),
          const SizedBox(height: Espaco.sm),
          if (podeOrar)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _p.totalOrei == 0 ? 'Seja o primeiro a orar' : _pessoas(_p.totalOrei),
                    style: context.textos.bodySmall,
                  ),
                ),
                _p.euOrei
                    ? FilledButton.tonalIcon(
                        onPressed: _enviando ? null : _orei,
                        style: FilledButton.styleFrom(
                          backgroundColor: c.destaqueSuave,
                          foregroundColor: c.sobreDestaqueSuave,
                        ),
                        icon: const Icon(Icones.oracaoAtivo, size: 18),
                        label: const Text('Orei'),
                      )
                    : OutlinedButton.icon(
                        onPressed: _enviando ? null : _orei,
                        icon: const Icon(Icones.oracao, size: 18),
                        label: const Text('Orei por você'),
                      ),
              ],
            )
          else
            Text('Visto só pela liderança pastoral.', style: context.textos.bodySmall),
        ],
      ),
    );
  }
}

/// Opcoes do autor: marcar respondido, virar testemunho, apagar.
Future<void> abrirOpcoesPedido(BuildContext context, WidgetRef ref, PedidoOracao p) async {
  final acao = await mostrarFolha<String>(
    context,
    builder: (ctx) => ConteudoFolha(
      padding: const EdgeInsets.fromLTRB(Espaco.xs, 0, Espaco.xs, Espaco.lg),
      children: [
        ItemLista(
          icone: Icones.confirmar,
          titulo: p.respondido ? 'Desmarcar como respondido' : 'Marcar como respondido',
          mostrarSeta: false,
          onTap: () => Navigator.of(ctx).pop('respondido'),
        ),
        if (!p.virouTestemunho)
          ItemLista(
            icone: Icones.biblia,
            titulo: 'Transformar em testemunho',
            subtitulo: 'Conte como Deus respondeu',
            mostrarSeta: false,
            onTap: () => Navigator.of(ctx).pop('testemunho'),
          ),
        ItemLista(
            icone: Icones.apagar,
            titulo: 'Apagar pedido',
            destrutivo: true,
            onTap: () => Navigator.of(ctx).pop('apagar')),
      ],
    ),
  );
  if (acao == null || !context.mounted) return;
  final servico = ref.read(oracaoServiceProvider);
  try {
    switch (acao) {
      case 'respondido':
        await servico.marcarRespondido(p.id, !p.respondido);
        if (!p.respondido && context.mounted) {
          avisar(context, 'Glória a Deus! Que tal contar como foi num testemunho?');
        }
      case 'testemunho':
        if (!p.respondido) await servico.marcarRespondido(p.id, true);
        if (context.mounted) await abrirNovoTestemunho(context, pedido: p);
      case 'apagar':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Apagar pedido?'),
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
        if (ok != true) return;
        await servico.apagarPedido(p.id);
    }
    atualizarOracao(ref);
  } catch (e) {
    if (context.mounted) avisar(context, 'Não foi possível concluir: ${mensagemDeErroAmigavel(e)}');
  }
}

/// "Fazer um pedido": texto + visibilidade.
Future<void> abrirNovoPedido(BuildContext context) => mostrarFolha(context, builder: (_) => const _FolhaPedido());

class _FolhaPedido extends ConsumerStatefulWidget {
  const _FolhaPedido();

  @override
  ConsumerState<_FolhaPedido> createState() => _FolhaPedidoState();
}

class _FolhaPedidoState extends ConsumerState<_FolhaPedido> {
  final _texto = TextEditingController();
  VisibilidadePedido _vis = VisibilidadePedido.publico;
  bool _enviando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _enviando = true);
    try {
      await ref.read(oracaoServiceProvider).enviarPedido(_texto.text, _vis);
      atualizarOracao(ref);
      if (mounted) {
        Navigator.of(context).pop();
        avisar(
          context,
          _vis == VisibilidadePedido.lideranca
              ? 'Pedido enviado à liderança pastoral. Estamos orando por você.'
              : 'Pedido enviado. A igreja vai orar por você.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, 'Não foi possível enviar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return ConteudoFolha(
      titulo: 'Pedido de oração',
      children: [
        TextField(
          controller: _texto,
          autofocus: true,
          minLines: 4,
          maxLines: 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Pelo que podemos orar?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Espaco.md),
        Text('Quem pode ver', style: context.textos.labelMedium?.copyWith(color: c.textoSecundario)),
        const SizedBox(height: Espaco.xs),
        Material(
          color: c.superficie,
          borderRadius: Raio.cardCompactoBr,
          clipBehavior: Clip.antiAlias,
          child: RadioGroup<VisibilidadePedido>(
            groupValue: _vis,
            onChanged: (x) => setState(() => _vis = x!),
            child: Column(
              children: [
                for (final v in VisibilidadePedido.values)
                  RadioListTile<VisibilidadePedido>(
                    value: v,
                    title: Text(v.rotulo, style: context.textos.bodyLarge),
                    subtitle: Text(v.descricao, style: context.textos.bodySmall),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Espaco.lg),
        FilledButton(
          onPressed: _enviando || _texto.text.trim().isEmpty ? null : _enviar,
          child: Text(_enviando ? 'Enviando…' : 'Enviar pedido'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Testemunho
// ---------------------------------------------------------------------
class CartaoTestemunho extends StatelessWidget {
  final Testemunho testemunho;
  final Widget? rodape;
  const CartaoTestemunho({super.key, required this.testemunho, this.rodape});

  @override
  Widget build(BuildContext context) {
    return Cartao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Autor(autor: testemunho.autor, data: testemunho.criadoEm),
          const SizedBox(height: Espaco.sm),
          Text(testemunho.texto, style: context.textos.bodyLarge),
          const SizedBox(height: Espaco.xs),
          Text(DateFormat("d 'de' MMMM 'de' y", 'pt_BR').format(testemunho.criadoEm), style: context.textos.bodySmall),
          if (rodape != null) ...[const SizedBox(height: Espaco.sm), rodape!],
        ],
      ),
    );
  }
}

/// "Compartilhar testemunho" (novo, ou a partir de um pedido respondido).
Future<void> abrirNovoTestemunho(BuildContext context, {PedidoOracao? pedido}) =>
    mostrarFolha(context, builder: (_) => _FolhaTestemunho(pedido: pedido));

class _FolhaTestemunho extends ConsumerStatefulWidget {
  final PedidoOracao? pedido;
  const _FolhaTestemunho({this.pedido});

  @override
  ConsumerState<_FolhaTestemunho> createState() => _FolhaTestemunhoState();
}

class _FolhaTestemunhoState extends ConsumerState<_FolhaTestemunho> {
  final _texto = TextEditingController();
  late bool _anonimo = widget.pedido?.visibilidade == VisibilidadePedido.anonimo;
  bool _enviando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _enviando = true);
    try {
      await ref
          .read(oracaoServiceProvider)
          .enviarTestemunho(_texto.text, anonimo: _anonimo, pedidoId: widget.pedido?.id);
      atualizarOracao(ref);
      if (mounted) {
        Navigator.of(context).pop();
        avisar(context, 'Testemunho enviado. Ele aparece no mural depois da aprovação da liderança.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, 'Não foi possível enviar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return ConteudoFolha(
      titulo: 'Testemunho',
      children: [
        if (widget.pedido != null) ...[
          Container(
            padding: const EdgeInsets.all(Espaco.sm),
            decoration: BoxDecoration(color: c.chipNeutro, borderRadius: Raio.botaoBr),
            child: Text(
              'Seu pedido: "${widget.pedido!.texto}"',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: context.textos.bodySmall?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: Espaco.sm),
        ],
        TextField(
          controller: _texto,
          autofocus: true,
          minLines: 5,
          maxLines: 12,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Conte o que Deus tem feito na sua vida'),
          onChanged: (_) => setState(() {}),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Publicar sem o meu nome'),
          value: _anonimo,
          onChanged: (v) => setState(() => _anonimo = v),
        ),
        Text(
          'Os testemunhos passam pela liderança antes de aparecer para a igreja.',
          style: context.textos.bodySmall,
        ),
        const SizedBox(height: Espaco.lg),
        FilledButton(
          onPressed: _enviando || _texto.text.trim().isEmpty ? null : _enviar,
          child: Text(_enviando ? 'Enviando…' : 'Enviar testemunho'),
        ),
      ],
    );
  }
}
