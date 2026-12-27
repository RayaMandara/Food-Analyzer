import { corsHeaders, json } from '../_shared/cors.ts';
import { getUser, supabaseAdmin } from '../_shared/supabase.ts';
import { callMimo, extractJson } from '../_shared/mimo.ts';

const SYSTEM_PROMPT =
  'Kamu analis nutrisi makanan. Balas HANYA dengan satu objek JSON valid, ' +
  'tanpa teks lain dan tanpa markdown, dengan kunci persis: ' +
  '{"name":string,"portion_estimate":number,"calories":number,' +
  '"protein_g":number,"carbs_g":number,"fat_g":number,"fiber_g":number,' +
  '"sugar_g":number,"sodium_mg":number,"coach_note":string}. ' +
  'Semua nilai nutrisi dihitung untuk SATU porsi. ' +
  'coach_note adalah satu kalimat saran singkat dalam Bahasa Indonesia.';

function extFromMime(mime: string): string {
  const map: Record<string, string> = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/gif': 'gif',
    'image/bmp': 'bmp',
  };
  return map[mime] ?? 'jpg';
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const user = await getUser(req);
    if (!user) return json({ error: 'Tidak terautentikasi' }, 401);

    const { image_base64, mime_type } = await req.json();
    if (!image_base64 || !mime_type) {
      return json({ error: 'image_base64 dan mime_type wajib diisi' }, 400);
    }

    // 1) Ask MiMo for the nutrition preview (NO database write here).
    const content = await callMimo([
      { role: 'system', content: SYSTEM_PROMPT },
      {
        role: 'user',
        content: [
          {
            type: 'image_url',
            image_url: { url: `data:${mime_type};base64,${image_base64}` },
          },
          { type: 'text', text: 'Analisis makanan pada gambar ini.' },
        ],
      },
    ]);
    const parsed = extractJson(content) as Record<string, unknown>;

    // 2) Store the photo privately under the user's folder.
    let photoUrl: string | null = null;
    try {
      const bytes = Uint8Array.from(atob(image_base64), (c) =>
        c.charCodeAt(0)
      );
      const path = `${user.id}/${Date.now()}.${extFromMime(mime_type)}`;
      await supabaseAdmin.storage.from('meal-photos').upload(path, bytes, {
        contentType: mime_type,
        upsert: false,
      });
      photoUrl = path;
    } catch {
      // Photo storage is best-effort; analysis still succeeds without it.
      photoUrl = null;
    }

    return json({
      name: parsed.name ?? '',
      portion_estimate: Number(parsed.portion_estimate ?? 1),
      calories: Number(parsed.calories ?? 0),
      protein_g: Number(parsed.protein_g ?? 0),
      carbs_g: Number(parsed.carbs_g ?? 0),
      fat_g: Number(parsed.fat_g ?? 0),
      fiber_g: Number(parsed.fiber_g ?? 0),
      sugar_g: Number(parsed.sugar_g ?? 0),
      sodium_mg: Number(parsed.sodium_mg ?? 0),
      coach_note: parsed.coach_note ?? '',
      photo_url: photoUrl,
    });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
