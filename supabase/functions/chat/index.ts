import {
  blockedReply,
  classify,
  permit,
  refusal,
  scope,
  simple,
  unsafe,
} from "../_shared/scope.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { corsHeaders, json } from "../_shared/cors.ts";
import { getUser, supabaseAdmin as db } from "../_shared/supabase.ts";
import { callMimo, extractJson } from "../_shared/mimo.ts";
import { todayRangeUtc } from "../_shared/date.ts";
import {
  activityMemory,
  cleanReply,
  deviceMemory,
  instructions,
  journal,
  terms,
} from "./context.ts";
import {
  ageFromBirthDate,
  buildStatuses,
  clampTargets,
  targetSystemPrompt,
  validateTargetInput,
} from "./targets.ts";

const PROFILE_COLUMNS =
  "display_name,sex,birth_date,height_cm,weight_kg,activity_level,goal,timezone,daily_calorie_target,protein_target_g,carbs_target_g,fat_target_g,sugar_target_g,target_note";

function safeTimezone(tz: unknown): string {
  const zone = typeof tz === "string" && tz ? tz : "Asia/Jakarta";
  try {
    new Intl.DateTimeFormat("id", { timeZone: zone });
    return zone;
  } catch {
    return "Asia/Jakarta";
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  try {
    const user = await getUser(req);
    if (!user) return json({ error: "Silakan masuk lagi." }, 401);
    const body = await req.json();

    if (!permit(user.id)) {
      return json({
        reply: "Pesan masuk terlalu cepat. Tunggu satu menit, lalu coba lagi.",
        error: "Terlalu banyak permintaan. Coba lagi sebentar.",
        blocked: true,
      }, body?.mode ? 429 : 200);
    }

    // Mode 1: compute daily targets (calories, protein, carbs, fat, sugar) via AI Coach.
    if (body?.mode === "calculate_targets") {
      const input = validateTargetInput(body.profile);
      if (!input) {
        return json({ error: "Data profil belum lengkap untuk menghitung batas." }, 400);
      }
      const age = ageFromBirthDate(input.birth_date);
      let parsed: unknown = null;
      try {
        const raw = await callMimo([
          { role: "system", content: targetSystemPrompt },
          {
            role: "user",
            content: JSON.stringify({
              goal: input.goal,
              sex: input.sex,
              age,
              height_cm: input.height_cm,
              weight_kg: input.weight_kg,
              activity_level: input.activity_level,
            }),
          },
        ], 512, true);
        parsed = extractJson(raw);
      } catch (e) {
        console.error("calculate_targets", e instanceof Error ? e.name : "failed");
      }
      const result = clampTargets(parsed, input);
      return json({
        ...result.targets,
        note: result.note,
        source: result.source,
      });
    }

    // Mode 2 (default): conversational Coach chat.
    const local = Object.hasOwn(body, "local_text");
    const text = local ? body.local_text : body.text ?? "";
    const { image_base64, mime_type } = body;
    const device = local ? deviceMemory(body.memory) : null;
    if (
      typeof text !== "string" || text.length > 6000 ||
      (!text.trim() && !image_base64)
    ) return json({ error: "Periksa panjang pesan." }, 400);
    const reject = () => json({ reply: refusal, blocked: true });
    if (image_base64 || unsafe(text)) return reject();
    if (!simple(text)) {
      const verdict = await callMimo(
        [{ role: "system", content: classify }, {
          role: "user",
          content: text,
        }],
        32,
        true,
      );
      if (!/^YA[.!]?$/i.test(verdict.trim())) return reject();
    }
    const history = () =>
      db.from("chat_messages").select("id,role,content,created_at").eq(
        "user_id",
        user.id,
      ).order("created_at", { ascending: false });
    const [profile, recent] = await Promise.all([
      db.from("profiles").select(PROFILE_COLUMNS).eq("user_id", user.id)
        .maybeSingle().throwOnError(),
      local ? { data: [] } : history().limit(16).throwOnError(),
    ]);
    const p = profile.data;
    const tz = safeTimezone(p?.timezone);
    const { start, end } = todayRangeUtc(tz);
    const old = () =>
      history().eq("role", "user").lt(
        "created_at",
        recent.data.at(-1)?.created_at ?? new Date().toISOString(),
      );
    const keys = terms(text);
    const weekStart =
      todayRangeUtc(tz, new Date(start.getTime() - 5.5 * 86400000)).start;
    const scoped = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      {
        global: {
          headers: { Authorization: req.headers.get("Authorization")! },
        },
        auth: { persistSession: false, autoRefreshToken: false },
      },
    );
    const sessions = () =>
      scoped.from("exercise_logs").select(
        "name,duration_min,calories_burned,logged_at",
      ).eq("user_id", user.id).order("logged_at", { ascending: false });
    const [weekly, prior, food, memories, related] = await Promise.all([
      sessions().gte("logged_at", weekStart.toISOString()).lt(
        "logged_at",
        end.toISOString(),
      ).throwOnError(),
      sessions().lt("logged_at", weekStart.toISOString()).limit(12)
        .throwOnError(),
      db.from("meals").select(
        "name,meal_type,logged_at,portion,calories,protein_g,carbs_g,fat_g,sugar_g",
      ).eq("user_id", user.id).gte("logged_at", start.toISOString()).lt(
        "logged_at",
        end.toISOString(),
      ).order("logged_at").throwOnError(),
      local ? { data: [] } : old().or(
        "content.ilike.*ingat ya*,content.ilike.*tolong ingat*,content.ilike.*aku suka*,content.ilike.*aku alergi*,content.ilike.*aku nggak suka*,content.ilike.*aku tidak suka*,content.ilike.ingat *",
      ).limit(10).throwOnError(),
      !local && keys.length
        ? old().or(keys.map((k) => "content.ilike.*" + k + "*").join(","))
          .limit(5).throwOnError()
        : { data: [] },
    ]);
    const quotes = [
      ...new Map([...memories.data, ...related.data].map((m) => [m.id, m]))
        .values(),
    ].sort((a, b) => a.created_at.localeCompare(b.created_at)).map((m) => ({
      date: m.created_at,
      text: m.content.slice(0, 450),
    }));
    const today = journal(food.data, tz);
    const targets = {
      calories: Number(p?.daily_calorie_target ?? 0) || null,
      protein_g: Number(p?.protein_target_g ?? 0) || null,
      carbs_g: Number(p?.carbs_target_g ?? 0) || null,
      fat_g: Number(p?.fat_target_g ?? 0) || null,
      sugar_g: Number(p?.sugar_target_g ?? 0) || null,
    };
    const statuses = targets.calories
      ? buildStatuses(today.totals, {
        calories: targets.calories ?? 0,
        protein_g: targets.protein_g ?? 0,
        carbs_g: targets.carbs_g ?? 0,
        fat_g: targets.fat_g ?? 0,
        sugar_g: targets.sugar_g ?? 0,
      })
      : null;
    const context = {
      time_local: new Date().toLocaleTimeString("id-ID", {
        timeZone: tz,
        hour: "2-digit",
        minute: "2-digit",
      }),
      today_local: new Date().toLocaleDateString("id-ID", { timeZone: tz }),
      timezone: tz,
      name: p?.display_name || user.user_metadata?.display_name || null,
      sex: p?.sex ?? null,
      age: typeof p?.birth_date === "string"
        ? ageFromBirthDate(p.birth_date)
        : null,
      height_cm: p?.height_cm,
      weight_kg: p?.weight_kg,
      goal: p?.goal,
      activity_level: p?.activity_level,
      targets,
      target_note: p?.target_note ?? null,
      statuses,
      today,
      exercise: activityMemory([...weekly.data, ...prior.data], tz, weekStart),
      older_user_quotes: (device?.quotes ?? quotes).filter((m) =>
        !unsafe(m.text)
      ),
    };
    const content: unknown[] = [{ type: "text", text }];
    if (image_base64 && mime_type) {
      content.push({
        type: "image_url",
        image_url: { url: "data:" + mime_type + ";base64," + image_base64 },
      });
    }
    const reply = cleanReply(
      await callMimo([
        {
          role: "system",
          content: scope + " " + instructions +
            " Riwayat olahraga mencakup tujuh hari termasuk hari ini dan maksimal 12 sesi sebelumnya. Gunakan tanggal lokal. Jika catatan kosong katakan belum ada yang dicatat, jangan simpulkan pengguna tidak bergerak. Jangan mengaitkan olahraga dengan kewajiban membakar makanan. Sebut hanya yang ditanyakan.",
        },
        {
          role: "user",
          content: "Referensi akun (JSON): " + JSON.stringify(context),
        },
        ...(device?.recent ?? recent.data.reverse()).filter((m) =>
          ["user", "assistant"].includes(m.role) && !unsafe(m.content)
        ).map((m) => ({
          role: m.role,
          content: cleanReply(m.content.slice(0, 1500)),
        })),
        { role: "user", content },
      ]),
    );
    if (blockedReply(reply)) return reject();
    if (local) return json({ reply });
    const now = Date.now();
    const { data } = await db.from("chat_messages").insert([
      {
        user_id: user.id,
        role: "user",
        content: text || "[gambar]",
        created_at: new Date(now - 1).toISOString(),
      },
      {
        user_id: user.id,
        role: "assistant",
        content: reply,
        created_at: new Date(now).toISOString(),
      },
    ]).select("id,role").throwOnError();
    return json({
      reply,
      user_message_id: data.find((m) => m.role === "user")?.id,
      assistant_message_id: data.find((m) => m.role === "assistant")?.id,
    });
  } catch (e) {
    console.error("chat", e instanceof Error ? e.name : "request failed");
    return json(
      { error: "Coach belum bisa menjawab. Coba lagi sebentar." },
      500,
    );
  }
});
