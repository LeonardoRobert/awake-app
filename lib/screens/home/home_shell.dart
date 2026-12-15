import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../providers/auth_provider.dart';
import '../avisos/avisos_screen.dart';
import '../calendar/calendar_screen.dart';
import '../explorar/explorar_screen.dart';
import '../escalas/escalas_screen.dart';
import 'inicio_screen.dart';

/// Estrutura principal: tab bar flutuante em vidro com 5 abas, igual
/// pra todo mundo. O Perfil abre pelo avatar no header de cada aba.
/// Oracao saiu da tab bar (fica num card do Explorar e no Perfil).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _AbaInfo {
  final IconData icone;
  final IconData iconeAtivo;
  final String rotulo;
  const _AbaInfo(this.icone, this.iconeAtivo, this.rotulo);
}

const _abas = [
  _AbaInfo(Icones.inicio, Icones.inicioAtivo, 'Início'),
  _AbaInfo(Icones.explorar, Icones.explorarAtivo, 'Explorar'),
  _AbaInfo(Icones.agenda, Icones.agendaAtivo, 'Agenda'),
  _AbaInfo(Icones.avisos, Icones.avisosAtivo, 'Avisos'),
  _AbaInfo(Icones.escalas, Icones.escalasAtivo, 'Escalas'),
];

class _HomeShellState extends ConsumerState<HomeShell> with SingleTickerProviderStateMixin {
  int _indice = 0;
  bool _tourMostrado = false;
  late final AnimationController _fade =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  static const _telas = [
    InicioScreen(),
    ExplorarScreen(),
    CalendarScreen(),
    AvisosScreen(),
    EscalasScreen(),
  ];

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _trocarAba(int i) {
    if (i == _indice) return;
    HapticFeedback.selectionClick();
    setState(() => _indice = i);
    _fade.forward(from: 0.4);
  }

  void _mostrarTourSeNecessario() {
    if (_tourMostrado) return;
    final perfil = ref.read(currentProfileProvider).valueOrNull;
    if (perfil == null || perfil.tourVisto) return;
    _tourMostrado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _abrirTour();
    });
  }

  Future<void> _abrirTour() async {
    await mostrarFolha(
      context,
      builder: (ctx) => ConteudoFolha(
        titulo: 'Bem-vindo(a) à Shallom',
        children: [
          const _ItemTour(icone: Icones.inicio, texto: 'Início: o versículo do dia e o que tem hoje na igreja.'),
          const _ItemTour(icone: Icones.explorar, texto: 'Explorar: os cultos no YouTube e suas anotações.'),
          const _ItemTour(icone: Icones.agenda, texto: 'Agenda: a programação da semana e os eventos especiais.'),
          const _ItemTour(icone: Icones.avisos, texto: 'Avisos: recados da igreja e dos seus ministérios.'),
          const _ItemTour(icone: Icones.escalas, texto: 'Escalas: onde você serve e as escalas abertas para entrar.'),
          const _ItemTour(icone: Icones.pessoa, texto: 'Toque na sua foto, no alto da tela, para abrir o seu perfil.'),
          const SizedBox(height: Espaco.xs),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Começar')),
        ],
      ),
    );
    try {
      await ref.read(authServiceProvider).marcarTourVisto();
      ref.invalidate(currentProfileProvider);
    } catch (_) {/* nao critico */}
  }

  @override
  Widget build(BuildContext context) {
    final perfilAsync = ref.watch(currentProfileProvider);
    // Mantem a subscription do Realtime viva durante toda a sessao --
    // ver o comentario em profileRealtimeProvider (auth_provider.dart).
    ref.watch(profileRealtimeProvider);

    if (perfilAsync.hasError && !perfilAsync.hasValue) {
      return Scaffold(
        body: Center(
          child: EstadoErro(
            mensagem: mensagemDeErroAmigavel(perfilAsync.error!),
            onTentarDeNovo: () => ref.invalidate(currentProfileProvider),
          ),
        ),
      );
    }
    if (perfilAsync.hasValue) _mostrarTourSeNecessario();

    return Scaffold(
      // O conteudo passa por tras da tab bar de vidro.
      extendBody: true,
      body: FadeTransition(
        opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
        child: IndexedStack(index: _indice, children: _telas),
      ),
      bottomNavigationBar: _BarraAbas(indice: _indice, onSelecionar: _trocarAba),
    );
  }
}

class _BarraAbas extends StatelessWidget {
  final int indice;
  final ValueChanged<int> onSelecionar;
  const _BarraAbas({required this.indice, required this.onSelecionar});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: Espaco.xs),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Espaco.sm, 0, Espaco.sm, Espaco.xxs),
        child: Vidro(
          raio: BorderRadius.circular(28),
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < _abas.length; i++)
                  Expanded(
                    child: _ItemAba(
                      info: _abas[i],
                      ativo: i == indice,
                      onTap: () => onSelecionar(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemAba extends StatelessWidget {
  final _AbaInfo info;
  final bool ativo;
  final VoidCallback onTap;
  const _ItemAba({required this.info, required this.ativo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final cor = ativo ? c.destaque : c.abaInativa;
    // No escuro o destaque e' o azul claro; o off-white fica mais
    // legivel como cor da aba ativa sobre a camada escura.
    final corAtiva = Theme.of(context).brightness == Brightness.dark ? c.textoPrimario : cor;
    return Semantics(
      selected: ativo,
      button: true,
      label: info.rotulo,
      child: InkResponse(
        onTap: onTap,
        highlightShape: BoxShape.rectangle,
        containedInkWell: true,
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  ativo ? info.iconeAtivo : info.icone,
                  key: ValueKey(ativo),
                  size: 24,
                  color: ativo ? corAtiva : c.abaInativa,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                info.rotulo,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: context.textos.labelSmall?.copyWith(
                  color: ativo ? corAtiva : c.abaInativa,
                  fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemTour extends StatelessWidget {
  final IconData icone;
  final String texto;
  const _ItemTour({required this.icone, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Espaco.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 22),
          const SizedBox(width: Espaco.sm),
          Expanded(child: Text(texto, style: context.textos.bodyMedium)),
        ],
      ),
    );
  }
}
