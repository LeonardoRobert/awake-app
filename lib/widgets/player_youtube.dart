/// Player do YouTube embutido (16:9), usado na tela do culto.
/// - Android/iOS: WebView (player_youtube_mobile.dart)
/// - Web: iframe de verdade (player_youtube_web.dart)
library;

export 'player_youtube_mobile.dart' if (dart.library.js_interop) 'player_youtube_web.dart';
