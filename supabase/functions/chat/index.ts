import {
  blockedReply,
  permit,
  refusal,
  scope,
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
  extractTargetsUpdate,
  instructions,
  journal,
  terms,
  weeklyCalories,
} from "./context.ts";
import {
  ageFromBirthDate,
  clampTargets,
  intakeStatus,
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

function statEntry(eaten: number, target: number) {
  const roundEaten = Number(eaten.toFixed(1));
  if (!target || target <= 0) {
    return { eaten: roundEaten, target: null, remaining: null, percent: null, status: "unset" };
  }
  return {
    eaten: roundEaten,
    target,
    remaining: Number((target - roundEaten).toFixed(1)),
    percent: Math.round((roundEaten / target) * 100),
    status: intakeStatus(roundEaten, target),
  };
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

    // Mode 2 (default): open conversational Coach chat connected directly to Statistik & targets.
    const local = Object.hasOwn(body, "local_text");
    const text = local ? body.local_text : body.text ?? "";
    const { image_base64, mime_type } = body;
    const device = local ? deviceMemory(body.memory) : null;
    if (
      typeof text !== "string" || text.length > 6000 ||
      (!text.trim() && !image_base64)
    ) return json({ error: "Periksa panjang pesan." }, 400);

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
    const [weekly, prior, weekMeals, memories, related] = await Promise.all([
      sessions().gte("logged_at", weekStart.toISOString()).lt(
        "logged_at",
        end.toISOString(),
      ).throwOnError(),
      sessions().lt("logged_at", weekStart.toISOString()).limit(12)
        .throwOnError(),
      db.from("meals").select(
        "name,meal_type,logged_at,portion,calories,protein_g,carbs_g,fat_g,sugar_g,fiber_g,sodium_mg",
      ).eq("user_id", user.id).gte("logged_at", weekStart.toISOString()).lt(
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
    const todayRows = weekMeals.data.filter(
      (row) => new Date(String(row.logged_at)) >= start,
    );
    const today = journal(todayRows, tz);
    const targets = {
      calories: Number(p?.daily_calorie_target ?? 0),
      protein_g: Number(p?.protein_target_g ?? 0),
      carbs_g: Number(p?.carbs_target_g ?? 0),
      fat_g: Number(p?.fat_target_g ?? 0),
      sugar_g: Number(p?.sugar_target_g ?? 0),
    };
    const stats = {
      calories: statEntry(today.totals.calories ?? 0, targets.calories),
      protein_g: statEntry(today.totals.protein_g ?? 0, targets.protein_g),
      carbs_g: statEntry(today.totals.carbs_g ?? 0, targets.carbs_g),
      fat_g: statEntry(today.totals.fat_g ?? 0, targets.fat_g),
      sugar_g: statEntry(today.totals.sugar_g ?? 0, targets.sugar_g),
      fiber_g: Number((today.totals.fiber_g ?? 0).toFixed(1)),
      sodium_mg: Number((today.totals.sodium_mg ?? 0).toFixed(1)),
    };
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
      stats,
      last_7_days_calories: weeklyCalories(weekMeals.data, tz, weekStart),
      today,
      exercise: activityMemory([...weekly.data, ...prior.data], tz, weekStart),
      older_user_quotes: device?.quotes ?? quotes,
    };
    const content: unknown[] = [{ type: "text", text }];
    if (image_base64 && mime_type) {
      content.push({
        type: "image_url",
        image_url: { url: "data:" + mime_type + ";base64," + image_base64 },
      });
    }
    const rawReply = cleanReply(
      await callMimo([
        {
          role: "system",
          content: scope + " " + instructions,
        },
        {
          role: "user",
          content: "Referensi akun & Statistik live (JSON): " +
            JSON.stringify(context),
        },
        ...(device?.recent ?? recent.data.reverse()).filter((m) =>
          ["user", "assistant"].includes(m.role)
        ).map((m) => ({
          role: m.role,
          content: cleanReply(m.content.slice(0, 1500)),
        })),
        { role: "user", content },
      ]),
    );

    const { reply, rawTargets } = extractTargetsUpdate(rawReply);
    if (blockedReply(reply)) {
      return json({ reply: refusal, blocked: true });
    }

    let targetsUpdated = false;
    if (rawTargets && p) {
      const targetInput = validateTargetInput({
        goal: p.goal,
        sex: p.sex,
        birth_date: p.birth_date,
        height_cm: p.height_cm,
        weight_kg: p.weight_kg,
        activity_level: p.activity_level,
      });
      if (targetInput) {
        const clamped = clampTargets(rawTargets, targetInput);
        try {
          const { error: updateErr } = await scoped.from("profiles").update({
            ...clamped.targets,
            target_note: clamped.note,
            target_source: clamped.source,
          }).eq("user_id", user.id);
          if (!updateErr) {
            targetsUpdated = true;
          } else {
            console.error("targets_update", updateErr.code ?? "failed");
          }
        } catch (e) {
          console.error(
            "targets_update",
            e instanceof Error ? e.name : "failed",
          );
        }
      }
    }

    if (local) return json({ reply, targets_updated: targetsUpdated });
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
      targets_updated: targetsUpdated,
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
