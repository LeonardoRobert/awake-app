import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/event_model.dart';
import '../models/shift_model.dart';
import '../models/treinamento_model.dart';
import '../models/video_youtube_model.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/redefinir_senha_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/termos_screen.dart';
import '../screens/calendar/admin_calendario_screen.dart';
import '../screens/financeiro/admin_financeiro_screen.dart';
import '../screens/calendar/escala_grade_screen.dart';
import '../screens/calendar/event_detail_screen.dart';
import '../screens/calendar/event_form_screen.dart';
import '../screens/financeiro/financeiro_screen.dart';
import '../screens/avisos/aviso_detalhe_screen.dart';
import '../screens/escalas/disponibilidade_screen.dart';
import '../screens/explorar/culto_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/training/treinamento_detail_screen.dart';
import '../screens/training/treinamento_form_screen.dart';
import '../screens/training/treinamentos_screen.dart';
import '../screens/volunteering/checkin_scanner_screen.dart';
import '../screens/volunteering/leader_shift_detail_screen.dart';
import '../screens/volunteering/my_qrcode_screen.dart';
import '../screens/volunteering/shift_form_screen.dart';

/// Ouvinte simples que permite ao GoRouter reagir a mudancas
/// no estado de autenticacao do Supabase.
class _AuthChangeNotifier extends ChangeNotifier {
  _AuthChangeNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
  }
}

/// true quando o app (versao web) foi aberto pelo link de "Esqueci minha
/// senha". Definido em main.dart ANTES do Supabase ler e limpar o link.
/// Enquanto for true, a pessoa fica na tela "Nova senha" -- nao depende
/// de evento nenhum (o evento passwordRecovery chegava antes da
/// navegacao estar pronta e era atropelado pela rota inicial).
bool recuperacaoSenhaPendente = false;

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = _AuthChangeNotifier(ref);

  return GoRouter(
    initialLocation: recuperacaoSenhaPendente ? '/redefinir-senha' : '/',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      // Volta do link de e-mail (fluxo implicito): o "#access_token=..."
      // nao e' rota. O Supabase ja leu a sessao dele; o evento
      // passwordRecovery (main.dart) leva pra /redefinir-senha.
      if (state.uri.toString().contains('access_token=')) {
        return recuperacaoSenhaPendente ? '/redefinir-senha' : '/';
      }
      if (recuperacaoSenhaPendente && state.matchedLocation != '/redefinir-senha') {
        return '/redefinir-senha';
      }

      final session = ref.read(authStateProvider).value?.session;
      final isLoggedIn = session != null;
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/cadastro' ||
          state.matchedLocation == '/redefinir-senha';
      // /termos precisa ficar acessivel mesmo SEM login (a pessoa pode
      // querer ler os termos durante o proprio cadastro, antes de ter
      // sessao) -- mas nao faz parte de isAuthRoute pra nao disparar o
      // redirect de "afasta gente logada dessas rotas" la embaixo (o
      // link em profile_screen.dart usa /termos com a pessoa ja logada).
      final isRotaPublica = isAuthRoute || state.matchedLocation == '/termos';

      // Sem login: vai pro login lembrando pra onde a pessoa queria ir
      // (ex: link da escala mandado no WhatsApp), e volta pra la depois.
      if (!isLoggedIn && !isRotaPublica) {
        final destino = state.uri.toString();
        return destino == '/' ? '/login' : '/login?de=${Uri.encodeComponent(destino)}';
      }
      if (isLoggedIn && isAuthRoute && state.matchedLocation != '/redefinir-senha') {
        final de = state.uri.queryParameters['de'];
        return (de != null && de.startsWith('/') && !de.startsWith('/login')) ? de : '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/cadastro', builder: (context, state) => const SignupScreen()),
      GoRoute(
        path: '/redefinir-senha',
        builder: (context, state) => const RedefinirSenhaScreen(),
      ),
      GoRoute(path: '/termos', builder: (context, state) => const TermosScreen()),
      GoRoute(path: '/financeiro', builder: (context, state) => const FinanceiroScreen()),
      GoRoute(path: '/', builder: (context, state) => const HomeShell()),
      // Perfil abre pelo avatar no header de qualquer aba.
      GoRoute(path: '/perfil', builder: (context, state) => const ProfileScreen()),
      // Aviso aberto (feed, notificacao ou link vindo do WhatsApp).
      GoRoute(
        path: '/avisos/:id',
        builder: (context, state) => AvisoDetalheScreen(avisoId: state.pathParameters['id']!),
      ),
      // Disponibilidade na Escala de Servico (link que o lider manda no
      // grupo do WhatsApp): /disponibilidade/louvor?ano=2027&mes=1
      GoRoute(
        path: '/disponibilidade/:ministerio',
        builder: (context, state) {
          final agora = DateTime.now();
          final q = state.uri.queryParameters;
          return DisponibilidadeScreen(
            ministerio: state.pathParameters['ministerio']!,
            ano: int.tryParse(q['ano'] ?? '') ?? agora.year,
            mes: (int.tryParse(q['mes'] ?? '') ?? agora.month).clamp(1, 12),
          );
        },
      ),
      // Culto (video do YouTube): player + Sobre + Minhas anotacoes.
      GoRoute(
        path: '/culto/:id',
        builder: (context, state) => CultoScreen(
          videoId: state.pathParameters['id']!,
          video: state.extra is VideoYoutube ? state.extra as VideoYoutube : null,
          abrirAnotacoes: state.uri.queryParameters['aba'] == 'anotacoes',
        ),
      ),
      GoRoute(
        path: '/admin/calendario',
        builder: (context, state) => const AdminCalendarioScreen(),
      ),
      GoRoute(
        path: '/admin/financeiro',
        builder: (context, state) => const AdminFinanceiroScreen(),
      ),
      GoRoute(
        path: '/eventos/novo',
        builder: (context, state) {
          final dataParam = state.uri.queryParameters['data'];
          final extra = state.extra;
          if (extra is EdicaoOcorrenciaUnica) {
            return EventFormScreen(
              eventoParaEditar: extra.evento,
              ocorrenciaUnica: extra.dataOcorrencia,
            );
          }
          return EventFormScreen(
            eventoParaEditar: extra as EventModel?,
            dataInicial: dataParam != null ? DateTime.tryParse(dataParam) : null,
          );
        },
      ),
      GoRoute(
        path: '/eventos/:id',
        builder: (context, state) => EventDetailScreen(
          eventId: state.pathParameters['id']!,
          occurrenceDate: state.extra as DateTime?,
        ),
      ),
      GoRoute(
        path: '/escala-grade/:ministerio',
        builder: (context, state) {
          final anoParam = state.uri.queryParameters['ano'];
          final mesParam = state.uri.queryParameters['mes'];
          return EscalaGradeScreen(
            ministerio: state.pathParameters['ministerio']!,
            anoInicial: anoParam != null ? int.tryParse(anoParam) : null,
            mesInicial: mesParam != null ? int.tryParse(mesParam) : null,
          );
        },
      ),
      GoRoute(
        path: '/escalas/nova',
        builder: (context, state) =>
            ShiftFormScreen(shiftParaEditar: state.extra as ShiftModel?),
      ),
      GoRoute(
        path: '/escalas/:id/inscritos',
        builder: (context, state) => LeaderShiftDetailScreen(
          escalaId: state.pathParameters['id']!,
          data: state.extra as DateTime,
        ),
      ),
      GoRoute(
        path: '/checkin',
        builder: (context, state) => const CheckinScannerScreen(),
      ),
      GoRoute(
        path: '/meu-qrcode',
        builder: (context, state) => const MyQrCodeScreen(),
      ),
      GoRoute(
        path: '/treinamentos',
        builder: (context, state) => const TreinamentosScreen(),
      ),
      GoRoute(
        path: '/treinamentos/novo',
        builder: (context, state) =>
            TreinamentoFormScreen(treinamentoParaEditar: state.extra as TreinamentoModel?),
      ),
      GoRoute(
        path: '/treinamentos/detalhe',
        builder: (context, state) =>
            TreinamentoDetailScreen(treinamento: state.extra as TreinamentoModel),
      ),
    ],
  );
});