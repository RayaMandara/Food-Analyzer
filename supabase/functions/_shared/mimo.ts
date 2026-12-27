// MiMo pay-as-you-go client. The key lives ONLY here (Edge secret), never in
// the Flutter app. Base URL: https://api.xiaomimimo.com/v1 (OpenAI-compatible).

const MIMO_BASE_URL = Deno.env.get('MIMO_BASE_URL') ??
  'https://api.xiaomimimo.com/v1';
const MIMO_MODEL = Deno.env.get('MIMO_MODEL') ?? 'mimo-v2.6-flash';

export async function callMimo(
  messages: unknown[],
  maxTokens = 2048, fast=false,
): Promise<string> {
  const apiKey = Deno.env.get('MIMO_API_KEY');
  if (!apiKey) throw new Error('MIMO_API_KEY belum di-set');

  const res = await fetch(`${MIMO_BASE_URL}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'api-key': apiKey,
      'Authorization': `Bearer ${apiKey}`,
    },
    body: JSON.stringify({
      model: MIMO_MODEL,
      messages,
      max_completion_tokens: maxTokens,...(fast?{thinking:{type:'disabled'}}:{}),
    }),
  });

  if (!res.ok) {
    throw new Error(`MiMo ${res.status}: ${await res.text()}`);
  }
  const data = await res.json();
  const content = data?.choices?.[0]?.message?.content;
  if (typeof content !== 'string') throw new Error('MiMo: konten kosong');
  return content;
}

/// Extracts the first JSON object from a model reply (handles ``` fences and
/// leading/trailing prose).
export function extractJson(text: string): unknown {
  const fenced = text.match(/```(?:json)?\s*([\s\S]*?)```/);
  const candidate = fenced ? fenced[1] : text;
  const start = candidate.indexOf('{');
  const end = candidate.lastIndexOf('}');
  if (start === -1 || end === -1 || end < start) {
    throw new Error('Tidak menemukan JSON dalam balasan AI');
  }
  return JSON.parse(candidate.slice(start, end + 1));
}
