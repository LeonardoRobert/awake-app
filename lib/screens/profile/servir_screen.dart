import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/agenda_util.dart';
import '../../core/ui/ui.dart';
import '../../models/profile_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/escala_servico_service.dart';
import '../../widgets/link_formulario_visitante.dart';
import '../admin/lideres_admin_screen.dart';
import '../admin/moderacao_screen.dart';
import '../calendar/escala_grade_screen.dart';
import '../calendar/outdoors_admin_screen.dart';
import '../messages/admin_mensagens_screen.dart';
import '../metas/metas_screen.dart';
import '../pages/meus_conteudos_screen.dart';
import '../volunteering/admin_visitantes_screen.dart';
import '../volunteering/dashboard_ministerio_screen.dart';
import '../volunteering/ferramentas_lideranca_screen.dart';
import '../volunteering/shifts_screen.dart';

/// "Servir": reune tudo de voluntariado e lideranca que antes ficava
/// espalhado em abas (Escala, Metas, QR do Awake) e no menu do Perfil.
/// Mesmas telas e mesmas regras de permissao de antes -- so mudou o
/// lugar de onde se abre.
class ServirScreen extends ConsumerWidget {
  const ServirScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(currentProfileProvider).valueOrNull;
    void abrir(Widget tela) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));

    if (perfil == null) {
      return const Scaffold(body: Padding(padding: EdgeInsets.all(Espaco.tela), child: EsqueletoLista()));
    }

    final awake = perfil.pertenceAwake;
    final liderServico = perfil.ministerios
        .where((m) => m.ehLider && ministeriosComEscalaServico.contains(m.ministerio))
        .toList();
    final ministeriosLiderados = perfil.ministerios.where((m) => m.ehLider).toList();
    final veVisitantes =
        perfil.isAdmin || perfil.ministerios.any((m) => m.ehLider && m.ministerio == 'awake');

    return TelaTituloGrande(
      titulo: 'Servir',
      mostrarAvatar: false,
      slivers: [
        SliverTela.box(
          GrupoLista(titulo: 'Você', itens: [
            if (awake)
              ItemLista(
                icone: Icones.escala,
                titulo: 'Escala Awake',
                subtitulo: 'Inscreva-se nos horários disponíveis',
                onTap: () => abrir(const ShiftsScreen()),
              ),
            if (awake)
              ItemLista(
                icone: Icones.metas,
                titulo: perfil.isLider ? 'Metas e dashboard' : 'Metas e troféus',
                onTap: () => abrir(const MetasScreen()),
              ),
            if (awake && !perfil.isLider)
              ItemLista(
                icone: Icones.qrCode,
                titulo: 'Meu QR Code',
                subtitulo: 'Para o check-in nas escalas',
                onTap: () => context.push('/meu-qrcode'),
              ),
            ItemLista(
              icone: Icones.treinamentos,
              titulo: 'Treinamentos',
              onTap: () => context.push('/treinamentos'),
            ),
          ]),
        ),
        // Se auto-esconde quando a pessoa nao esta escalada hoje em
        // Recepcao/Primeira Vez. Quem lidera ja tem isso dentro das
        // Ferramentas da Lideranca.
        if (!perfil.ehLiderDeAlgumMinisterio)
          SliverTela.box(const LinkFormularioVisitante(), topo: Espaco.md),
        if (perfil.ehLiderDeAlgumMinisterio)
          SliverTela.box(
            GrupoLista(titulo: 'Liderança', itens: [
              ItemLista(
                icone: Icones.ferramentas,
                titulo: 'Ferramentas da liderança',
                subtitulo: 'Contador, check-in em massa, visitante',
                onTap: () => abrir(const FerramentasLiderancaScreen()),
              ),
              if (perfil.isLider)
                ItemLista(
                  icone: Icones.scanner,
                  titulo: 'Check-in por QR Code',
                  onTap: () => context.push('/checkin'),
                ),
              for (final m in liderServico)
                ItemLista(
                  icone: Icones.escala,
                  titulo: 'Escala mensal · ${m.ministerio.labelMinisterio}',
                  onTap: () => abrir(EscalaGradeScreen(ministerio: m.ministerio)),
                ),
              for (final m in ministeriosLiderados)
                ItemLista(
                  icone: Icones.dashboard,
                  titulo: 'Dashboard · ${nomeMinisterio(m.ministerio)}',
                  onTap: () => abrir(DashboardMinisterioScreen(ministerio: m.ministerio)),
                ),
              if (veVisitantes)
                ItemLista(
                  icone: Icones.visitante,
                  titulo: 'Visitantes · Primeira vez',
                  onTap: () => abrir(const AdminVisitantesScreen()),
                ),
            ]),
            topo: Espaco.lg,
          ),
        if (perfil.isAdmin)
          SliverTela.box(
            GrupoLista(titulo: 'Administração', itens: [
              ItemLista(
                icone: Icones.termos,
                titulo: 'Moderação',
                subtitulo: 'Aprovar testemunhos e ver denúncias',
                onTap: () => abrir(const ModeracaoScreen()),
              ),
              ItemLista(
                icone: Icones.grupo,
                titulo: 'Líderes',
                subtitulo: 'Ministérios e grupos pequenos',
                onTap: () => abrir(const LideresAdminScreen()),
              ),
              ItemLista(
                icone: Icones.caixaEntrada,
                titulo: 'Caixa de entrada',
                subtitulo: 'Pedidos de oração, testemunhos e questionários',
                onTap: () => abrir(const AdminMensagensScreen()),
              ),
              ItemLista(
                icone: Icones.banner,
                titulo: 'Outdoors',
                subtitulo: 'Banners de divulgação',
                onTap: () => abrir(const OutdoorsAdminScreen()),
              ),
              ItemLista(
                icone: Icones.material,
                titulo: 'Materiais dos cultos',
                subtitulo: 'Anexar PDF aos vídeos',
                onTap: () => abrir(const MeusConteudosScreen()),
              ),
            ]),
            topo: Espaco.lg,
          ),
      ],
    );
  }
}
