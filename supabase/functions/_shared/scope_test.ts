import { blockedReply, permit, simple } from "./scope.ts";

Deno.test("relaxed reply guard blocks only empty or secret leaks", () => {
  if (!blockedReply("") || !blockedReply("Bearer abc") || !blockedReply("MIMO_API_KEY")) {
    throw Error("secret");
  }
  if (blockedReply("Kamu bisa belajar matematika sambil makan apel.")) {
    throw Error("over-blocked");
  }
  if (!simple("Halo Coach!") || simple("Halo Coach, hitung kaloriku")) {
    throw Error("simple");
  }
});

Deno.test("per-user throttle expires", () => {
  for (let i = 0; i < 20; i++) if (!permit("a", 0)) throw Error("early");
  if (permit("a", 0) || !permit("b", 0) || !permit("a", 60000)) {
    throw Error("quota");
  }
});
