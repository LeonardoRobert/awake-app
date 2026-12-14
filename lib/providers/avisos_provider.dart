import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/aviso_model.dart';
import '../services/avisos_service.dart';
import 'auth_provider.dart';

final avisosServiceProvider = Provider((ref) => AvisosService());

/// Feed de avisos (o que a pessoa pode ver). Recarrega ao trocar de conta.
final feedAvisosProvider = FutureProvider<List<Aviso>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(avisosServiceProvider).feed();
});

final avisoDetalheProvider = FutureProvider.autoDispose.family<Aviso?, String>((ref, id) {
  return ref.watch(avisosServiceProvider).detalhe(id);
});

final comentariosProvider = FutureProvider.autoDispose.family<List<ComentarioAviso>, String>((ref, avisoId) {
  return ref.watch(avisosServiceProvider).comentarios(avisoId);
});

final publicosDisponiveisProvider = FutureProvider<PublicosDisponiveis>((ref) async {
  ref.watch(authStateProvider);
  try {
    return await ref.watch(avisosServiceProvider).publicosDisponiveis();
  } catch (_) {
    return const PublicosDisponiveis();
  }
});

final preferenciasNotificacaoProvider = FutureProvider.autoDispose<PreferenciasNotificacao>((ref) {
  return ref.watch(avisosServiceProvider).preferencias();
});

/// Atualiza o feed e o detalhe de um aviso depois de uma acao.
void atualizarAviso(WidgetRef ref, String id) {
  ref.invalidate(feedAvisosProvider);
  ref.invalidate(avisoDetalheProvider(id));
}
