import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/aviso_model.dart';
import '../../providers/avisos_provider.dart';

/// Emojis rapidos da barra de reacoes (o "+" abre o teclado do celular).
const emojisRapidos = ['🙏', '❤️', '🙌', '😂', '😮', '👍'];

/// Estilo pra emoji: sempre TEXTO Unicode com a fonte de emoji do
/// proprio aparelho (iPhone ve emoji de iPhone, Xiaomi ve o da Xiaomi...).
TextStyle estiloEmoji(double tamanho) => TextStyle(
      fontSize: tamanho,
      height: 1.1,
      fontFamilyFallback: fontesEmojiSistema,
    );

/// "agora", "há 5 min", "há 2h", "ontem", "há 3 dias", "12/11".
String tempoRelativo(DateTime d) {
  final dif = DateTime.now().difference(d);
  if (dif.inMinutes < 1) return 'agora';
  if (dif.inMinutes < 60) return 'há ${dif.inMinutes} min';
  if (dif.inHours < 24) return 'há ${dif.inHours}h';
  if (dif.inDays == 1) return 'ontem';
  if (dif.inDays < 7) return 'há ${dif.inDays} dias';
  return DateFormat(d.year == DateTime.now().year ? 'dd/MM' : 'dd/MM/yy').format(d);
}

/// Primeiro "caractere visivel" do texto, se for um emoji.
String? extrairEmoji(String texto) {
  final t = texto.trim();
  if (t.isEmpty) return null;
  final primeiro = t.characters.first;
  final ehEmoji = primeiro.runes.any((r) =>
      r >= 0x1F000 ||
      (r >= 0x2600 && r <= 0x27BF) ||
      (r >= 0x2190 && r <= 0x21FF) ||
      (r >= 0x2300 && r <= 0x23FF) ||
      (r >= 0x2B00 && r <= 0x2BFF) ||
      (r >= 0x25A0 && r <= 0x25FF) ||
      r == 0x203C ||
      r == 0x2049 ||
      r == 0x2122 ||
      r == 0x2139 ||
      r == 0x00A9 ||
      r == 0x00AE ||
      r == 0x3030 ||
      r == 0x303D);
  return ehEmoji ? primeiro : null;
}

// ---------------------------------------------------------------------
// Barra de reacoes (estilo WhatsApp)
// ---------------------------------------------------------------------

/// Abre a barra de reacoes perto de [posicao] (ponto do toque, em
/// coordenadas globais). Devolve o emoji escolhido, '' pra remover a
/// reacao atual, ou null se fechou sem escolher.
Future<String?> mostrarBarraReacoes(BuildContext context, {required Offset posicao, String? atual}) async {
  HapticFeedback.mediumImpact();
  final escolha = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar reações',
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, __) => _BarraReacoes(posicao: posicao, atual: atual),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(anim), child: child),
    ),
  );
  if (escolha == '+' && context.mounted) {
    final digitado = await _pedirEmojiDoTeclado(context);
    if (digitado == null) return null;
    return digitado == atual ? '' : digitado;
  }
  if (escolha == null) return null;
  return escolha == atual ? '' : escolha;
}

class _BarraReacoes extends StatelessWidget {
  final Offset posicao;
  final String? atual;
  const _BarraReacoes({required this.posicao, this.atual});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final tela = MediaQuery.of(context).size;
    const largura = 7 * 48.0 + 16;
    final esquerda = (posicao.dx - largura / 2).clamp(12.0, tela.width - largura - 12.0);
    final topo = (posicao.dy - 76).clamp(MediaQuery.of(context).padding.top + 8, tela.height - 80);

    return Stack(
      children: [
        Positioned(
          left: esquerda,
          top: topo,
          child: Material(
            color: c.superficieElevada,
            elevation: 6,
            shadowColor: Paleta.azulEscuro.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(Raio.chip),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espaco.xs, vertical: Espaco.xxs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final e in emojisRapidos)
                    _BotaoEmoji(emoji: e, selecionado: e == atual, onTap: () => Navigator.of(context).pop(e)),
                  Semantics(
                    button: true,
                    label: 'Escolher outro emoji',
                    child: InkResponse(
                      onTap: () => Navigator.of(context).pop('+'),
                      radius: 24,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(color: c.chipNeutro, shape: BoxShape.circle),
                            child: Icon(Icones.mais, size: 18, color: c.textoPrimario),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BotaoEmoji extends StatelessWidget {
  final String emoji;
  final bool selecionado;
  final VoidCallback onTap;
  const _BotaoEmoji({required this.emoji, required this.selecionado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selecionado,
      label: 'Reagir com $emoji',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: selecionado ? BoxDecoration(color: context.cores.destaqueSuave, shape: BoxShape.circle) : null,
          child: Text(emoji, style: estiloEmoji(26)),
        ),
      ),
    );
  }
}

/// "+": abre um campo com o teclado do celular pra escolher qualquer
/// emoji (o proprio teclado tem o botao de emojis).
Future<String?> _pedirEmojiDoTeclado(BuildContext context) {
  return mostrarFolha<String>(context, builder: (ctx) => const _FolhaEmojiTeclado());
}

class _FolhaEmojiTeclado extends StatefulWidget {
  const _FolhaEmojiTeclado();

  @override
  State<_FolhaEmojiTeclado> createState() => _FolhaEmojiTecladoState();
}

class _FolhaEmojiTecladoState extends State<_FolhaEmojiTeclado> {
  final _ctrl = TextEditingController();
  bool _invalido = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _aoDigitar(String v) {
    if (v.isEmpty) return;
    final emoji = extrairEmoji(v);
    if (emoji != null) {
      Navigator.of(context).pop(emoji);
    } else {
      setState(() => _invalido = true);
      _ctrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConteudoFolha(
      titulo: 'Escolha um emoji',
      children: [
        Text(
          'Toque no botão de emoji do seu teclado e escolha qualquer um.',
          style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
        ),
        const SizedBox(height: Espaco.md),
        TextField(
          controller: _ctrl,
          autofocus: true,
          textAlign: TextAlign.center,
          style: estiloEmoji(36),
          decoration: InputDecoration(
            hintText: '🙂',
            hintStyle: estiloEmoji(36).copyWith(color: context.cores.textoSecundario.withValues(alpha: 0.4)),
            errorText: _invalido ? 'Escolha um emoji.' : null,
          ),
          onChanged: _aoDigitar,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Reacoes agrupadas (embaixo do aviso / comentario)
// ---------------------------------------------------------------------
class ReacoesAgrupadas extends StatelessWidget {
  final List<ReacaoResumo> reacoes;
  final String? minhaReacao;
  final VoidCallback onVerQuem;
  final bool compacto;
  const ReacoesAgrupadas({
    super.key,
    required this.reacoes,
    this.minhaReacao,
    required this.onVerQuem,
    this.compacto = false,
  });

  @override
  Widget build(BuildContext context) {
    if (reacoes.isEmpty) return const SizedBox.shrink();
    final c = context.cores;
    final total = reacoes.fold<int>(0, (s, r) => s + r.total);
    return Semantics(
      button: true,
      label: '$total reações. Ver quem reagiu',
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final r in reacoes)
            InkWell(
              onTap: onVerQuem,
              borderRadius: BorderRadius.circular(Raio.chip),
              child: Container(
                constraints: BoxConstraints(minHeight: compacto ? 28 : 32),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: r.emoji == minhaReacao ? c.destaqueSuave : c.chipNeutro,
                  borderRadius: BorderRadius.circular(Raio.chip),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(r.emoji, style: estiloEmoji(compacto ? 14 : 16)),
                      const SizedBox(width: 4),
                      Text(
                        '${r.total}',
                        style: context.textos.labelMedium?.copyWith(
                          color: r.emoji == minhaReacao ? c.sobreDestaqueSuave : c.textoPrimario,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bottom sheet "Quem reagiu".
Future<void> mostrarQuemReagiu(BuildContext context, WidgetRef ref, {required bool comentario, required String id}) {
  return mostrarFolha(
    context,
    builder: (_) => FutureBuilder<List<PessoaReacao>>(
      future: ref.read(avisosServiceProvider).quemReagiu(comentario: comentario, id: id),
      builder: (context, snap) {
        final pessoas = snap.data ?? const <PessoaReacao>[];
        return ConteudoFolha(
          titulo: 'Reações',
          children: [
            if (!snap.hasData && !snap.hasError) const EsqueletoLista(itens: 3),
            if (snap.hasError) const Text('Não foi possível carregar agora.'),
            for (final p in pessoas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Espaco.xs),
                child: Row(
                  children: [
                    Avatar(nome: p.nome, fotoUrl: p.fotoUrl, tamanho: 36),
                    const SizedBox(width: Espaco.sm),
                    Expanded(child: Text(p.nome, style: context.textos.bodyLarge)),
                    Text(p.emoji, style: estiloEmoji(22)),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------
// Card do aviso (feed)
// ---------------------------------------------------------------------
class CartaoAviso extends ConsumerWidget {
  final Aviso aviso;
  final bool resumido;
  const CartaoAviso({super.key, required this.aviso, this.resumido = true});

  Future<void> _reagir(BuildContext context, WidgetRef ref, Offset posicao) async {
    final escolha = await mostrarBarraReacoes(context, posicao: posicao, atual: aviso.minhaReacao);
    if (escolha == null) return;
    try {
      await ref.read(avisosServiceProvider).reagirAviso(aviso.id, escolha.isEmpty ? null : escolha);
      atualizarAviso(ref, aviso.id);
    } catch (e) {
      if (context.mounted) avisar(context, 'Não foi possível reagir: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.cores;
    Offset ultimoToque = Offset.zero;

    return GestureDetector(
      onLongPressStart: (d) => _reagir(context, ref, d.globalPosition),
      onTapDown: (d) => ultimoToque = d.globalPosition,
      child: Cartao(
        padding: const EdgeInsets.fromLTRB(Espaco.md, Espaco.md, Espaco.md, Espaco.xs),
        onTap: resumido ? () => context.push('/avisos/${aviso.id}') : null,
        rotuloSemantico: '${aviso.lido ? '' : 'Não lido. '}Aviso de ${aviso.autor.nome}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CabecalhoAviso(aviso: aviso),
            const SizedBox(height: Espaco.sm),
            if (aviso.titulo != null) ...[
              Text(aviso.titulo!, style: context.textos.titleMedium),
              const SizedBox(height: Espaco.xxs),
            ],
            Text(
              aviso.texto,
              style: context.textos.bodyLarge,
              maxLines: resumido ? 6 : null,
              overflow: resumido ? TextOverflow.ellipsis : null,
            ),
            if (aviso.imagemUrl != null) ...[
              const SizedBox(height: Espaco.sm),
              ClipRRect(
                borderRadius: Raio.cardCompactoBr,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: resumido ? 320 : 600),
                  child: Image.network(
                    aviso.imagemUrl!,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    loadingBuilder: (_, child, p) =>
                        p == null ? child : const AspectRatio(aspectRatio: 4 / 3, child: Esqueleto(raio: 0)),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            if (aviso.linkUrl != null) ...[
              const SizedBox(height: Espaco.sm),
              LinkAviso(url: aviso.linkUrl!),
            ],
            if (aviso.reacoes.isNotEmpty) ...[
              const SizedBox(height: Espaco.sm),
              ReacoesAgrupadas(
                reacoes: aviso.reacoes,
                minhaReacao: aviso.minhaReacao,
                onVerQuem: () => mostrarQuemReagiu(context, ref, comentario: false, id: aviso.id),
              ),
            ],
            Row(
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: c.textoSecundario, padding: const EdgeInsets.only(right: Espaco.sm)),
                  onPressed: () => _reagir(context, ref, ultimoToque),
                  icon: aviso.minhaReacao != null
                      ? Text(aviso.minhaReacao!, style: estiloEmoji(18))
                      : const Icon(Icones.reagir, size: 20),
                  label: Text(aviso.minhaReacao != null ? 'Reagiu' : 'Reagir'),
                ),
                const Spacer(),
                if (aviso.comentariosAtivos || aviso.totalComentarios > 0)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: c.textoSecundario),
                    onPressed: resumido ? () => context.push('/avisos/${aviso.id}') : null,
                    child: Text(
                      aviso.totalComentarios == 0
                          ? 'Comentar'
                          : '${aviso.totalComentarios} ${aviso.totalComentarios == 1 ? 'comentário' : 'comentários'}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar, nome, publico (tag), tempo e indicador de nao lido/fixado.
class CabecalhoAviso extends StatelessWidget {
  final Aviso aviso;
  const CabecalhoAviso({super.key, required this.aviso});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final rotulos = aviso.rotulosPublico;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Avatar(nome: aviso.autor.nome, fotoUrl: aviso.autor.fotoUrl, tamanho: 40),
        const SizedBox(width: Espaco.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      aviso.autor.nome,
                      style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('· ${tempoRelativo(aviso.criadoEm)}', style: context.textos.bodySmall),
                ],
              ),
              const SizedBox(height: Espaco.xxs),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (aviso.fixado) const Tag('Fixado', neutra: true),
                  for (final r in rotulos.take(3)) Tag(r),
                  if (rotulos.length > 3) Tag('+${rotulos.length - 3}', neutra: true),
                ],
              ),
            ],
          ),
        ),
        if (!aviso.lido)
          Padding(
            padding: const EdgeInsets.only(left: Espaco.xs, top: 6),
            child: Semantics(
              label: 'Não lido',
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: c.destaque, shape: BoxShape.circle),
              ),
            ),
          ),
      ],
    );
  }
}

class LinkAviso extends StatelessWidget {
  final String url;
  const LinkAviso({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final uri = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
    return Material(
      color: c.chipNeutro,
      borderRadius: Raio.botaoBr,
      child: InkWell(
        borderRadius: Raio.botaoBr,
        onTap: uri == null ? null : () => launchUrl(uri, mode: LaunchMode.externalApplication),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaco.sm, vertical: Espaco.sm),
          child: Row(
            children: [
              Icon(Icones.linkExterno, size: 18, color: c.textoPrimario),
              const SizedBox(width: Espaco.xs),
              Expanded(
                child: Text(
                  uri?.host.isNotEmpty == true ? uri!.host.replaceFirst('www.', '') : url,
                  style: context.textos.labelMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Enviar no WhatsApp
// ---------------------------------------------------------------------
const _urlApp = 'https://leonardorobert.github.io/awake-app/app/#';

/// Texto formatado pro WhatsApp: titulo em negrito, texto, link e o
/// link pra abrir o aviso no app.
String textoAvisoWhatsApp(Aviso a) {
  final b = StringBuffer();
  if (a.titulo != null) b.writeln('*${a.titulo}*\n');
  b.writeln(a.texto.trim());
  if (a.linkUrl != null) b.writeln('\n${a.linkUrl}');
  b.write('\n_Ver no app da Shallom:_ $_urlApp/avisos/${a.id}');
  return b.toString();
}

/// Compartilha texto + imagem pelo menu nativo (o lider escolhe o
/// WhatsApp e os grupos). Se o aparelho nao suportar envio de arquivo,
/// abre o WhatsApp com o texto pronto e avisa pra anexar a imagem.
Future<void> enviarAvisoNoWhatsApp(BuildContext context, Aviso a) async {
  final texto = textoAvisoWhatsApp(a);
  try {
    if (a.imagemUrl == null) {
      final r = await Share.share(texto);
      if (r.status != ShareResultStatus.unavailable) return;
    } else {
      final resp = await http.get(Uri.parse(a.imagemUrl!));
      final ext = a.imagemUrl!.toLowerCase().contains('.png') ? 'png' : 'jpg';
      final arquivo = XFile.fromData(
        resp.bodyBytes,
        name: 'aviso.$ext',
        mimeType: ext == 'png' ? 'image/png' : 'image/jpeg',
      );
      final r = await Share.shareXFiles([arquivo], text: texto);
      if (r.status != ShareResultStatus.unavailable) return;
    }
  } catch (_) {/* cai no plano B abaixo */}

  // Plano B: wa.me com o texto ja preenchido.
  await launchUrl(
    Uri.parse('https://wa.me/?text=${Uri.encodeComponent(texto)}'),
    mode: LaunchMode.externalApplication,
  );
  if (context.mounted && a.imagemUrl != null) {
    avisar(
      context,
      kIsWeb
          ? 'A imagem foi baixada. Anexe ela manualmente na conversa do WhatsApp.'
          : 'Seu aparelho não enviou a imagem junto. Anexe ela manualmente no WhatsApp.',
    );
  }
}
