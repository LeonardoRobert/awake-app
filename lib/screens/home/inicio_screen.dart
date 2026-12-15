import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/agenda_util.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/escala_servico_model.dart';
import '../../models/profile_model.dart';
import '../../models/video_youtube_model.dart';
import '../../models/aviso_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/avisos_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/inicio_provider.dart';
import '../../services/escala_servico_service.dart';
import '../../services/versiculo_service.dart';
import '../avisos/avisos_comum.dart' show tempoRelativo;
import 'versiculo_compartilhar.dart';

/// Escala de servico da pessoa nos proximos 7 dias (so pra mostrar o
/// lembrete discreto "Voce serve" na Inicio).
final _minhaEscalaSemanaProvider = FutureProvider.autoDispose<List<MinhaEscalaResumo>>((ref) async {
  final hoje = soData(DateTime.now());
  try {
    return await EscalaServicoService().buscarMinhaEscala(hoje, hoje.add(const Duration(days: 6)));
  } catch (_) {
    return const [];
  }
});

/// Tela de "bom dia" do membro: saudacao, transmissao ao vivo (se
/// houver), Versiculo do Dia (destaque da tela) e o que tem hoje na
/// Shallom. Curta de proposito -- sem rolagem infinita.
class InicioScreen extends ConsumerWidget {
  const InicioScreen({super.key});

  String _saudacao(DateTime agora) {
    final h = agora.hour;
    if (h >= 5 && h < 12) return 'Bom dia';
    if (h >= 12 && h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agora = DateTime.now();
    final perfil = ref.watch(currentProfileProvider).valueOrNull;
    final primeiroNome = (perfil?.nome ?? '').trim().split(' ').first;
    final aoVivo = ref.watch(aoVivoProvider).valueOrNull;
    final escalas = ref.watch(_minhaEscalaSemanaProvider).valueOrNull ?? const [];
    final avisoNaoLido = (ref.watch(feedAvisosProvider).valueOrNull ?? const <Aviso>[]).where((a) => !a.lido).firstOrNull;

    return TelaTituloGrande(
      titulo: primeiroNome.isEmpty ? _saudacao(agora) : '${_saudacao(agora)}, $primeiroNome',
      onRefresh: () async {
        ref.invalidate(aoVivoProvider);
        ref.invalidate(_minhaEscalaSemanaProvider);
        ref.invalidate(feedAvisosProvider);
        await Future.wait([
          ref.refresh(upcomingEventsProvider.future),
          ref.refresh(versiculoDoDiaProvider.future).catchError((_) => _versiculoVazio),
        ]);
      },
      subtitulo: dataPorExtenso(agora),
      slivers: [
        if (aoVivo != null) SliverTela.box(_BannerAoVivo(video: aoVivo), topo: Espaco.xs),
        SliverTela.box(const _CartaoVersiculo(), topo: Espaco.xs),
        if (avisoNaoLido != null) SliverTela.box(_AtalhoAviso(aviso: avisoNaoLido), topo: Espaco.md),
        if (escalas.isNotEmpty) SliverTela.box(_LembreteEscala(escalas: escalas), topo: Espaco.sm),
        SliverTela.box(const _HojeNaShallom(), topo: Espaco.xl),
      ],
    );
  }
}

final _versiculoVazio = Versiculo(texto: '', referencia: '', versao: '', data: DateTime(2000));

// ---------------------------------------------------------------------
// Ao vivo
// ---------------------------------------------------------------------
class _BannerAoVivo extends StatelessWidget {
  final VideoYoutube video;
  const _BannerAoVivo({required this.video});

  @override
  Widget build(BuildContext context) {
    return Cartao(
      onTap: () => _assistir(context),
      rotuloSemantico: 'Ao vivo agora: ${video.titulo}',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IndicadorAoVivo(),
                const SizedBox(height: 6),
                Text(
                  video.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textos.titleSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: Espaco.sm),
          FilledButton(onPressed: () => _assistir(context), child: const Text('Assistir')),
        ],
      ),
    );
  }

  void _assistir(BuildContext context) {
    context.push('/culto/${video.id}', extra: video);
  }
}

// ---------------------------------------------------------------------
// Versiculo do Dia -- destaque da tela
// ---------------------------------------------------------------------
class _CartaoVersiculo extends ConsumerStatefulWidget {
  const _CartaoVersiculo();

  @override
  ConsumerState<_CartaoVersiculo> createState() => _CartaoVersiculoState();
}

class _CartaoVersiculoState extends ConsumerState<_CartaoVersiculo> {
  bool? _salvoLocal; // resposta otimista enquanto o banco confirma

  Future<void> _alternarSalvo(Versiculo v, bool salvoAgora) async {
    final servico = ref.read(itensSalvosServiceProvider);
    setState(() => _salvoLocal = !salvoAgora);
    try {
      if (salvoAgora) {
        await servico.remover(tipo: 'versiculo', chave: v.chave);
      } else {
        await servico.salvar(tipo: 'versiculo', chave: v.chave, dados: v.toMap());
      }
      ref.invalidate(itensSalvosProvider('versiculo'));
      if (mounted) avisar(context, salvoAgora ? 'Removido dos salvos.' : 'Salvo em Perfil › Salvos.');
    } catch (e) {
      if (mounted) {
        setState(() => _salvoLocal = salvoAgora);
        avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final versiculoAsync = ref.watch(versiculoDoDiaProvider);
    final salvos = ref.watch(itensSalvosProvider('versiculo')).valueOrNull ?? const [];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(Espaco.lg, Espaco.lg, Espaco.xs, Espaco.xs),
      decoration: BoxDecoration(color: c.cartaoDestaque, borderRadius: Raio.cardBr),
      child: versiculoAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.only(right: Espaco.md, bottom: Espaco.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Esqueleto(largura: 110, altura: 10),
              SizedBox(height: Espaco.md),
              Esqueleto(altura: 18),
              SizedBox(height: Espaco.xs),
              Esqueleto(altura: 18),
              SizedBox(height: Espaco.xs),
              Esqueleto(largura: 180, altura: 18),
            ],
          ),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.only(right: Espaco.md, bottom: Espaco.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _rotulo(context),
              const SizedBox(height: Espaco.sm),
              Text(
                'Não conseguimos carregar o versículo agora.',
                style: context.textos.bodyMedium?.copyWith(color: c.sobreCartaoDestaque),
              ),
              TextButton(
                onPressed: () => ref.invalidate(versiculoDoDiaProvider),
                style: TextButton.styleFrom(foregroundColor: c.sobreCartaoDestaqueSecundario, padding: EdgeInsets.zero),
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
        data: (v) {
          final salvo = _salvoLocal ?? salvos.any((s) => s.chave == v.chave);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _rotulo(context),
              const SizedBox(height: Espaco.md),
              Padding(
                padding: const EdgeInsets.only(right: Espaco.md),
                child: Text(
                  v.texto,
                  style: TextStyle(
                    fontFamily: fonteVersiculo,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w400,
                    fontSize: 26,
                    height: 1.3,
                    color: c.sobreCartaoDestaque,
                  ),
                ),
              ),
              const SizedBox(height: Espaco.sm),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: v.referencia, style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: '  ${v.versao}'),
                      ]),
                      style: context.textos.labelMedium?.copyWith(color: c.sobreCartaoDestaqueSecundario),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Compartilhar',
                    color: c.sobreCartaoDestaque,
                    icon: const Icon(Icones.compartilhar, size: 22),
                    onPressed: () => abrirCompartilharVersiculo(context, v),
                  ),
                  IconButton(
                    tooltip: salvo ? 'Remover dos salvos' : 'Salvar',
                    color: c.sobreCartaoDestaque,
                    icon: Icon(salvo ? Icones.salvo : Icones.salvar, size: 22),
                    onPressed: () => _alternarSalvo(v, salvo),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _rotulo(BuildContext context) => Text(
        'VERSÍCULO DO DIA',
        style: context.textos.labelSmall?.copyWith(
          color: context.cores.sobreCartaoDestaqueSecundario,
          letterSpacing: 1,
        ),
      );
}

// ---------------------------------------------------------------------
// Atalho discreto pro ultimo aviso nao lido
// ---------------------------------------------------------------------
class _AtalhoAviso extends StatelessWidget {
  final Aviso aviso;
  const _AtalhoAviso({required this.aviso});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Cartao.compacto(
      onTap: () => context.push('/avisos/${aviso.id}'),
      rotuloSemantico: 'Aviso não lido de ${aviso.autor.nome}',
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c.destaque, shape: BoxShape.circle)),
          const SizedBox(width: Espaco.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aviso de ${aviso.autor.nome.split(' ').first} · ${tempoRelativo(aviso.criadoEm)}',
                  style: context.textos.bodySmall,
                ),
                Text(
                  aviso.titulo ?? aviso.texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          Icon(Icones.avancar, size: 18, color: c.textoSecundario),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Lembrete discreto de escala
// ---------------------------------------------------------------------
class _LembreteEscala extends StatelessWidget {
  final List<MinhaEscalaResumo> escalas;
  const _LembreteEscala({required this.escalas});

  @override
  Widget build(BuildContext context) {
    final lista = [...escalas]..sort((a, b) => a.dataOcorrencia.compareTo(b.dataOcorrencia));
    final proxima = lista.first;
    final quando = quandoRelativo(proxima.dataOcorrencia);
    final extra = lista.length > 1 ? ' · +${lista.length - 1} nesta semana' : '';
    return Cartao.compacto(
      child: Row(
        children: [
          Icon(Icones.servir, size: 20, color: context.cores.textoPrimario),
          const SizedBox(width: Espaco.sm),
          Expanded(
            child: Text(
              'Você serve em ${proxima.ministerio.labelMinisterio} $quando$extra',
              style: context.textos.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Hoje na Shallom
// ---------------------------------------------------------------------
class _HojeNaShallom extends ConsumerWidget {
  const _HojeNaShallom();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventosAsync = ref.watch(upcomingEventsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloSecao('Hoje na Shallom'),
        eventosAsync.when(
          loading: () => const EsqueletoLista(itens: 2),
          error: (e, _) => EstadoErro(
            mensagem: mensagemDeErroAmigavel(e),
            onTentarDeNovo: () => ref.invalidate(upcomingEventsProvider),
          ),
          data: (eventos) {
            final agora = DateTime.now();
            final hoje = soData(agora);
            final deHoje = ocorrenciasEntre(eventos, hoje, hoje.add(const Duration(hours: 23, minutes: 59)));

            if (deHoje.isNotEmpty) {
              return Material(
                color: context.cores.superficie,
                borderRadius: Raio.cardCompactoBr,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < deHoje.length; i++) ...[
                      LinhaEvento(ocorrencia: deHoje[i], encerrado: _encerrado(deHoje[i], agora)),
                      if (i < deHoje.length - 1) Divider(height: 1, indent: 88, color: context.cores.borda),
                    ],
                  ],
                ),
              );
            }

            final proximos = ocorrenciasEntre(eventos, agora, hoje.add(const Duration(days: 30)));
            final proximo = proximos.isEmpty ? null : proximos.first;
            return Cartao(
              onTap: proximo == null ? null : () => context.push('/eventos/${proximo.event.id}', extra: proximo.data),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nada programado para hoje.', style: context.textos.bodyMedium),
                  if (proximo != null) ...[
                    const SizedBox(height: Espaco.xxs),
                    Text(
                      'Próximo: ${proximo.event.titulo}, ${quandoRelativo(proximo.data)} às ${horaCurta(proximo.data)}',
                      style: context.textos.bodyMedium?.copyWith(color: context.cores.textoSecundario),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// Ja comecou ha mais de 2h (ou passou do fim): mostra mais apagado.
  bool _encerrado(Ocorrencia oc, DateTime agora) {
    final fim = oc.event.dataFim != null && mesmoDia(oc.event.dataFim!, oc.data)
        ? oc.event.dataFim!
        : oc.data.add(const Duration(hours: 2));
    return fim.isBefore(agora);
  }
}

/// Linha compacta de evento: horario a esquerda, titulo e
/// local/ministerio a direita. Usada na Inicio e na Agenda.
class LinhaEvento extends StatelessWidget {
  final Ocorrencia ocorrencia;
  final bool encerrado;
  final bool mostrarData;
  const LinhaEvento({super.key, required this.ocorrencia, this.encerrado = false, this.mostrarData = false});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final e = ocorrencia.event;
    final corTexto = encerrado ? c.textoSecundario : c.textoPrimario;
    final rotulo = rotuloEvento(e);
    final detalhe = [
      if (e.local != null && e.local!.trim().isNotEmpty) e.local!.trim(),
      // Nao repete quando o rotulo e' o proprio titulo ("Culto da Familia").
      if (rotulo.toLowerCase() != e.titulo.trim().toLowerCase()) rotulo,
    ].join(' · ');

    return InkWell(
      onTap: () => context.push('/eventos/${e.id}', extra: ocorrencia.data),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaco.md, vertical: Espaco.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  horaCurta(ocorrencia.data),
                  style: context.textos.titleSmall?.copyWith(
                    color: corTexto,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: Espaco.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.titulo,
                      style: context.textos.titleSmall?.copyWith(color: corTexto, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(detalhe, style: context.textos.bodySmall),
                  ],
                ),
              ),
              if (encerrado)
                Padding(
                  padding: const EdgeInsets.only(left: Espaco.xs),
                  child: Text('encerrado', style: context.textos.bodySmall),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
