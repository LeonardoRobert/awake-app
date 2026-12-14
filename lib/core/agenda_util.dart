import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../models/profile_model.dart' show MinisterioLabel;
import '../widgets/evento_semana_card.dart' show Ocorrencia, compararOcorrencias;

export '../widgets/evento_semana_card.dart' show Ocorrencia, compararOcorrencias;

/// Nome amigavel do ministerio/categoria do evento, como aparece nas
/// tags e chips do redesign. So rotulo de tela -- o valor no banco
/// (escopo) continua o mesmo.
String nomeMinisterioDoEscopo(EventoEscopo escopo) {
  switch (escopo) {
    case EventoEscopo.igreja:
      return 'Geral';
    case EventoEscopo.lideranca:
      return 'Liderança';
    case EventoEscopo.casais:
      return 'Casais';
    case EventoEscopo.homens:
      return 'Homens que Oram';
    case EventoEscopo.mulheres:
      return 'Mães que Oram';
    case EventoEscopo.awake:
      return 'Awake';
    case EventoEscopo.embaixadoresMensageiras:
      return 'Mensageiras e Embaixadores';
    case EventoEscopo.criancas:
      return 'Kids';
    default:
      return escopo.label;
  }
}

/// Nome amigavel de um ministerio (valor de profile_ministerios),
/// usado nas tags do Perfil -- mesmo criterio de [nomeMinisterioDoEscopo].
String nomeMinisterio(String ministerio) {
  switch (ministerio) {
    case 'homens':
      return 'Homens que Oram';
    case 'mulheres':
      return 'Mães que Oram';
    case 'criancas':
      return 'Kids';
    default:
      return ministerio.labelMinisterio;
  }
}

/// Rotulo curto do evento pra tag: tipo (EBD, Culto da Familia...)
/// quando for evento geral da igreja; senao, o ministerio.
String rotuloEvento(EventModel e) {
  if (e.escopo == EventoEscopo.igreja && e.tipo != EventTipo.outro) return e.tipo.label;
  if (e.escopo == EventoEscopo.awake && e.tipo != EventTipo.outro) return 'Awake · ${e.tipo.label}';
  return nomeMinisterioDoEscopo(e.escopo);
}

/// Todas as ocorrencias dos eventos entre [inicio] e [fim], ordenadas.
List<Ocorrencia> ocorrenciasEntre(List<EventModel> eventos, DateTime inicio, DateTime fim) {
  final lista = <Ocorrencia>[];
  for (final e in eventos) {
    for (final d in e.occurrencesBetween(inicio, fim)) {
      lista.add(Ocorrencia(e, d));
    }
  }
  lista.sort(compararOcorrencias);
  return lista;
}

DateTime soData(DateTime d) => DateTime(d.year, d.month, d.day);

bool mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "19h30" / "9h".
String horaCurta(DateTime d) => d.minute == 0 ? '${d.hour}h' : '${d.hour}h${d.minute.toString().padLeft(2, '0')}';

/// "quarta" (sem o "-feira").
String diaSemana(DateTime d) => DateFormat('EEEE', 'pt_BR').format(d).replaceAll('-feira', '');

/// "quarta, 9 de dezembro".
String dataPorExtenso(DateTime d) => '${diaSemana(d)}, ${DateFormat("d 'de' MMMM", 'pt_BR').format(d)}';

/// "hoje", "amanhã", "quarta" (ate 6 dias) ou "12/01".
String quandoRelativo(DateTime d, {DateTime? agora}) {
  final hoje = soData(agora ?? DateTime.now());
  final dias = soData(d).difference(hoje).inDays;
  if (dias == 0) return 'hoje';
  if (dias == 1) return 'amanhã';
  if (dias > 1 && dias < 7) return diaSemana(d);
  return DateFormat('dd/MM').format(d);
}
