import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/cliente_http_retentativa_sessao.dart';
import '../core/env.dart';

/// Inicializacao e acesso central ao cliente Supabase.
class SupabaseService {
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      anonKey: Env.supabaseAnonKey,
      httpClient: ClienteHttpComRetentativaDeSessao(http.Client()),
      // Fluxo IMPLICITO (e nao o PKCE padrao): o link de "Esqueci minha
      // senha" volta com a sessao de recuperacao no proprio link
      // (#access_token=...&type=recovery), entao funciona em QUALQUER
      // aparelho/navegador. No PKCE o link so funcionava no mesmo
      // aparelho que pediu (pedia no app Android, abria no navegador e
      // falhava). O plano gratuito do Supabase nao deixa editar o modelo
      // do e-mail (exige SMTP proprio), por isso a correcao e' aqui.
      // Login normal (e-mail e senha) nao e' afetado.
      authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
