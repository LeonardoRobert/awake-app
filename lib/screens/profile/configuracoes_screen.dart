import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/aviso_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/avisos_provider.dart';
import '../../providers/theme_provider.dart';
import 'meu_perfil_screen.dart';

/// Notificacoes por tipo (salvas no banco: preferencias_notificacao --
/// o servidor so manda o push se o tipo estiver ligado).
class _Notificacoes extends ConsumerStatefulWidget {
  const _Notificacoes();

  @override
  ConsumerState<_Notificacoes> createState() => _NotificacoesState();
}

class _NotificacoesState extends ConsumerState<_Notificacoes> {
  PreferenciasNotificacao? _local;

  Future<void> _salvar(PreferenciasNotificacao nova) async {
    final anterior = _local;
    setState(() => _local = nova);
    try {
      await ref.read(avisosServiceProvider).salvarPreferencias(nova);
    } catch (e) {
      if (mounted) {
        setState(() => _local = anterior);
        avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(preferenciasNotificacaoProvider);
    final p = _local ?? async.valueOrNull;
    if (p == null) {
      return async.hasError ? const SizedBox.shrink() : const EsqueletoLista(itens: 2);
    }
    Widget item(String titulo, String sub, bool valor, PreferenciasNotificacao Function(bool) nova) => ItemLista(
          titulo: titulo,
          subtitulo: sub,
          mostrarSeta: false,
          trailing: Switch(value: valor, onChanged: (v) => _salvar(nova(v))),
          onTap: () => _salvar(nova(!valor)),
        );
    return GrupoLista(titulo: 'Notificações', itens: [
      item('Avisos', 'Novos avisos da igreja e dos seus ministérios', p.avisos,
          (v) => PreferenciasNotificacao(avisos: v, comentarios: p.comentarios, eventos: p.eventos)),
      item('Comentários', 'Quando comentarem nos seus avisos', p.comentarios,
          (v) => PreferenciasNotificacao(avisos: p.avisos, comentarios: v, eventos: p.eventos)),
      item('Eventos', 'Novos eventos na agenda', p.eventos,
          (v) => PreferenciasNotificacao(avisos: p.avisos, comentarios: p.comentarios, eventos: v)),
    ]);
  }
}

/// Configuracoes: aparencia (Automatico/Claro/Escuro), notificacoes
/// por tipo e conta.
class ConfiguracoesScreen extends ConsumerWidget {
  const ConfiguracoesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = ref.watch(themeModeProvider);
    final email = ref.watch(authServiceProvider).currentUserEmail;
    final c = context.cores;

    return TelaTituloGrande(
      titulo: 'Configurações',
      mostrarAvatar: false,
      slivers: [
        SliverTela.box(
          GrupoLista(titulo: 'Aparência', itens: [
            for (final opcao in PreferenciaTema.values)
              ItemLista(
                titulo: opcao.label,
                subtitulo: opcao.descricao,
                mostrarSeta: false,
                trailing: tema == opcao
                    ? Icon(Icones.confirmar, size: 20, color: c.textoPrimario)
                    : const SizedBox(width: 20),
                onTap: () => ref.read(themeModeProvider.notifier).definir(opcao),
              ),
          ]),
        ),
        const SliverTela(sliver: SliverToBoxAdapter(child: _Notificacoes()), topo: Espaco.lg),
        SliverTela.box(
          GrupoLista(titulo: 'Conta', itens: [
            ItemLista(
              icone: Icones.conta,
              titulo: 'Meus dados',
              subtitulo: email,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MeuPerfilScreen())),
            ),
            ItemLista(
              icone: Icones.termos,
              titulo: 'Termos de uso e privacidade',
              onTap: () => context.push('/termos'),
            ),
          ]),
          topo: Espaco.lg,
        ),
      ],
    );
  }
}
