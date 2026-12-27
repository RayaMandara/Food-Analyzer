import { corsHeaders, json } from '../_shared/cors.ts';
import { getUser, supabaseAdmin } from '../_shared/supabase.ts';
import { callMimo } from '../_shared/mimo.ts';
import { todayRangeUtc } from '../_shared/date.ts';

const COACH_PROMPT =
  'Kamu adalah coach nutrisi pribadi yang ramah, santai, dan memberi ' +
  'saran praktis dalam Bahasa Indonesia. Gunakan konteks user di bawah ' +
  'untuk menjawab akurat. Jangan mengarang angka yang tidak ada di konteks.';

interface Totals {
  calories: number;
  protein: number;
  carbs: number;
  fat: number;
}

function buildContext(
  profile: Record<string, unknown> | null,
  totals: Totals,
  mealCount: number,
  recent: { role: string; content: string }[],
): string {
  const tz = (profile?.timezone as string) ?? 'Asia/Jakarta';
  const targetCal = Number(profile?.daily_calorie_target ?? 0);
  const targetProtein = Number(profile?.protein_target_g ?? 0);
  const targetCarbs = Number(profile?.carbs_target_g ?? 0);
  const targetFat = Number(profile?.fat_target_g ?? 0);
  const goal = (profile?.goal as string) ?? 'maintain';
  const remaining = targetCal - totals.calories;

  const lines = [
    `Timezone user: ${tz}`,
    `Goal: ${goal}`,
    `Target hari ini: ${targetCal} kkal, protein ${targetProtein}g, karbo ${targetCarbs}g, lemak ${targetFat}g`,
    `Terhari ini (${mealCount} makanan): ${totals.calories} kkal, protein ${totals.protein}g, karbo ${totals.carbs}g, lemak ${totals.fat}g`,
    `Sisa: ${remaining} kkal`,
  ];

  if (recent.length > 0) {
    lines.push('Riwayat chat terakhir:');
    for (const m of recent.slice(-10)) {
      lines.push(`${m.role === 'user' ? 'User' : 'Coach'}: ${m.content}`);
    }
  }
  return lines.join('\n');
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const user = await getUser(req);
    if (!user) return json({ error: 'Tidak terautentikasi' }, 401);

    const { text, image_base64, mime_type } = await req.json();
    if (!text && !image_base64) {
      return json({ error: 'text atau gambar wajib diisi' }, 400);
    }

    // --- Build memory context -------------------------------------------
    const { data: profile } = await supabaseAdmin
      .from('profiles')
      .select('*')
      .eq('user_id', user.id)
      .maybeSingle();

    const tz = (profile?.timezone as string) ?? 'Asia/Jakarta';
    const { start, end } = todayRangeUtc(tz);

    const { data: mealRows } = await supabaseAdmin
      .from('meals')
      .select('calories,protein_g,carbs_g,fat_g,portion')
      .eq('user_id', user.id)
      .gte('logged_at', start.toISOString())
      .lt('logged_at', end.toISOString());

    const totals: Totals = { calories: 0, protein: 0, carbs: 0, fat: 0 };
    for (const m of mealRows ?? []) {
      const p = Number(m.portion ?? 1);
      totals.calories += Number(m.calories ?? 0) * p;
      totals.protein += Number(m.protein_g ?? 0) * p;
      totals.carbs += Number(m.carbs_g ?? 0) * p;
      totals.fat += Number(m.fat_g ?? 0) * p;
    }

    const { data: recentRows } = await supabaseAdmin
      .from('chat_messages')
      .select('role,content,created_at')
      .eq('user_id', user.id)
      .order('created_at', { ascending: false })
      .limit(20);
    const recent = (recentRows ?? []).reverse();

    const context = buildContext(
      profile,
      totals,
      (mealRows ?? []).length,
      recent,
    );

    // --- Call MiMo with context -----------------------------------------
    const userContent: unknown[] = [{ type: 'text', text: text ?? '' }];
    if (image_base64 && mime_type) {
      userContent.push({
        type: 'image_url',
        image_url: { url: `data:${mime_type};base64,${image_base64}` },
      });
    }

    const reply = await callMimo([
      { role: 'system', content: `${COACH_PROMPT}\n\n${context}` },
      { role: 'user', content: userContent },
    ]);

    // --- Persist both messages (memory) ---------------------------------
    const { data: userMsg } = await supabaseAdmin
      .from('chat_messages')
      .insert({ user_id: user.id, role: 'user', content: text ?? '[gambar]' })
      .select('id')
      .single();
    const { data: aiMsg } = await supabaseAdmin
      .from('chat_messages')
      .insert({ user_id: user.id, role: 'assistant', content: reply })
      .select('id')
      .single();

    return json({
      reply,
      user_message_id: userMsg?.id ?? null,
      assistant_message_id: aiMsg?.id ?? null,
    });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
