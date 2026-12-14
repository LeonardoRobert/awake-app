import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import '../core/env.dart';

/// Encapsula a integracao com o OneSignal para push notifications.
///
/// Push e usado para: novos avisos, comentarios nos meus avisos, novos
/// eventos no calendario e lembrete de escala.
///
/// NOTA WEB: o SDK do OneSignal usado aqui e voltado para Android/iOS
/// nativos. Na versao web do app (PWA), ele e simplesmente desligado por
/// enquanto -- push notification no navegador (Web Push) e uma
/// configuracao a parte, que podemos implementar depois se for
/// necessario.
class NotificationService {
  /// Chamado quando a pessoa toca numa notificacao, com os "dados" que o
  /// banco mandou (ex: {tipo: 'aviso', aviso_id: ...}). Definido em
  /// main.dart (precisa do router). Se o toque chegar antes disso (app
  /// aberto pela propria notificacao), fica guardado em [_pendente].
  static void Function(Map<String, dynamic> dados)? _aoTocar;
  static Map<String, dynamic>? _pendente;

  static set aoTocar(void Function(Map<String, dynamic> dados) f) {
    _aoTocar = f;
    final p = _pendente;
    if (p != null) {
      _pendente = null;
      f(p);
    }
  }

  static Future<void> initialize() async {
    if (kIsWeb) return;
    OneSignal.initialize(Env.oneSignalAppId);
    OneSignal.Notifications.addClickListener((evento) {
      final dados = evento.notification.additionalData?.cast<String, dynamic>();
      if (dados == null) return;
      if (_aoTocar != null) {
        _aoTocar!(dados);
      } else {
        _pendente = dados;
      }
    });
    await OneSignal.Notifications.requestPermission(true);
  }

  static Future<void> loginUser(String supabaseUserId) async {
    if (kIsWeb) return;
    await OneSignal.login(supabaseUserId);
  }

  static Future<void> logoutUser() async {
    if (kIsWeb) return;
    await OneSignal.logout();
  }
}
