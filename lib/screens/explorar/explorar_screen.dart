import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/culto_model.dart';
import '../../providers/explorar_provider.dart';
import '../../providers/inicio_provider.dart';
import '../oracao/oracao_screen.dart';
import 'culto_comum.dart';

/// Explorar: cultos do canal do YouTube (@shallomonline). Destaque do
/// ultimo culto (ou da transmissao ao vivo), chips de categoria, busca
/// por titulo/pregador/passagem e a lista dos demais.
class ExplorarScreen extends ConsumerStatefulWidget {
  const ExplorarScreen({super.key});

  @override
  ConsumerState<ExplorarScreen> createState() => _ExplorarScreenState();
}

class _ExplorarScreenState extends ConsumerState<ExplorarScreen> {
  String? _categoria; // null = Todos
  final _busca = TextEditingController();
  String _termo = '';

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _atualizar() async {
    ref.invalidate(aoVivoProvider);
    ref.invalidate(regrasCategoriaProvider);
    ref.invalidate(itensSalvosProvider('culto'));
    ref.invalidate(cultosProvider);
    await ref.read(cultosProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final estadoAsync = ref.watch(cultosProvider);
    final aoVivo = ref.watch(aoVivoProvider).valueOrNull;
    final salvos = (ref.watch(itensSalvosProvider('culto')).valueOrNull ?? const []).map((s) => s.chave).toSet();
    final filtrando = _categoria != null || _termo.isNotEmpty;

    return TelaTituloGrande(
      titulo: 'Explorar',
      onRefresh: _atualizar,
      slivers: [
        ...estadoAsync.when(
          loading: () => [
            SliverTela.box(const Esqueleto.cartao(altura: 280)),
            SliverTela.box(const EsqueletoLista(comMiniatura: true), topo: Espaco.lg),
          ],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(cultosProvider),
            )),
          ],
          data: (estado) {
            // Se a transmissao ao vivo estiver na lista, marca como ao vivo.
            final cultos = [
              for (final c in estado.cultos)
                if (aoVivo != null && c.id == aoVivo.id)
                  Culto(
                    video: aoVivo,
                    titulo: c.titulo,
                    categoria: c.categoria,
                    data: c.data,
                    pregador: c.pregador,
                    passagem: c.passagem,
                  )
                else
                  c,
            ];
            if (cultos.isEmpty) {
              return [
                SliverTela.box(const EstadoVazio(
                  titulo: 'Nenhum culto por enquanto',
                  mensagem: 'Os cultos publicados no YouTube vão aparecer aqui.',
                )),
              ];
            }

            final destaque = cultos.firstWhere((c) => c.aoVivo, orElse: () => cultos.first);
            final termo = normalizar(_termo);
            final filtrados = cultos.where((c) {
              if (!filtrando && c.id == destaque.id) return false;
              if (_categoria != null && c.categoria != _categoria) return false;
              if (termo.isNotEmpty && !c.textoBusca.contains(termo)) return false;
              return true;
            }).toList();

            return [
              if (!filtrando) SliverTela.box(_CartaoDestaque(culto: destaque)),
              // Oracao saiu da tab bar: o acesso fica aqui (e em Perfil >
              // Meus pedidos de oracao).
              if (!filtrando)
                SliverTela.box(
                  Cartao.compacto(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OracaoScreen())),
                    rotuloSemantico: 'Oração: pedidos e testemunhos',
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: context.cores.destaqueSuave, shape: BoxShape.circle),
                          child: Icon(Icones.oracao, size: 20, color: context.cores.sobreDestaqueSuave),
                        ),
                        const SizedBox(width: Espaco.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Oração', style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                              Text('Pedidos de oração e testemunhos', style: context.textos.bodySmall),
                            ],
                          ),
                        ),
                        Icon(Icones.avancar, size: 18, color: context.cores.textoSecundario),
                      ],
                    ),
                  ),
                  topo: Espaco.sm,
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: filtrando ? 0 : Espaco.lg),
                  child: BarraChips<String?>(
                    opcoes: [(null, 'Todos'), for (final cat in categoriasCulto) (cat, cat)],
                    selecionado: _categoria,
                    onSelecionar: (v) => setState(() => _categoria = v),
                  ),
                ),
              ),
              SliverTela.box(
                TextField(
                  controller: _busca,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _termo = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Buscar por título, pregador ou passagem',
                    prefixIcon: const Icon(Icones.buscar, size: 20),
                    suffixIcon: _termo.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpar busca',
                            icon: const Icon(Icones.fechar, size: 18),
                            onPressed: () => setState(() {
                              _busca.clear();
                              _termo = '';
                            }),
                          ),
                  ),
                ),
                topo: Espaco.sm,
              ),
              if (filtrados.isEmpty)
                SliverTela.box(
                  EstadoVazio(
                    titulo: 'Nenhum culto encontrado',
                    mensagem: estado.temMais
                        ? 'Ainda não procuramos nos cultos mais antigos.'
                        : 'Tente outra palavra ou outra categoria.',
                    rotuloAcao: estado.temMais ? 'Procurar nos mais antigos' : null,
                    onAcao: () => ref.read(cultosProvider.notifier).carregarMais(),
                  ),
                  topo: Espaco.md,
                )
              else
                SliverTela(
                  topo: Espaco.md,
                  sliver: SliverList.builder(
                    itemCount: filtrados.length,
                    itemBuilder: (_, i) => LinhaCulto(culto: filtrados[i], salvo: salvos.contains(filtrados[i].id)),
                  ),
                ),
              if (estado.temMais && filtrados.isNotEmpty)
                SliverTela.box(
                  Center(
                    child: estado.carregandoMais
                        ? const Padding(padding: EdgeInsets.all(Espaco.md), child: EsqueletoLinha(comMiniatura: true))
                        : TextButton(
                            onPressed: () => ref.read(cultosProvider.notifier).carregarMais(),
                            child: const Text('Carregar cultos mais antigos'),
                          ),
                  ),
                  topo: Espaco.sm,
                ),
            ];
          },
        ),
      ],
    );
  }
}

/// Card grande do ultimo culto (ou "Ao vivo agora").
class _CartaoDestaque extends StatelessWidget {
  final Culto culto;
  const _CartaoDestaque({required this.culto});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    void abrir() => context.push('/culto/${culto.id}');
    return Cartao(
      padding: EdgeInsets.zero,
      onTap: abrir,
      rotuloSemantico: culto.aoVivo ? 'Ao vivo agora: ${culto.titulo}' : 'Último culto: ${culto.titulo}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  culto.video.thumbnailGrandeUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.network(
                    culto.video.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => ColoredBox(color: c.esqueleto),
                  ),
                  loadingBuilder: (_, child, p) => p == null ? child : const Esqueleto(raio: 0),
                ),
                // Pill de vidro sobre a foto.
                if (culto.aoVivo)
                  Positioned(
                    left: Espaco.sm,
                    top: Espaco.sm,
                    child: Vidro(
                      raio: BorderRadius.circular(Raio.chip),
                      padding: const EdgeInsets.symmetric(horizontal: Espaco.sm, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const IndicadorAoVivo(comTexto: false),
                          const SizedBox(width: 6),
                          Text('Ao vivo agora', style: context.textos.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Espaco.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (culto.aoVivo) ...[
                      const IndicadorAoVivo(),
                      const SizedBox(width: Espaco.xs),
                    ],
                    Tag(culto.categoria),
                    const SizedBox(width: Espaco.xs),
                    Flexible(
                      child: Text(
                        culto.aoVivo ? 'agora' : dataCurtaCulto(culto.data),
                        style: context.textos.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Espaco.sm),
                Text(culto.titulo, style: context.textos.titleLarge),
                if (culto.pregador != null) ...[
                  const SizedBox(height: 2),
                  Text(culto.pregador!, style: context.textos.bodyMedium?.copyWith(color: c.textoSecundario)),
                ],
                const SizedBox(height: Espaco.md),
                FilledButton.icon(
                  onPressed: abrir,
                  icon: const Icon(Icones.play, size: 18),
                  label: Text(culto.aoVivo ? 'Assistir ao vivo' : 'Assistir'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
