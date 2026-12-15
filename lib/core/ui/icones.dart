import 'package:flutter/widgets.dart';

/// Icones do app -- Phosphor, estilo Regular (linha fina e
/// consistente). O estado ATIVO (aba selecionada, item salvo) usa a
/// variante Fill do mesmo icone. Centralizado aqui pra trocar o
/// conjunto inteiro num lugar so, se um dia precisar.
///
/// Fontes de icone do Phosphor (MIT) embutidas em assets/fonts -- o
/// pacote phosphor_flutter nao compila nas versoes novas do Flutter
/// (IconData virou classe final), entao usamos as fontes direto.
const _regular = 'PhosphorRegular';
const _preenchido = 'PhosphorFill';

class Icones {
  // Abas
  static const IconData inicio = IconData(0xe2c2, fontFamily: _regular);
  static const IconData inicioAtivo = IconData(0xe2c2, fontFamily: _preenchido);
  static const IconData explorar = IconData(0xe3d2, fontFamily: _regular);
  static const IconData explorarAtivo = IconData(0xe3d2, fontFamily: _preenchido);
  static const IconData agenda = IconData(0xe10a, fontFamily: _regular);
  static const IconData agendaAtivo = IconData(0xe10a, fontFamily: _preenchido);
  static const IconData avisos = IconData(0xe324, fontFamily: _regular);
  static const IconData avisosAtivo = IconData(0xe324, fontFamily: _preenchido);
  static const IconData oracao = IconData(0xecc8, fontFamily: _regular);
  static const IconData oracaoAtivo = IconData(0xecc8, fontFamily: _preenchido);
  static const IconData escalas = IconData(0xe712, fontFamily: _regular);
  static const IconData escalasAtivo = IconData(0xe712, fontFamily: _preenchido);

  // Acoes
  static const IconData compartilhar = IconData(0xeaf0, fontFamily: _regular);
  static const IconData salvar = IconData(0xe0ea, fontFamily: _regular);
  static const IconData salvo = IconData(0xe0ea, fontFamily: _preenchido);
  static const IconData buscar = IconData(0xe30c, fontFamily: _regular);
  static const IconData mais = IconData(0xe3d4, fontFamily: _regular);
  static const IconData fechar = IconData(0xe4f6, fontFamily: _regular);
  static const IconData voltar = IconData(0xe138, fontFamily: _regular);
  static const IconData avancar = IconData(0xe13a, fontFamily: _regular);
  static const IconData editar = IconData(0xe3b4, fontFamily: _regular);
  static const IconData apagar = IconData(0xe4a6, fontFamily: _regular);
  static const IconData confirmar = IconData(0xe182, fontFamily: _regular);
  static const IconData baixar = IconData(0xe20c, fontFamily: _regular);
  static const IconData camera = IconData(0xe10e, fontFamily: _regular);
  static const IconData adicionarCalendario = IconData(0xe714, fontFamily: _regular);
  static const IconData play = IconData(0xe3d0, fontFamily: _preenchido);
  static const IconData linkExterno = IconData(0xe5de, fontFamily: _regular);
  static const IconData maisOpcoes = IconData(0xe208, fontFamily: _regular);

  // Informacao
  static const IconData horario = IconData(0xe19a, fontFamily: _regular);
  static const IconData local = IconData(0xe316, fontFamily: _regular);
  static const IconData repetir = IconData(0xe3f6, fontFamily: _regular);
  static const IconData grupo = IconData(0xe68e, fontFamily: _regular);
  static const IconData info = IconData(0xe2ce, fontFamily: _regular);
  static const IconData biblia = IconData(0xe8f2, fontFamily: _regular);
  static const IconData ingresso = IconData(0xe490, fontFamily: _regular);
  static const IconData lista = IconData(0xe2f2, fontFamily: _regular);
  static const IconData mes = IconData(0xe7b4, fontFamily: _regular);

  // Perfil / menus
  static const IconData anotacoes = IconData(0xe34c, fontFamily: _regular);
  static const IconData salvos = IconData(0xe5f0, fontFamily: _regular);
  static const IconData pedidos = IconData(0xecc8, fontFamily: _regular);
  static const IconData servir = IconData(0xe810, fontFamily: _regular);
  static const IconData contribua = IconData(0xe2a8, fontFamily: _regular);
  static const IconData redes = IconData(0xe28e, fontFamily: _regular);
  static const IconData quemSomos = IconData(0xecea, fontFamily: _regular);
  static const IconData configuracoes = IconData(0xe272, fontFamily: _regular);
  static const IconData aparencia = IconData(0xe18c, fontFamily: _regular);
  static const IconData notificacoes = IconData(0xe0ce, fontFamily: _regular);
  static const IconData conta = IconData(0xe4c4, fontFamily: _regular);
  static const IconData termos = IconData(0xe40c, fontFamily: _regular);
  static const IconData sair = IconData(0xe42a, fontFamily: _regular);
  static const IconData pessoa = IconData(0xe4c2, fontFamily: _regular);

  // Servir / lideranca
  static const IconData escala = IconData(0xe198, fontFamily: _regular);
  static const IconData metas = IconData(0xe47c, fontFamily: _regular);
  static const IconData treinamentos = IconData(0xe62c, fontFamily: _regular);
  static const IconData qrCode = IconData(0xe3e6, fontFamily: _regular);
  static const IconData scanner = IconData(0xebb6, fontFamily: _regular);
  static const IconData visitante = IconData(0xe4d0, fontFamily: _regular);
  static const IconData dashboard = IconData(0xe150, fontFamily: _regular);
  static const IconData caixaEntrada = IconData(0xe4aa, fontFamily: _regular);
  static const IconData banner = IconData(0xe2ca, fontFamily: _regular);
  static const IconData material = IconData(0xe39a, fontFamily: _regular);
  static const IconData contador = IconData(0xe36c, fontFamily: _regular);
  static const IconData ferramentas = IconData(0xeca0, fontFamily: _regular);

  // Avisos
  static const IconData reagir = IconData(0xe436, fontFamily: _regular);
  static const IconData marcarLidos = IconData(0xe53a, fontFamily: _regular);
  static const IconData whatsapp = IconData(0xe5d0, fontFamily: _regular);
  static const IconData fixar = IconData(0xe3e2, fontFamily: _regular);
  static const IconData denunciar = IconData(0xe244, fontFamily: _regular);
  static const IconData enviar = IconData(0xe396, fontFamily: _regular);
  static const IconData comentario = IconData(0xe168, fontFamily: _regular);
  static const IconData comentariosOff = IconData(0xe16a, fontFamily: _regular);
  static const IconData link = IconData(0xe2e2, fontFamily: _regular);

  // Telas antigas (trocados do Material em dez/2026)
  static const IconData sucesso = IconData(0xe184, fontFamily: _preenchido);
  static const IconData circuloVazio = IconData(0xe18a, fontFamily: _regular);
  static const IconData ponto = IconData(0xe18a, fontFamily: _preenchido);
  static const IconData pdf = IconData(0xe702, fontFamily: _regular);
  static const IconData pessoaRemover = IconData(0xe4ce, fontFamily: _regular);
  static const IconData trofeuAtivo = IconData(0xe67e, fontFamily: _preenchido);
  static const IconData trofeu = IconData(0xe67e, fontFamily: _regular);
  static const IconData copiar = IconData(0xe1ca, fontFamily: _regular);
  static const IconData adicionarFoto = IconData(0xe2cc, fontFamily: _regular);
  static const IconData sol = IconData(0xe472, fontFamily: _regular);
  static const IconData tarde = IconData(0xe540, fontFamily: _regular);
  static const IconData noite = IconData(0xe58e, fontFamily: _regular);
  static const IconData alerta = IconData(0xe4e0, fontFamily: _regular);
  static const IconData olho = IconData(0xe220, fontFamily: _regular);
  static const IconData olhoFechado = IconData(0xe224, fontFamily: _regular);
  static const IconData tabela = IconData(0xe476, fontFamily: _regular);
  static const IconData sincronizar = IconData(0xe094, fontFamily: _regular);
  static const IconData atualizar = IconData(0xe036, fontFamily: _regular);
  static const IconData menos = IconData(0xe32a, fontFamily: _regular);
  static const IconData adicionarLista = IconData(0xe2f8, fontFamily: _regular);
  static const IconData telefone = IconData(0xe3b8, fontFamily: _regular);
  static const IconData ampulheta = IconData(0xe2b2, fontFamily: _regular);
  static const IconData facebook = IconData(0xe226, fontFamily: _regular);
  static const IconData erro = IconData(0xe4e2, fontFamily: _regular);
  static const IconData email = IconData(0xe218, fontFamily: _regular);
  static const IconData arrastar = IconData(0xeae2, fontFamily: _regular);
  static const IconData cartao = IconData(0xe1d2, fontFamily: _regular);
  static const IconData aniversario = IconData(0xe780, fontFamily: _regular);
  static const IconData lideranca = IconData(0xe706, fontFamily: _regular);
}
