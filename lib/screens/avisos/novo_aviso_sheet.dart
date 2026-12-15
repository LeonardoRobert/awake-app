import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/aviso_model.dart';
import '../../providers/avisos_provider.dart';
import 'avisos_comum.dart';

/// Abre o bottom sheet de "Novo aviso". Depois de publicar, oferece
/// "Enviar no WhatsApp" com o mesmo texto e imagem.
Future<void> abrirNovoAviso(BuildContext context) async {
  final publicado = await mostrarFolha<Aviso>(context, telaCheia: true, builder: (_) => const _FolhaNovoAviso());
  if (publicado == null || !context.mounted) return;
  await mostrarFolha(
    context,
    builder: (ctx) => ConteudoFolha(
      titulo: 'Aviso publicado',
      children: [
        Text(
          'Quer mandar o mesmo aviso nos grupos do WhatsApp?',
          style: ctx.textos.bodyMedium?.copyWith(color: ctx.cores.textoSecundario),
        ),
        const SizedBox(height: Espaco.lg),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(ctx).pop();
            enviarAvisoNoWhatsApp(context, publicado);
          },
          icon: const Icon(Icones.whatsapp, size: 20),
          label: const Text('Enviar no WhatsApp'),
        ),
        const SizedBox(height: Espaco.xs),
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Agora não')),
      ],
    ),
  );
}

class _FolhaNovoAviso extends ConsumerStatefulWidget {
  const _FolhaNovoAviso();

  @override
  ConsumerState<_FolhaNovoAviso> createState() => _FolhaNovoAvisoState();
}

class _FolhaNovoAvisoState extends ConsumerState<_FolhaNovoAviso> {
  final _titulo = TextEditingController();
  final _texto = TextEditingController();
  final _link = TextEditingController();
  bool _igreja = false;
  bool _fixado = false;
  final _ministerios = <String>{};
  final _grupos = <String>{};
  Uint8List? _imagem;
  String? _nomeImagem;
  bool _publicando = false;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    _link.dispose();
    super.dispose();
  }

  bool get _temPublico => _igreja || _ministerios.isNotEmpty || _grupos.isNotEmpty;
  bool get _podePublicar => !_publicando && _texto.text.trim().isNotEmpty && _temPublico;

  Future<void> _escolherImagem() async {
    final arquivo = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (arquivo == null) return;
    final bytes = await arquivo.readAsBytes();
    setState(() {
      _imagem = bytes;
      _nomeImagem = arquivo.name;
    });
  }

  Future<void> _publicar() async {
    setState(() => _publicando = true);
    final servico = ref.read(avisosServiceProvider);
    try {
      String? urlImagem;
      if (_imagem != null) urlImagem = await servico.enviarImagem(_imagem!, _nomeImagem ?? 'aviso.jpg');
      final id = await servico.publicar(
        texto: _texto.text,
        titulo: _titulo.text,
        imagemUrl: urlImagem,
        linkUrl: _link.text,
        igreja: _igreja,
        ministerios: _ministerios.toList(),
        grupos: _grupos.toList(),
        fixado: _fixado,
      );
      ref.invalidate(feedAvisosProvider);
      final aviso = await servico.detalhe(id);
      if (mounted) Navigator.of(context).pop(aviso);
    } catch (e) {
      if (mounted) {
        setState(() => _publicando = false);
        avisar(context, 'Não foi possível publicar: ${mensagemDeErroAmigavel(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final publicos = ref.watch(publicosDisponiveisProvider).valueOrNull ?? const PublicosDisponiveis();

    return Column(
      children: [
        Expanded(
          child: ConteudoFolha(
            titulo: 'Novo aviso',
            children: [
              TextField(
                controller: _titulo,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Título (opcional)'),
              ),
              const SizedBox(height: Espaco.sm),
              TextField(
                controller: _texto,
                minLines: 5,
                maxLines: 12,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Escreva o aviso'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: Espaco.sm),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(hintText: 'Link (opcional)', prefixIcon: Icon(Icones.link, size: 20)),
              ),
              const SizedBox(height: Espaco.sm),
              if (_imagem == null)
                OutlinedButton.icon(
                  onPressed: _escolherImagem,
                  icon: const Icon(Icones.banner, size: 20),
                  label: const Text('Adicionar imagem'),
                )
              else
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: Raio.cardCompactoBr,
                      child: Image.memory(_imagem!, height: 180, width: double.infinity, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: Espaco.xs,
                      right: Espaco.xs,
                      child: IconButton.filledTonal(
                        tooltip: 'Remover imagem',
                        onPressed: () => setState(() => _imagem = null),
                        icon: const Icon(Icones.fechar, size: 18),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: Espaco.lg),
              Text('Para quem é?', style: context.textos.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: Espaco.xs),
              Wrap(
                spacing: Espaco.xs,
                runSpacing: Espaco.xs,
                children: [
                  if (publicos.igreja)
                    FilterChip(
                      label: const Text('Igreja toda'),
                      selected: _igreja,
                      onSelected: (v) => setState(() => _igreja = v),
                    ),
                  for (final (slug, nome) in publicos.ministerios)
                    FilterChip(
                      label: Text(nome),
                      selected: _ministerios.contains(slug),
                      onSelected: _igreja
                          ? null
                          : (v) => setState(() => v ? _ministerios.add(slug) : _ministerios.remove(slug)),
                    ),
                  for (final (id, nome) in publicos.grupos)
                    FilterChip(
                      label: Text('Grupo $nome'),
                      selected: _grupos.contains(id),
                      onSelected: _igreja ? null : (v) => setState(() => v ? _grupos.add(id) : _grupos.remove(id)),
                    ),
                ],
              ),
              if (_igreja) ...[
                const SizedBox(height: Espaco.xs),
                Text('Todos os membros vão ver este aviso.', style: context.textos.bodySmall),
              ],
              if (publicos.igreja) ...[
                const SizedBox(height: Espaco.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fixar no topo'),
                  subtitle: const Text('Aparece antes dos outros avisos'),
                  value: _fixado,
                  onChanged: (v) => setState(() => _fixado = v),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(Espaco.tela, Espaco.sm, Espaco.tela, Espaco.md),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.borda))),
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _podePublicar ? _publicar : null,
                child: Text(_publicando ? 'Publicando…' : (_temPublico ? 'Publicar' : 'Escolha para quem é')),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
