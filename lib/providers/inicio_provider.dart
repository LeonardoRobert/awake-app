import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/video_youtube_model.dart';
import '../services/itens_salvos_service.dart';
import '../services/versiculo_service.dart';
import '../services/youtube_service.dart';

final versiculoServiceProvider = Provider((ref) => VersiculoService());
final itensSalvosServiceProvider = Provider((ref) => ItensSalvosService());

/// Versiculo do Dia (NVI).
final versiculoDoDiaProvider = FutureProvider<Versiculo>((ref) {
  return ref.watch(versiculoServiceProvider).buscarDoDia();
});

/// Transmissao ao vivo agora no YouTube (ou null). Nunca da erro pra
/// tela: se a API falhar, simplesmente nao mostra o banner.
final aoVivoProvider = FutureProvider.autoDispose<VideoYoutube?>((ref) async {
  try {
    return await YoutubeService().buscarAoVivo();
  } catch (_) {
    return null;
  }
});

/// Itens salvos da pessoa, por tipo ('versiculo' | 'culto').
final itensSalvosProvider = FutureProvider.family<List<ItemSalvo>, String>((ref, tipo) {
  return ref.watch(itensSalvosServiceProvider).listar(tipo: tipo);
});
