import 'package:web/web.dart' as web;

void limparQueryDaUrl() {
  final l = web.window.location;
  web.window.history.replaceState(null, '', '${l.pathname}${l.hash}');
}
