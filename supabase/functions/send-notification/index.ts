// Supabase Edge Function: send-notification
//
// Recebe uma lista de profile_id (pessoas do app) + titulo + mensagem,
// e dispara a notificacao push de verdade via OneSignal. So essa
// funcao tem acesso a REST API Key do OneSignal -- ela nunca fica
// exposta no app (nem no codigo, nem no navegador).
//
// Chamada apenas pelo banco (via gatilhos/triggers), nunca direto
// pelo app.
//
// "dados" vai como `data` pro OneSignal -- o app le isso no toque da
// notificacao (lib/services/notification_service.dart) pra abrir o
// aviso/evento certo (ex: {tipo: 'aviso', aviso_id: ...}).
//
// Copia versionada em dez/2026 (antes so existia no painel do Supabase).

import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const ONESIGNAL_APP_ID = "72736b79-2f73-4ff3-8171-f8bace6038ae";
const ONESIGNAL_REST_API_KEY = Deno.env.get("ONESIGNAL_REST_API_KEY");

Deno.serve(async (req) => {
  try {
    const { profileIds, titulo, mensagem, dados } = await req.json();

    if (!profileIds || !Array.isArray(profileIds) || profileIds.length === 0) {
      return new Response(JSON.stringify({ ok: true, motivo: "sem destinatarios" }), {
        headers: { "Content-Type": "application/json" },
      });
    }

    if (!ONESIGNAL_REST_API_KEY) {
      return new Response(
        JSON.stringify({ ok: false, erro: "ONESIGNAL_REST_API_KEY nao configurada" }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      );
    }

    const resposta = await fetch("https://onesignal.com/api/v1/notifications", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Basic ${ONESIGNAL_REST_API_KEY}`,
      },
      body: JSON.stringify({
        app_id: ONESIGNAL_APP_ID,
        include_external_user_ids: profileIds,
        headings: { en: titulo, pt: titulo },
        contents: { en: mensagem, pt: mensagem },
        data: dados ?? {},
      }),
    });

    const resultado = await resposta.json();
    return new Response(JSON.stringify({ ok: resposta.ok, resultado }), {
      status: resposta.ok ? 200 : 500,
      headers: { "Content-Type": "application/json" },
    });
  } catch (erro) {
    return new Response(JSON.stringify({ ok: false, erro: String(erro) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
