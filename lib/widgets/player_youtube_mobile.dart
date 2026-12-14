import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/theme/app_tokens.dart';

/// Player embutido no app (Android/iOS).
///
/// Carrega o iframe oficial do YouTube via HTML com uma URL base (em vez
/// de abrir /embed direto): o YouTube passou a exigir um "Referer"
/// valido nos players embutidos -- sem isso aparece o erro 153
/// ("configuracao do player") em varios aparelhos Android.
class PlayerYoutube extends StatefulWidget {
  final String videoId;
  const PlayerYoutube({super.key, required this.videoId});

  @override
  State<PlayerYoutube> createState() => _PlayerYoutubeState();
}

class _PlayerYoutubeState extends State<PlayerYoutube> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Paleta.azulEscuro)
    ..loadHtmlString(_html(widget.videoId), baseUrl: 'https://leonardorobert.github.io');

  static String _html(String id) => '''
<!doctype html>
<html><head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<style>html,body{margin:0;padding:0;height:100%;background:#0C192E;overflow:hidden}
iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style>
</head><body>
<iframe src="https://www.youtube.com/embed/$id?playsinline=1&rel=0&modestbranding=1"
  title="Culto" referrerpolicy="strict-origin-when-cross-origin"
  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
  allowfullscreen></iframe>
</body></html>''';

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(color: Paleta.azulEscuro, child: WebViewWidget(controller: _controller)),
    );
  }
}
