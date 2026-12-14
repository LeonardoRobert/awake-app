import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/oracao_model.dart';
import '../services/oracao_service.dart';

final oracaoServiceProvider = Provider((ref) => OracaoService());

final muralPedidosProvider = FutureProvider.autoDispose<List<PedidoOracao>>((ref) {
  return ref.watch(oracaoServiceProvider).mural();
});

final meusPedidosProvider = FutureProvider.autoDispose<List<PedidoOracao>>((ref) {
  return ref.watch(oracaoServiceProvider).meusPedidos();
});

final muralTestemunhosProvider = FutureProvider.autoDispose<List<Testemunho>>((ref) {
  return ref.watch(oracaoServiceProvider).muralTestemunhos();
});

final testemunhosPendentesProvider = FutureProvider.autoDispose<List<Testemunho>>((ref) {
  return ref.watch(oracaoServiceProvider).testemunhosPendentes();
});

final denunciasPendentesProvider = FutureProvider.autoDispose<List<DenunciaComentario>>((ref) {
  return ref.watch(oracaoServiceProvider).denunciasPendentes();
});

final ministeriosAdminProvider = FutureProvider.autoDispose<List<EquipeAdmin>>((ref) {
  return ref.watch(oracaoServiceProvider).ministerios();
});

final gruposAdminProvider = FutureProvider.autoDispose<List<EquipeAdmin>>((ref) {
  return ref.watch(oracaoServiceProvider).grupos();
});

void atualizarOracao(WidgetRef ref) {
  ref.invalidate(muralPedidosProvider);
  ref.invalidate(meusPedidosProvider);
  ref.invalidate(muralTestemunhosProvider);
}
