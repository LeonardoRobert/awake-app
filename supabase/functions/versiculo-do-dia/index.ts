// Edge Function "versiculo-do-dia" -- devolve o Versiculo do Dia em NVI
// (Nova Versao Internacional) a partir do "verse of the day" publico do
// Bible Gateway.
//
// Por que existe: a versao WEB do app (docs/app) roda no navegador, e o
// Bible Gateway nao libera CORS -- o navegador bloqueia a chamada
// direta. O app Android/iOS chama o Bible Gateway direto e nao usa esta
// funcao (ver lib/services/versiculo_service.dart).
//
// Deploy (manual, igual as outras funcoes):
//   supabase functions deploy versiculo-do-dia
// Ou colar no editor de Edge Functions do Dashboard. Nao precisa de
// nenhum secret.

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

function limpar(s: string): string {
  return s
    .replace(/&ldquo;|&rdquo;/g, '')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&amp;/g, '&')
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)))
    .replace(/^[“"]+|[”"]+$/g, '')
    .trim();
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const resp = await fetch('https://www.biblegateway.com/votd/get/?format=json&version=NVI-PT');
    if (!resp.ok) throw new Error(`Bible Gateway respondeu ${resp.status}`);
    const { votd } = await resp.json();

    return new Response(
      JSON.stringify({
        texto: limpar(votd.rawtext ?? votd.text ?? ''),
        referencia: limpar(votd.display_ref ?? ''),
        versao: 'NVI',
      }),
      {
        headers: {
          ...corsHeaders,
          'Content-Type': 'application/json',
          // O versiculo muda uma vez por dia -- 1h de cache e' seguro.
          'Cache-Control': 'public, max-age=3600',
        },
      },
    );
  } catch (e) {
    return new Response(JSON.stringify({ erro: String(e) }), {
      status: 502,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
