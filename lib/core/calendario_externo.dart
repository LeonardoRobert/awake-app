import 'package:add_2_calendar/add_2_calendar.dart' as cal;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/event_model.dart';

/// "Adicionar ao meu calendario".
/// - Android/iOS: abre a tela nativa de novo evento do calendario do
///   aparelho, ja preenchida (add_2_calendar).
/// - Web: abre o Google Agenda com o evento preenchido.
///
/// [inicio] e' a OCORRENCIA escolhida (pra evento recorrente, a data
/// especifica que a pessoa abriu), com os digitos locais de Brasilia.
Future<bool> adicionarAoCalendario(EventModel evento, DateTime inicio) async {
  final duracao = (evento.dataFim != null && evento.dataFim!.isAfter(evento.dataInicio))
      ? evento.dataFim!.difference(evento.dataInicio)
      : const Duration(hours: 2);
  // Evento de varios dias: cada ocorrencia ocupa so aquele dia.
  final fim = duracao.inHours > 12 ? inicio.add(const Duration(hours: 2)) : inicio.add(duracao);

  if (kIsWeb) {
    String fmt(DateTime d) => DateFormat("yyyyMMdd'T'HHmmss").format(d);
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': evento.titulo,
      'dates': '${fmt(inicio)}/${fmt(fim)}',
      'ctz': 'America/Sao_Paulo',
      if (evento.local != null) 'location': evento.local!,
      if (evento.descricao != null) 'details': evento.descricao!,
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  return cal.Add2Calendar.addEvent2Cal(cal.Event(
    title: evento.titulo,
    description: evento.descricao,
    location: evento.local,
    startDate: inicio,
    endDate: fim,
    timeZone: 'America/Sao_Paulo',
  ));
}
