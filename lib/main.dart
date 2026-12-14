import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'providers/theme_provider.dart';
import 'services/notification_service.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
      }
    };
  }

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
