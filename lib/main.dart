import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'core/url_navegador.dart';
import 'providers/theme_provider.dart';
import 'services/notification_service.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Link de "Esqueci minha senha": precisa ser lido ANTES do Supabase,
  // que consome o "#access_token=...&type=recovery" e limpa o endereco.
  if (kIsWeb) {
    final base = Uri.base;
    recuperacaoSenhaPendente =
        base.fragment.contains('type=recovery') || base.queryParameters['type'] == 'recovery';
  }

  await SupabaseService.initialize();
  await NotificationService.initialize();
  await initializeDateFormatting('pt_BR', null);

  runApp(const ProviderScope(child: AwakeApp()));
}

class AwakeApp extends ConsumerStatefulWidget {
  const AwakeApp({super.key});

  @override
  ConsumerState<AwakeApp> createState() => _AwakeAppState();
}

class _AwakeAppState extends ConsumerState<AwakeApp> {
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    // Quando a pessoa clica no link de recuperacao de senha do e-mail,
    // o Supabase dispara esse evento -- a gente aproveita pra levar
    // direto pra tela de definir a nova senha.
    _authSub = SupabaseService.client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        ref.read(routerProvider).go('/redefinir-senha');
      }
    });

    // Tocar numa notificacao abre o aviso / evento correspondente.
    NotificationService.aoTocar = (dados) {
      final router = ref.read(routerProvider);
      final tipo = dados['tipo'];
      if (tipo == 'aviso' && dados['aviso_id'] != null) {
        router.push('/avisos/${dados['aviso_id']}');
      } else if (tipo == 'novo_evento' && dados['evento_id'] != null) {
        router.push('/eventos/${dados['evento_id']}');
      } else if (tipo == 'disponibilidade' && dados['ministerio'] != null) {
        router.push('/disponibilidade/${dados['ministerio']}?ano=${dados['ano']}&mes=${dados['mes']}');
      }
    };

    _processarLinkDeRecuperacao();
  }

  /// Link do e-mail "Redefinir senha" (versao web):
  ///   .../awake-app/app/?token_hash=XXX&type=recovery
  /// O token vem no proprio link, entao funciona em QUALQUER aparelho ou
  /// navegador -- diferente do fluxo padrao (PKCE), que so funcionava no
  /// mesmo aparelho que pediu a redefinicao (pedia no app Android, abria
  /// no navegador e falhava). Ao validar, o Supabase dispara
  /// passwordRecovery e o listener acima leva pra "Nova senha".
  Future<void> _processarLinkDeRecuperacao() async {
    if (!kIsWeb) return;
    final params = Uri.base.queryParameters;
    final tokenHash = params['token_hash'];
    if (tokenHash == null || params['type'] != 'recovery') return;

    // Token e' de uso unico: tira da barra de endereco pra recarregar a
    // pagina nao tentar usar de novo.
    limparQueryDaUrl();
    try {
      await SupabaseService.client.auth.verifyOTP(tokenHash: tokenHash, type: OtpType.recovery);
    } catch (_) {
      ref.read(routerProvider).go('/login');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mensageiro.currentState?.showSnackBar(const SnackBar(
          content: Text('Esse link de redefinição expirou ou já foi usado. Peça um novo em "Esqueci minha senha".'),
          duration: Duration(seconds: 8),
        ));
      });
    }
  }

  final _mensageiro = GlobalKey<ScaffoldMessengerState>();

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final preferenciaTema = ref.watch(themeModeProvider);

    // Visual unico pra todo mundo (a identidade Awake amarela acabou
    // no redesign). Padrao: segue o modo do sistema; a pessoa pode
    // fixar Claro/Escuro em Perfil > Configuracoes > Aparencia.
    return MaterialApp.router(
      title: 'Shallom',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _mensageiro,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: preferenciaTema.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 250),
      // Sem isso, os componentes prontos do proprio Flutter (calendario
      // do seletor de data, seletor de hora, etc) aparecem em ingles
      // por padrao, mesmo com o resto do app em portugues.
      locale: const Locale('pt', 'BR'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR')],
      routerConfig: router,
    );
  }
}
