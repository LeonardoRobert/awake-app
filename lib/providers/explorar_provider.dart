import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/culto_model.dart';
import '../models/video_youtube_model.dart';
import '../services/cultos_service.dart';
import '../services/video_material_service.dart';
import '../services/youtube_service.dart';

final cultosServiceProvider = Provider((ref) => CultosService());
final _youtubeProvider = Provider((ref) => YoutubeService());

final regrasCategoriaProvider = FutureProvider<List<RegraCategoria>>((ref) {
  return ref.watch(cultosServiceProvider).listarRegras();
});

class EstadoCultos {
  final List<Culto> cultos;
  final String? proximaPagina;
  final bool carregandoMais;
  const EstadoCultos({required this.cultos, this.proximaPagina, this.carregandoMais = false});

  bool get temMais => proximaPagina != null;

  EstadoCultos copyWith({List<Culto>? cultos, String? proximaPagina, bool limparPagina = false, bool? carregandoMais}) =>
      EstadoCultos(
        cultos: cultos ?? this.cultos,
        proximaPagina: limparPagina ? null : (proximaPagina ?? this.proximaPagina),
        carregandoMais: carregandoMais ?? this.carregandoMais,
      );
}

/// Lista de cultos do canal (50 por pagina), ja com categoria,
/// pregador e passagem.
class CultosNotifier extends AsyncNotifier<EstadoCultos> {
  Map<String, Set<String>> _playlistsPorVideo = {};

  Future<List<Culto>> _montar(List<VideoYoutube> videos) async {
    final regras = await ref.read(regrasCategoriaProvider.future);
    final infos = await ref.read(cultosServiceProvider).buscarInfos(videos.map((v) => v.id).toList());
    return [
      for (final v in videos)
        Culto.montar(v, regras: regras, info: infos[v.id], playlistsDoVideo: _playlistsPorVideo[v.id] ?? const {}),
    ];
  }

  /// Regras por playlist: busca os videos de cada playlist configurada
  /// (1 unidade de cota por playlist) e monta video -> playlists.
  Future<void> _carregarPlaylists() async {
    final regras = await ref.read(regrasCategoriaProvider.future);
    final ids = regras.map((r) => r.playlistId).whereType<String>().toSet();
    final mapa = <String, Set<String>>{};
    for (final p in ids) {
      for (final v in await ref.read(_youtubeProvider).buscarIdsDaPlaylist(p)) {
        mapa.putIfAbsent(v, () => {}).add(p);
      }
    }
    _playlistsPorVideo = mapa;
  }

  @override
  Future<EstadoCultos> build() async {
    await _carregarPlaylists();
    final (videos, proxima) = await ref.read(_youtubeProvider).buscarPagina();
    return EstadoCultos(cultos: await _montar(videos), proximaPagina: proxima);
  }

  Future<void> carregarMais() async {
    final atual = state.valueOrNull;
    if (atual == null || !atual.temMais || atual.carregandoMais) return;
    state = AsyncData(atual.copyWith(carregandoMais: true));
    try {
      final (videos, proxima) = await ref.read(_youtubeProvider).buscarPagina(pageToken: atual.proximaPagina);
      final novos = await _montar(videos);
      state = AsyncData(EstadoCultos(cultos: [...atual.cultos, ...novos], proximaPagina: proxima));
    } catch (_) {
      state = AsyncData(atual.copyWith(carregandoMais: false));
    }
  }
}

final cultosProvider = AsyncNotifierProvider<CultosNotifier, EstadoCultos>(CultosNotifier.new);

/// Um culto pelo id -- da lista ja carregada, ou direto do YouTube
/// (ex: aberto pelos Salvos ou pelas anotacoes).
final cultoPorIdProvider = FutureProvider.autoDispose.family<Culto?, String>((ref, id) async {
  final lista = ref.watch(cultosProvider).valueOrNull?.cultos ?? const [];
  for (final c in lista) {
    if (c.id == id) return c;
  }
  final video = await YoutubeService().buscarVideo(id);
  if (video == null) return null;
  final regras = await ref.read(regrasCategoriaProvider.future);
  final infos = await ref.read(cultosServiceProvider).buscarInfos([id]);
  return Culto.montar(video, regras: regras, info: infos[id]);
});

/// Material (PDF) anexado ao culto, se houver.
final materialDoCultoProvider = FutureProvider.autoDispose.family<String?, String>((ref, id) async {
  try {
    return (await VideoMaterialService().buscarPorVideoIds([id]))[id];
  } catch (_) {
    return null;
  }
});

/// Anotacoes da pessoa num culto.
final anotacoesDoCultoProvider = FutureProvider.autoDispose.family<List<AnotacaoCulto>, String>((ref, videoId) {
  return ref.watch(cultosServiceProvider).listarAnotacoes(videoId: videoId);
});

/// Todas as anotacoes da pessoa (Perfil > Minhas anotacoes).
final minhasAnotacoesProvider = FutureProvider.autoDispose<List<AnotacaoCulto>>((ref) {
  return ref.watch(cultosServiceProvider).listarAnotacoes();
});
