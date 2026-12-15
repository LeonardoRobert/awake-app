import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/ui/ui.dart';
import '../../services/versiculo_service.dart';

/// Gera a imagem 1080x1920 (formato stories) do versiculo, com a
/// identidade da Shallom: fundo azul escuro, pomba off-white, texto
/// biblico em italico e a referencia em azul claro.
///
/// Desenhada direto no Canvas (em vez de "fotografar" um widget) pra
/// sair sempre igual, em qualquer tamanho de tela e sem depender da
/// arvore de widgets.
Future<Uint8List> gerarImagemVersiculo(Versiculo v) async {
  const largura = 1080.0;
  const altura = 1920.0;
  const margem = 110.0;

  final gravador = ui.PictureRecorder();
  final canvas = Canvas(gravador, const Rect.fromLTWH(0, 0, largura, altura));

  canvas.drawRect(const Rect.fromLTWH(0, 0, largura, altura), Paint()..color = Paleta.azulEscuro);

  // Pomba (silhueta) tingida de off-white.
  final dadosLogo = await rootBundle.load('assets/images/shallom_pomba_branca.png');
  final codec = await ui.instantiateImageCodec(dadosLogo.buffer.asUint8List(), targetWidth: 220);
  final logo = (await codec.getNextFrame()).image;
  canvas.drawImage(
    logo,
    Offset((largura - logo.width) / 2, 230),
    Paint()..colorFilter = const ColorFilter.mode(Paleta.offWhite, BlendMode.srcIn),
  );

  TextPainter pintor(String texto, TextStyle estilo) => TextPainter(
        text: TextSpan(text: texto, style: estilo),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: largura - margem * 2);

  // Diminui a fonte ate o texto caber no miolo da imagem.
  var tamanho = 84.0;
  late TextPainter corpo;
  while (true) {
    corpo = pintor(
      '“${v.texto}”',
      TextStyle(
        fontFamily: fonteVersiculo,
        fontStyle: FontStyle.italic,
        fontSize: tamanho,
        height: 1.3,
        color: Paleta.offWhite,
      ),
    );
    if (corpo.height <= 900 || tamanho <= 48) break;
    tamanho -= 4;
  }

  final referencia = pintor(
    v.referencia,
    const TextStyle(fontFamily: fonteApp, fontWeight: FontWeight.w700, fontSize: 46, color: Paleta.azulClaro),
  );
  final versao = pintor(
    v.versao,
    TextStyle(fontFamily: fonteApp, fontSize: 32, color: Paleta.azulClaro.withValues(alpha: 0.8), letterSpacing: 2),
  );

  final blocoAltura = corpo.height + 56 + referencia.height + 12 + versao.height;
  var y = (altura - blocoAltura) / 2 + 60;
  corpo.paint(canvas, Offset(margem, y));
  y += corpo.height + 56;
  referencia.paint(canvas, Offset(margem, y));
  y += referencia.height + 12;
  versao.paint(canvas, Offset(margem, y));

  final rodape = pintor(
    'Comunidade Batista Shallom',
    TextStyle(fontFamily: fonteApp, fontSize: 34, color: Paleta.offWhite.withValues(alpha: 0.75)),
  );
  rodape.paint(canvas, Offset(margem, altura - 230));

  final imagem = await gravador.endRecording().toImage(largura.toInt(), altura.toInt());
  final bytes = await imagem.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

String textoCompartilharVersiculo(Versiculo v) => '“${v.texto}”\n\n${v.referencia} (${v.versao})';

/// Bottom sheet de compartilhar: mostra a previa da imagem pros
/// stories e oferece compartilhar a imagem ou copiar o texto.
Future<void> abrirCompartilharVersiculo(BuildContext context, Versiculo v) {
  return mostrarFolha(context, builder: (_) => _FolhaCompartilhar(versiculo: v));
}

class _FolhaCompartilhar extends StatefulWidget {
  final Versiculo versiculo;
  const _FolhaCompartilhar({required this.versiculo});

  @override
  State<_FolhaCompartilhar> createState() => _FolhaCompartilharState();
}

class _FolhaCompartilharState extends State<_FolhaCompartilhar> {
  late final Future<Uint8List> _imagem = gerarImagemVersiculo(widget.versiculo);
  bool _enviando = false;

  Future<void> _compartilharImagem(Uint8List bytes) async {
    setState(() => _enviando = true);
    try {
      await Share.shareXFiles(
        [XFile.fromData(bytes, name: 'versiculo-do-dia.png', mimeType: 'image/png')],
        text: textoCompartilharVersiculo(widget.versiculo),
      );
    } catch (_) {
      if (mounted) avisar(context, 'Não foi possível compartilhar a imagem.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _copiarTexto() async {
    await Clipboard.setData(ClipboardData(text: textoCompartilharVersiculo(widget.versiculo)));
    if (mounted) {
      Navigator.of(context).pop();
      avisar(context, 'Versículo copiado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConteudoFolha(
      titulo: 'Compartilhar versículo',
      children: [
        FutureBuilder<Uint8List>(
          future: _imagem,
          builder: (context, snap) {
            final altura = MediaQuery.of(context).size.height * 0.42;
            return Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Raio.cardCompacto),
                child: SizedBox(
                  height: altura,
                  width: altura * 9 / 16,
                  child: snap.hasData
                      ? Image.memory(snap.data!, fit: BoxFit.cover, semanticLabel: 'Prévia da imagem para stories')
                      : const Esqueleto(raio: 0),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: Espaco.lg),
        FutureBuilder<Uint8List>(
          future: _imagem,
          builder: (context, snap) => FilledButton.icon(
            onPressed: snap.hasData && !_enviando ? () => _compartilharImagem(snap.data!) : null,
            icon: const Icon(Icones.compartilhar, size: 20),
            label: Text(_enviando ? 'Abrindo…' : 'Compartilhar imagem'),
          ),
        ),
        const SizedBox(height: Espaco.xs),
        OutlinedButton(onPressed: _copiarTexto, child: const Text('Copiar texto')),
      ],
    );
  }
}
