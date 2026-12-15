import 'package:intl/intl.dart';
import '../core/agenda_util.dart' show nomeMinisterio, ocorrenciasEntre;
import '../models/event_model.dart';
import 'supabase_service.dart';

/// Um culto do mes da escala (mesmos cultos da grade mensal do lider:
/// os eventos gerais da igreja).
class CultoEscala {
  final EventModel evento;
  final DateTime data;
  const CultoEscala(this.evento, this.data);

  String get chave => '${evento.id}|${DateFormat('yyyy-MM-dd').format(data)}';
}

/// Cultos gerais da igreja no mes (a partir de hoje, se for o mes atual).
List<CultoEscala> cultosDoMes(List<EventModel> eventos, int ano, int mes) {
  final hoje = DateTime.now();
  var inicio = DateTime(ano, mes, 1);
  if (ano == hoje.year && mes == hoje.month) inicio = DateTime(hoje.year, hoje.month, hoje.day);
  final fim = DateTime(ano, mes + 1, 0, 23, 59);
  final gerais = eventos.where((e) => e.escopo == EventoEscopo.igreja).toList();
  return ocorrenciasEntre(gerais, inicio, fim).map((o) => CultoEscala(o.event, o.data)).toList();
}

String nomeDoMes(int ano, int mes) => DateFormat('MMMM', 'pt_BR').format(DateTime(ano, mes));

/// Resumo pro lider: membros do ministerio e respostas do mes.
class ResumoDisponibilidade {
  final List<(String id, String nome)> membros;
  // chave do culto -> (profileId -> disponivel)
  final Map<String, Map<String, bool>> porCulto;
  final Set<String> responderam;

  const ResumoDisponibilidade({required this.membros, required this.porCulto, required this.responderam});

  String nome(String id) => membros.firstWhere((m) => m.$1 == id, orElse: () => (id, '—')).$2;
}

class DisponibilidadeService {
  final _client = SupabaseService.client;
  String get _uid => _client.auth.currentUser!.id;

  static String _dia(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// Minhas respostas no mes: chave do culto -> disponivel.
  Future<Map<String, bool>> minhasRespostas(String ministerio, int ano, int mes) async {
    final data = await _client
        .from('disponibilidade_escala')
        .select('evento_id, data_ocorrencia, disponivel')
        .eq('profile_id', _uid)
        .eq('ministerio', ministerio)
        .gte('data_ocorrencia', _dia(DateTime(ano, mes, 1)))
        .lte('data_ocorrencia', _dia(DateTime(ano, mes + 1, 0)));
    return {
      for (final r in data as List)
        '${(r as Map<String, dynamic>)['evento_id']}|${r['data_ocorrencia']}': r['disponivel'] as bool,
    };
  }

  Future<void> responder(String ministerio, CultoEscala culto, bool disponivel) async {
    await _client.from('disponibilidade_escala').upsert({
      'profile_id': _uid,
      'ministerio': ministerio,
      'evento_id': culto.evento.id,
      'data_ocorrencia': _dia(culto.data),
      'disponivel': disponivel,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'profile_id,ministerio,evento_id,data_ocorrencia');
  }

  /// So lider/admin (a funcao devolve null pra quem nao pode).
  Future<ResumoDisponibilidade?> resumo(String ministerio, int ano, int mes) async {
    final data = await _client.rpc('disponibilidade_ministerio', params: {
      'p_ministerio': ministerio,
      'p_inicio': _dia(DateTime(ano, mes, 1)),
      'p_fim': _dia(DateTime(ano, mes + 1, 0)),
    });
    if (data == null) return null;
    final m = data as Map<String, dynamic>;
    final porCulto = <String, Map<String, bool>>{};
    final responderam = <String>{};
    for (final r in (m['respostas'] as List? ?? const [])) {
      final mapa = r as Map<String, dynamic>;
      final pid = mapa['profile_id'] as String;
      porCulto.putIfAbsent('${mapa['evento_id']}|${mapa['data']}', () => {})[pid] = mapa['disponivel'] as bool;
      responderam.add(pid);
    }
    return ResumoDisponibilidade(
      membros: [
        for (final p in (m['membros'] as List? ?? const []))
          ((p as Map<String, dynamic>)['id'] as String, p['nome'] as String? ?? ''),
      ],
      porCulto: porCulto,
      responderam: responderam,
    );
  }

  /// Push pra quem ainda nao respondeu. Devolve quantas pessoas.
  Future<int> lembrar(String ministerio, int ano, int mes) async {
    final n = await _client.rpc('lembrar_disponibilidade', params: {
      'p_ministerio': ministerio,
      'p_inicio': _dia(DateTime(ano, mes, 1)),
      'p_fim': _dia(DateTime(ano, mes + 1, 0)),
      'p_rotulo': '${nomeMinisterio(ministerio)} · ${nomeDoMes(ano, mes)}',
    });
    return (n as num?)?.toInt() ?? 0;
  }
}

const _urlApp = 'https://leonardorobert.github.io/awake-app/app/#';

String linkDisponibilidade(String ministerio, int ano, int mes) =>
    '$_urlApp/disponibilidade/$ministerio?ano=$ano&mes=$mes';

/// Mensagem pronta pro grupo do WhatsApp (*negrito* do WhatsApp).
String textoConvocacao(String ministerio, int ano, int mes) {
  final m = nomeDoMes(ano, mes);
  return '*Escala de ${nomeMinisterio(ministerio)} · ${m[0].toUpperCase()}${m.substring(1)}*\n\n'
      'Marque em quais cultos você pode servir neste mês:\n'
      '${linkDisponibilidade(ministerio, ano, mes)}\n\n'
      '_Também dá pra responder no app Shallom, na aba Escalas._';
}
