import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import '../core/theme/app_tokens.dart';

/// Player embutido na versao web: um iframe oficial do YouTube dentro
/// da pagina (HtmlElementView).
class PlayerYoutube extends StatefulWidget {
  final String videoId;
  const PlayerYoutube({super.key, required this.videoId});

  @override
  State<PlayerYoutube> createState() => _PlayerYoutubeState();
}

final _registrados = <String>{};

class _PlayerYoutubeState extends State<PlayerYoutube> {
  late final String _tipoView = 'youtube-player-${widget.videoId}';

  @override
  void initState() {
    super.initState();
    if (_registrados.add(_tipoView)) {
      ui_web.platformViewRegistry.registerViewFactory(_tipoView, (int _) {
        final iframe = web.HTMLIFrameElement()
          ..src = 'https://www.youtube.com/embed/${widget.videoId}?playsinline=1&rel=0&modestbranding=1'
          ..title = 'Culto'
          ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
          ..allowFullscreen = true
          ..referrerPolicy = 'strict-origin-when-cross-origin';
        iframe.style
          ..border = '0'
          ..width = '100%'
          ..height = '100%';
        return iframe;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(color: Paleta.azulEscuro, child: HtmlElementView(viewType: _tipoView)),
    );
  }
}
