import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/erro_amigavel.dart';
import '../../core/ui/ui.dart';
import '../../models/oracao_model.dart';
import '../../providers/avisos_provider.dart';
import '../../providers/oracao_provider.dart';

/// Administracao: lideres de cada ministerio e de cada grupo pequeno
/// (Genesis, Next, One...). Grupos novos podem ser criados aqui.
class LideresAdminScreen extends ConsumerStatefulWidget {
  const LideresAdminScreen({super.key});

  @override
  ConsumerState<LideresAdminScreen> createState() => _LideresAdminScreenState();
}

class _LideresAdminScreenState extends ConsumerState<LideresAdminScreen> {
  bool _grupos = false;

  Future<void> _novoGrupo() async {
    final ctrl = TextEditingController();
    final nome = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo grupo pequeno'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Nome do grupo'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('Criar')),
        ],
      ),
    );
    if (nome == null || nome.trim().isEmpty) return;
    try {
      await ref.read(oracaoServiceProvider).criarGrupo(nome);
      ref.invalidate(gruposAdminProvider);
      ref.invalidate(publicosDisponiveisProvider);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível criar: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_grupos ? gruposAdminProvider : ministeriosAdminProvider);
    return TelaTituloGrande(
      titulo: 'Líderes',
      mostrarAvatar: false,
      acoes: [
        if (_grupos) IconButton(tooltip: 'Novo grupo', icon: const Icon(Icones.mais), onPressed: _novoGrupo),
      ],
      onRefresh: () async {
        ref.invalidate(gruposAdminProvider);
        ref.invalidate(ministeriosAdminProvider);
      },
      slivers: [
        SliverTela.box(
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Ministérios')),
              ButtonSegment(value: true, label: Text('Grupos pequenos')),
            ],
            selected: {_grupos},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _grupos = s.first),
          ),
        ),
        ...async.when(
          loading: () => [SliverTela.box(const EsqueletoLista(itens: 6), topo: Espaco.md)],
          error: (e, _) => [SliverTela.box(EstadoErro(mensagem: mensagemDeErroAmigavel(e)))],
          data: (lista) => [
            SliverTela.box(
              GrupoLista(itens: [
                for (final eq in lista)
                  ItemLista(
                    titulo: eq.ativo ? eq.nome : '${eq.nome} (inativo)',
                    subtitulo: [
                      eq.lideres.isEmpty ? 'Sem líder' : eq.lideres.map((l) => l.nome.split(' ').first).join(', '),
                      '${eq.totalMembros} ${eq.totalMembros == 1 ? 'pessoa' : 'pessoas'}',
                    ].join(' · '),
                    onTap: () => mostrarFolha(
                      context,
                      telaCheia: true,
                      builder: (_) => _FolhaEquipe(equipe: eq, ehGrupo: _grupos),
                    ),
                  ),
              ]),
              topo: Espaco.md,
            ),
            if (_grupos)
              SliverTela.box(
                Text(
                  'Genesis, Next e One incluem automaticamente quem é do Awake, pela categoria do perfil.',
                  style: context.textos.bodySmall,
                ),
                topo: Espaco.sm,
              ),
          ],
        ),
      ],
    );
  }
}

class _FolhaEquipe extends ConsumerStatefulWidget {
  final EquipeAdmin equipe;
  final bool ehGrupo;
  const _FolhaEquipe({required this.equipe, required this.ehGrupo});

  @override
  ConsumerState<_FolhaEquipe> createState() => _FolhaEquipeState();
}

class _FolhaEquipeState extends ConsumerState<_FolhaEquipe> {
  late List<PessoaResumo> _lideres = [...widget.equipe.lideres];
  late bool _ativo = widget.equipe.ativo;
  final _busca = TextEditingController();
  List<PessoaResumo> _resultados = [];
  Timer? _debounce;

  @override
  void dispose() {
    _busca.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _buscar(String termo) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (termo.trim().length < 2) {
        if (mounted) setState(() => _resultados = []);
        return;
      }
      try {
        final r = await ref.read(oracaoServiceProvider).buscarPessoas(termo);
        if (mounted) setState(() => _resultados = r);
      } catch (_) {}
    });
  }

  Future<void> _definir(PessoaResumo p, bool lider) async {
    final servico = ref.read(oracaoServiceProvider);
    try {
      if (widget.ehGrupo) {
        await servico.definirLiderGrupo(p.id!, widget.equipe.chave, lider);
      } else {
        await servico.definirLiderMinisterio(p.id!, widget.equipe.chave, lider);
      }
      setState(() {
        if (lider) {
          if (!_lideres.any((l) => l.id == p.id)) _lideres.add(p);
          _busca.clear();
          _resultados = [];
        } else {
          _lideres.removeWhere((l) => l.id == p.id);
        }
      });
      ref.invalidate(gruposAdminProvider);
      ref.invalidate(ministeriosAdminProvider);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
    }
  }

  Future<void> _alternarAtivo(bool v) async {
    try {
      await ref.read(oracaoServiceProvider).definirGrupoAtivo(widget.equipe.chave, v);
      setState(() => _ativo = v);
      ref.invalidate(gruposAdminProvider);
    } catch (e) {
      if (mounted) avisar(context, 'Não foi possível salvar: ${mensagemDeErroAmigavel(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return ConteudoFolha(
      titulo: widget.equipe.nome,
      children: [
        Text('Líderes', style: context.textos.labelMedium?.copyWith(color: c.textoSecundario)),
        const SizedBox(height: Espaco.xs),
        if (_lideres.isEmpty)
          Text('Ninguém lidera ainda.', style: context.textos.bodyMedium)
        else
          for (final l in _lideres)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Espaco.xxs),
              child: Row(
                children: [
                  Avatar(nome: l.nome, fotoUrl: l.fotoUrl, tamanho: 36),
                  const SizedBox(width: Espaco.sm),
                  Expanded(child: Text(l.nome, style: context.textos.bodyLarge)),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: c.aoVivo),
                    onPressed: () => _definir(l, false),
                    child: const Text('Remover'),
                  ),
                ],
              ),
            ),
        const SizedBox(height: Espaco.md),
        TextField(
          controller: _busca,
          onChanged: _buscar,
          decoration: const InputDecoration(
            hintText: 'Adicionar líder: buscar pelo nome',
            prefixIcon: Icon(Icones.buscar, size: 20),
          ),
        ),
        for (final p in _resultados.where((r) => !_lideres.any((l) => l.id == r.id)))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Avatar(nome: p.nome, fotoUrl: p.fotoUrl, tamanho: 36),
            title: Text(p.nome),
            trailing: TextButton(onPressed: () => _definir(p, true), child: const Text('Tornar líder')),
          ),
        if (!widget.ehGrupo) ...[
          const SizedBox(height: Espaco.sm),
          Text(
            'Quem ainda não participa do ministério passa a participar ao virar líder.',
            style: context.textos.bodySmall,
          ),
        ],
        if (widget.ehGrupo) ...[
          const SizedBox(height: Espaco.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Grupo ativo'),
            subtitle: const Text('Grupos inativos não aparecem para publicar avisos'),
            value: _ativo,
            onChanged: _alternarAtivo,
          ),
        ],
      ],
    );
  }
}
