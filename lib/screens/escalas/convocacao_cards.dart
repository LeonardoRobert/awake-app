import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/agenda_util.dart' show nomeMinisterio;
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/event_model.dart';
import '../../providers/event_provider.dart';
import '../../services/disponibilidade_service.dart';
import '../calendar/escala_grade_screen.dart';
import 'disponibilidade_screen.dart';

String _mesCapitalizado(int ano, int mes) {
  final m = nomeDoMes(ano, mes);
  return '${m[0].toUpperCase()}${m.substring(1)}';
}

/// Membro: "Escala de Louvor · Janeiro -- 3 de 8 cultos respondidos".
class CartaoResponderEscala extends ConsumerWidget {
  final String ministerio;
  final int ano;
  final int mes;
  const CartaoResponderEscala({super.key, required this.ministerio, required this.ano, required this.mes});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.cores;
    final eventos = ref.watch(upcomingEventsProvider).valueOrNull ?? const <EventModel>[];
    final cultos = cultosDoMes(eventos, ano, mes);
    if (cultos.isEmpty) return const SizedBox.shrink();
    final respostas =
        ref.watch(minhasRespostasProvider((ministerio: ministerio, ano: ano, mes: mes))).valueOrNull ?? const {};
    final feitos = cultos.where((cu) => respostas.containsKey(cu.chave)).length;
    final completo = feitos == cultos.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: Espaco.sm),
      child: Cartao(
        onTap: () => context.push('/disponibilidade/$ministerio?ano=$ano&mes=$mes'),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: completo ? c.chipNeutro : c.destaqueSuave, shape: BoxShape.circle),
              child: Icon(completo ? Icones.confirmar : Icones.escalas,
                  size: 20, color: completo ? c.textoSecundario : c.sobreDestaqueSuave),
            ),
            const SizedBox(width: Espaco.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Escala de ${nomeMinisterio(ministerio)} · ${_mesCapitalizado(ano, mes)}',
                      style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    completo
                        ? 'Você já respondeu todos os cultos'
                        : 'Marque em quais cultos pode servir · $feitos de ${cultos.length} respondidos',
                    style: context.textos.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icones.avancar, size: 18, color: c.textoSecundario),
          ],
        ),
      ),
    );
  }
}

final _resumoProvider = FutureProvider.autoDispose.family<ResumoDisponibilidade?, ParamsMes>((ref, p) {
  return ref.watch(disponibilidadeServiceProvider).resumo(p.ministerio, p.ano, p.mes);
});

/// Lider: convocar o ministerio pro mes (compartilhar no grupo, lembrar
/// quem nao respondeu, abrir a grade).
class CartaoConvocacao extends ConsumerStatefulWidget {
  final String ministerio;
  const CartaoConvocacao({super.key, required this.ministerio});

  @override
  ConsumerState<CartaoConvocacao> createState() => _CartaoConvocacaoState();
}

class _CartaoConvocacaoState extends ConsumerState<CartaoConvocacao> {
  // Depois do dia 15, o normal e' convocar pro mes seguinte.
  late bool _proximoMes = DateTime.now().day >= 15;
  bool _lembrando = false;

  (int, int) get _anoMes {
    final hoje = DateTime.now();
    final d = DateTime(hoje.year, hoje.month + (_proximoMes ? 1 : 0), 1);
    return (d.year, d.month);
  }

  Future<void> _lembrar() async {
    final (ano, mes) = _anoMes;
    setState(() => _lembrando = true);
    try {
      final n = await ref.read(disponibilidadeServiceProvider).lembrar(widget.ministerio, ano, mes);
      if (mounted) {
        avisar(context,
            n == 0 ? 'Todo mundo já respondeu.' : 'Lembrete enviado para $n ${n == 1 ? 'pessoa' : 'pessoas'}.');
      }
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErroAmigavel(e));
    } finally {
      if (mounted) setState(() => _lembrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final (ano, mes) = _anoMes;
    final resumo = ref.watch(_resumoProvider((ministerio: widget.ministerio, ano: ano, mes: mes))).valueOrNull;
    final total = resumo?.membros.length ?? 0;
    final responderam = resumo?.responderam.length ?? 0;
    final hoje = DateTime.now();
    final proximo = DateTime(hoje.year, hoje.month + 1, 1);

    return Padding(
      padding: const EdgeInsets.only(bottom: Espaco.sm),
      child: Cartao(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Escala de ${nomeMinisterio(widget.ministerio)}',
                style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Espaco.xxs),
            Row(
              children: [
                ChipFiltro(
                  rotulo: _mesCapitalizado(hoje.year, hoje.month),
                  selecionado: !_proximoMes,
                  onTap: () => setState(() => _proximoMes = false),
                ),
                const SizedBox(width: Espaco.xs),
                ChipFiltro(
                  rotulo: _mesCapitalizado(proximo.year, proximo.month),
                  selecionado: _proximoMes,
                  onTap: () => setState(() => _proximoMes = true),
                ),
              ],
            ),
            Text(
              resumo == null ? 'Carregando respostas…' : '$responderam de $total responderam',
              style: context.textos.bodySmall,
            ),
            const SizedBox(height: Espaco.sm),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Share.share(textoConvocacao(widget.ministerio, ano, mes)),
                    icon: const Icon(Icones.whatsapp, size: 18),
                    label: const Text('Compartilhar'),
                  ),
                ),
                const SizedBox(width: Espaco.xs),
                IconButton.outlined(
                  tooltip: 'Lembrar quem não respondeu',
                  onPressed: _lembrando || (resumo != null && responderam >= total) ? null : _lembrar,
                  icon: const Icon(Icones.notificacoes, size: 20),
                ),
                const SizedBox(width: Espaco.xs),
                IconButton.outlined(
                  tooltip: 'Montar a escala',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => EscalaGradeScreen(ministerio: widget.ministerio, anoInicial: ano, mesInicial: mes),
                  )),
                  icon: Icon(Icones.tabela, size: 20, color: c.textoPrimario),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
