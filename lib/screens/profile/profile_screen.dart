import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/agenda_util.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/profile_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/avisos_provider.dart';
import '../../services/notification_service.dart';
import '../avisos/meus_avisos_screen.dart';
import '../financeiro/financeiro_screen.dart';
import '../pages/nossas_paginas_screen.dart';
import '../pages/quem_somos_screen.dart';
import 'configuracoes_screen.dart';
import 'meus_pedidos_screen.dart';
import 'minhas_anotacoes_screen.dart';
import 'salvos_screen.dart';
import 'servir_screen.dart';

/// Perfil (abre pelo avatar no header de qualquer aba): foto, nome,
/// grupo pequeno, ministerios, e os atalhos pessoais.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _enviandoFoto = false;

  Future<void> _trocarFoto() async {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (arquivo == null) return;

    setState(() => _enviandoFoto = true);
    try {
      final Uint8List bytes = await arquivo.readAsBytes();
      await ref.read(authServiceProvider).uploadFotoPerfil(bytes, arquivo.name);
      ref.invalidate(currentProfileProvider);
    } catch (e) {
      if (mounted) avisar(context, 'Erro ao enviar foto: ${mensagemDeErroAmigavel(e)}');
    } finally {
      if (mounted) setState(() => _enviandoFoto = false);
    }
  }

  void _abrir(Widget tela) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));

  Future<void> _sair() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text('Você vai precisar entrar de novo com seu e-mail e senha.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sair')),
        ],
      ),
    );
    if (confirmou != true) return;
    await NotificationService.logoutUser();
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final perfilAsync = ref.watch(currentProfileProvider);
    final podePublicarAvisos = ref.watch(publicosDisponiveisProvider).valueOrNull?.podePublicar ?? false;

    return TelaTituloGrande(
      titulo: 'Perfil',
      mostrarAvatar: false,
      onRefresh: () => ref.refresh(currentProfileProvider.future),
      slivers: [
        ...perfilAsync.when(
          loading: () => [SliverTela.box(const EsqueletoLista(itens: 3))],
          error: (e, _) => [
            SliverTela.box(EstadoErro(
              mensagem: mensagemDeErroAmigavel(e),
              onTentarDeNovo: () => ref.invalidate(currentProfileProvider),
            )),
          ],
          data: (perfil) {
            if (perfil == null) {
              return [SliverTela.box(const EstadoVazio(titulo: 'Perfil não encontrado'))];
            }
            return [
              SliverTela.box(_Cabecalho(perfil: perfil, enviandoFoto: _enviandoFoto, onTrocarFoto: _trocarFoto)),
              SliverTela.box(
                GrupoLista(itens: [
                  ItemLista(
                    icone: Icones.anotacoes,
                    titulo: 'Minhas anotações',
                    subtitulo: 'Suas anotações dos cultos',
                    onTap: () => _abrir(const MinhasAnotacoesScreen()),
                  ),
                  ItemLista(
                    icone: Icones.salvos,
                    titulo: 'Salvos',
                    subtitulo: 'Versículos e cultos',
                    onTap: () => _abrir(const SalvosScreen()),
                  ),
                  ItemLista(
                    icone: Icones.pedidos,
                    titulo: 'Meus pedidos de oração',
                    onTap: () => _abrir(const MeusPedidosScreen()),
                  ),
                  if (podePublicarAvisos)
                    ItemLista(
                      icone: Icones.avisos,
                      titulo: 'Meus avisos publicados',
                      onTap: () => _abrir(const MeusAvisosScreen()),
                    ),
                ]),
                topo: Espaco.lg,
              ),
              SliverTela.box(
                GrupoLista(itens: [
                  ItemLista(
                    icone: Icones.servir,
                    titulo: 'Servir',
                    subtitulo: perfil.ehLiderDeAlgumMinisterio
                        ? 'Escalas, treinamentos e ferramentas da liderança'
                        : 'Escalas, treinamentos e QR Code',
                    onTap: () => _abrir(const ServirScreen()),
                  ),
                ]),
                topo: Espaco.md,
              ),
              SliverTela.box(
                GrupoLista(titulo: 'Igreja', itens: [
                  ItemLista(
                    icone: Icones.contribua,
                    titulo: 'Contribua',
                    subtitulo: 'Pix e dados bancários',
                    onTap: () => _abrir(const FinanceiroScreen()),
                  ),
                  ItemLista(
                    icone: Icones.quemSomos,
                    titulo: 'Quem somos',
                    onTap: () => _abrir(const QuemSomosScreen()),
                  ),
                  ItemLista(
                    icone: Icones.redes,
                    titulo: 'Redes da igreja',
                    onTap: () => _abrir(const NossasPaginasScreen()),
                  ),
                ]),
                topo: Espaco.lg,
              ),
              SliverTela.box(
                GrupoLista(itens: [
                  ItemLista(
                    icone: Icones.configuracoes,
                    titulo: 'Configurações',
                    subtitulo: 'Aparência e conta',
                    onTap: () => _abrir(const ConfiguracoesScreen()),
                  ),
                  ItemLista(icone: Icones.sair, titulo: 'Sair', destrutivo: true, onTap: _sair),
                ]),
                topo: Espaco.lg,
              ),
            ];
          },
        ),
      ],
    );
  }
}

class _Cabecalho extends StatelessWidget {
  final ProfileModel perfil;
  final bool enviandoFoto;
  final VoidCallback onTrocarFoto;
  const _Cabecalho({required this.perfil, required this.enviandoFoto, required this.onTrocarFoto});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final ministerios = perfil.ministerios.map((m) => m.ministerio).where((m) => !m.startsWith('casais_')).toList();
    final temGrupoCasais = perfil.ministerios.any((m) => m.ministerio.startsWith('casais_'));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: 'Trocar foto de perfil',
          child: GestureDetector(
            onTap: enviandoFoto ? null : onTrocarFoto,
            child: Stack(
              children: [
                Avatar(nome: perfil.nome, fotoUrl: perfil.fotoUrl, tamanho: 76),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: c.superficie,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.fundo, width: 2),
                    ),
                    child: enviandoFoto
                        ? const Padding(
                            padding: EdgeInsets.all(6),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(Icones.camera, size: 15, color: c.textoPrimario),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: Espaco.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(perfil.nome, style: context.textos.titleLarge),
              if (perfil.categoria != null) ...[
                const SizedBox(height: 2),
                Text('Grupo ${perfil.categoria!.label}', style: context.textos.bodyMedium?.copyWith(color: c.textoSecundario)),
              ],
              if (ministerios.isNotEmpty || temGrupoCasais) ...[
                const SizedBox(height: Espaco.sm),
                Wrap(
                  spacing: Espaco.xs,
                  runSpacing: Espaco.xs,
                  children: [
                    for (final m in ministerios) Tag(nomeMinisterio(m)),
                    if (temGrupoCasais) const Tag('Casais'),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
