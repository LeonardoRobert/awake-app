/// Limpa a query (?token_hash=...) da barra de endereco na versao web,
/// sem recarregar a pagina. No app Android/iOS nao faz nada.
library;

export 'url_navegador_stub.dart' if (dart.library.js_interop) 'url_navegador_web.dart';
