import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/inicio_provider.dart';
import '../../services/itens_salvos_service.dart';
import '../../services/versiculo_service.dart';
import '../home/versiculo_compartilhar.dart';

/// Perfil > Salvos: versiculos e cultos guardados pela pessoa.
class SalvosScreen extends ConsumerStatefulWidget {
  const SalvosScreen({super.key});

  @override
  ConsumerState<SalvosScreen> createState() => _SalvosScreenState();
}

class _SalvosScreenState extends ConsumerState<SalvosScreen> {
  String _tipo = 'versiculo';

  Future<void> _remover(ItemSalvo item) async {
    try {
      await ref.read(itensSalvosServiceProvider).remover(tipo: item.tipo, chave: item.chave);
      ref.invalidate(itensSalvosProvider(item.tipo));
      if (mounted) avisar(context, 'Removido dos salvos.');
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível remover: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final itensAsync = ref.watch(itensSalvosProvider(_tipo));

    return TelaTituloGrande(
      titulo: 'Salvos',
      mostrarAvatar: false,
      onRefresh: () => ref.refresh(itensSalvosProvider(_tipo).future),
      slivers: [
        SliverTela.box(
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'versiculo', label: Text('Versículos')),
              ButtonSegment(value: 'culto', label: Text('Cultos')),
            ],
            selected: {_tipo},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _tipo = s.first),
          ),
        ),
        ...itensAsync.when(
          loading: () => [SliverTela.box(const EsqueletoLista(), topo: Espaco.md)],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(itensSalvosProvider(_tipo)),
            )),
          ],
          data: (itens) {
            if (itens.isEmpty) {
              return [
                SliverTela.box(
                  EstadoVazio(
                    titulo: _tipo == 'versiculo' ? 'Nenhum versículo salvo' : 'Nenhum culto salvo',
                    mensagem: _tipo == 'versiculo'
                        ? 'Toque em salvar no Versículo do Dia, na Início.'
                        : 'Toque em salvar em um culto, na aba Explorar.',
                  ),
                  topo: Espaco.lg,
                ),
              ];
            }
            return [
              SliverTela(
                topo: Espaco.md,
                sliver: SliverList.separated(
                  itemCount: itens.length,
                  separatorBuilder: (_, __) => const SizedBox(height: Espaco.sm),
                  itemBuilder: (context, i) => _tipo == 'versiculo'
                      ? _CartaoVersiculoSalvo(item: itens[i], onRemover: () => _remover(itens[i]))
                      : _CartaoCultoSalvo(item: itens[i], onRemover: () => _remover(itens[i])),
                ),
              ),
            ];
          },
        ),
      ],
    );
  }
}

class _CartaoVersiculoSalvo extends StatelessWidget {
  final ItemSalvo item;
  final VoidCallback onRemover;
  const _CartaoVersiculoSalvo({required this.item, required this.onRemover});

  @override
  Widget build(BuildContext context) {
    final v = Versiculo.fromMap(item.dados);
    return Cartao(
      padding: const EdgeInsets.fromLTRB(Espaco.md, Espaco.md, Espaco.xxs, Espaco.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: Espaco.sm),
            child: Text(
              v.texto,
              style: TextStyle(
                fontFamily: fonteVersiculo,
                fontStyle: FontStyle.italic,
                fontSize: 21,
                height: 1.35,
                color: context.cores.textoPrimario,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text('${v.referencia} · ${v.versao}',
                    style: context.textos.labelMedium?.copyWith(color: context.cores.textoSecundario)),
              ),
              IconButton(
                tooltip: 'Compartilhar',
                icon: const Icon(Icones.compartilhar, size: 20),
                onPressed: () => abrirCompartilharVersiculo(context, v),
              ),
              IconButton(
                tooltip: 'Remover dos salvos',
                icon: const Icon(Icones.salvo, size: 20),
                onPressed: onRemover,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartaoCultoSalvo extends StatelessWidget {
  final ItemSalvo item;
  final VoidCallback onRemover;
  const _CartaoCultoSalvo({required this.item, required this.onRemover});

  @override
  Widget build(BuildContext context) {
    final titulo = item.dados['titulo'] as String? ?? 'Culto';
    final data = DateTime.tryParse(item.dados['publicadoEm'] as String? ?? '');
    return Cartao.compacto(
      onTap: () => context.push('/culto/${item.chave}'),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              'https://i.ytimg.com/vi/${item.chave}/mqdefault.jpg',
              width: 96,
              height: 54,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Esqueleto(largura: 96, altura: 54),
            ),
          ),
          const SizedBox(width: Espaco.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.textos.titleSmall),
                if (data != null)
                  Text(DateFormat("d 'de' MMM", 'pt_BR').format(data), style: context.textos.bodySmall),
              ],
            ),
          ),
          IconButton(tooltip: 'Remover dos salvos', icon: const Icon(Icones.salvo, size: 20), onPressed: onRemover),
        ],
      ),
    );
  }
}
