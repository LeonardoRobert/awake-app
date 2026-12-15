import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/ui/ui.dart';
import '../providers/auth_provider.dart';

/// AppBar das telas internas (Escala, Metas, Treinamentos,
/// Financeiro...). No redesign virou uma barra limpa, na cor do fundo,
/// com o titulo e o botao de voltar -- sem logo e sem cor por
/// ministerio. As abas principais usam [TelaTituloGrande].
///
/// Pra quem e' do Awake continua o atalho de QR Code / Check-in
/// (`showQrButton: false` esconde, ex: dentro das proprias telas de QR).
class AwakeAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final bool showQrButton;
  final Widget? leading;

  const AwakeAppBar({
    super.key,
    required this.title,
    this.actions,
    this.showQrButton = true,
    this.leading,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final isLider = profile?.isLider ?? false;
    final ehAwake = profile?.pertenceAwake ?? false;

    return AppBar(
      leading: leading,
      title: Text(title, overflow: TextOverflow.ellipsis),
      shape: Border(bottom: BorderSide(color: context.cores.borda)),
      actions: [
        ...?actions,
        if (showQrButton && ehAwake)
          IconButton(
            icon: Icon(isLider ? Icones.scanner : Icones.qrCode),
            tooltip: isLider ? 'Check-in' : 'Meu QR Code',
            onPressed: () => context.push(isLider ? '/checkin' : '/meu-qrcode'),
          ),
        const SizedBox(width: Espaco.xxs),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
