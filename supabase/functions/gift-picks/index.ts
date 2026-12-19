// GIFTED's gift finder, running in Supabase so the app works without a Mac.
// It checks who is signed in, limits how many receipts one person prints a day,
// then asks Claude for five picks. The Claude key lives only in Supabase's secrets.
import Anthropic from "npm:@anthropic-ai/sdk@^1.21.0";
import { betaZodOutputFormat } from "npm:@anthropic-ai/sdk@^1.21.0/helpers/beta/zod";
import { createClient } from "npm:@supabase/supabase-js@2";
import { z } from "npm:zod@^4.6.7";

const DAILY_LIMIT = Number(Deno.env.get("GIFT_DAILY_LIMIT") ?? 25);
const MAX_BODY_BYTES = 16 * 1024;

/** What the app sends. Every field is checked before it reaches the model. */
const GiftRequestSchema = z.object({
  name: z.string().trim().min(1).max(60),
  relationship: z.string().trim().max(40).optional(),
  age: z.number().int().min(0).max(120).optional(),
  occasion: z.string().trim().min(1).max(60),
  occasionDate: z.string().trim().max(40).optional(),
  vibes: z.array(z.string().trim().min(1).max(30)).max(3).default([]),
  budgetMax: z.number().int().min(5).max(5000),
  details: z.string().trim().max(600).optional(),
  /** Titles from an earlier receipt, so "Print 5 new ideas" doesn't repeat them. */
  avoid: z.array(z.string().trim().max(120)).max(20).default([]),
  /** The app's language. Russian picks come back written in Russian. */
  language: z.enum(["en", "ru"]).default("en"),
});
type GiftRequest = z.infer<typeof GiftRequestSchema>;

/** One line on the receipt. */
const GiftPickSchema = z.object({
  title: z.string().describe("Short product name, 2 to 6 words, like 'Pour-over coffee kit'."),
  why: z
    .string()
    .describe("One warm sentence, under 22 words, on why this suits them. Use their first name."),
  priceLow: z.number().describe("Typical low price in US dollars, a whole number."),
  priceHigh: z.number().describe("Typical high price in US dollars, a whole number."),
  category: z.string().describe("One or two words, like 'Plants' or 'Coffee'."),
  whereToLook: z
    .string()
    .describe("The kind of shop that sells it, like 'a local plant shop' or 'most bookstores'. No store names or links."),
  searchQuery: z
    .string()
    .describe("2 to 4 words to search a map for shops that sell it, like 'plant nursery' or 'candle shop'."),
});

const GiftPicksSchema = z.object({
  picks: z.array(GiftPickSchema).describe("Exactly five picks."),
  thankYou: z.string().describe("One short line for the bottom of the receipt, like 'Thank you for thinking of Maya.'"),
});

const SYSTEM_PROMPT = `You are the gift finder inside GIFTED, an iPhone app that prints gift ideas on a paper receipt.

Suggest exactly five gifts for the person described. Good picks:
- fit the occasion, the vibe words and any details the user gave, and feel personal rather than generic
- are real kinds of things a person can buy today, in a shop or online
- each stay at or under the budget, with a price range that is honest for the US
- differ from each other: mix a keepsake, something useful, something to share or do, and so on
- never repeat an idea the user asked to avoid

Write the way a friend would on a gift receipt: warm, plain and short. Do not invent store names, brands that may not exist, or links. If a detail is unclear, make a sensible guess and keep going.

The request ends with the language to write in. For Russian, write the title, why, category, whereToLook and thankYou in natural, everyday Russian, and keep the person's name as the user typed it. Keep searchQuery in English in every language, because it searches an English map. Prices stay in US dollars.`;

/** Turns the request into the user turn. Kept as plain lines so the model reads it like a form. */
function describeRequest(r: GiftRequest): string {
  const lines = [
    `Name: ${r.name}`,
    r.relationship ? `Who they are to the user: ${r.relationship}` : null,
    r.age !== undefined ? `Age: ${r.age === 0 ? "under 1" : r.age}` : null,
    `Occasion: ${r.occasion}${r.occasionDate ? ` on ${r.occasionDate}` : ""}`,
    r.vibes.length ? `Vibe: ${r.vibes.join(", ")}` : null,
    `Budget: up to $${r.budgetMax}`,
    r.details ? `Details from the user: ${r.details}` : null,
    r.avoid.length ? `Already suggested, so avoid: ${r.avoid.join("; ")}` : null,
    `Write in: ${r.language === "ru" ? "Russian" : "English"}`,
  ];
  return lines.filter(Boolean).join("\n");
}

function send(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

/** The secret key for admin work: the new kind if the project has it, else the older one. */
function secretKey(): string {
  const keys = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (keys) {
    try {
      const parsed = JSON.parse(keys);
      if (parsed?.default) return parsed.default;
    } catch {
      // Falls through to the older key.
    }
  }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
}

const admin = createClient(Deno.env.get("SUPABASE_URL") ?? "", secretKey(), {
  auth: { persistSession: false, autoRefreshToken: false },
});

const SETUP_MESSAGE = "GIFTED's server can't reach Claude yet. Add ANTHROPIC_API_KEY in Supabase under Edge Functions, Secrets.";

Deno.serve(async (req: Request) => {
  const path = new URL(req.url).pathname;

  // "Test connection" and health checks: no sign-in needed, no Claude call.
  if (req.method === "GET") {
    return send(200, { ok: true, ready: Boolean(Deno.env.get("ANTHROPIC_API_KEY")) });
  }
  if (req.method !== "POST" || !path.endsWith("/gift-picks")) {
    return send(404, { error: "not_found" });
  }

  // Only people signed in to GIFTED can print, so strangers can't spend the Claude credits.
  const token = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return send(401, { error: "signed_out", message: "Sign in to see your ideas." });
  const { data: userData, error: userError } = await admin.auth.getUser(token);
  const user = userData?.user;
  if (userError || !user) {
    return send(401, { error: "signed_out", message: "Your sign-in ran out. Sign in again to see your ideas." });
  }

  // A daily cap per person.
  const since = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  const { count, error: countError } = await admin
    .from("gift_requests")
    .select("id", { count: "exact", head: true })
    .eq("user_id", user.id)
    .gte("created_at", since);
  if (countError) {
    console.error("Couldn't count today's requests", countError.message);
    return send(500, { error: "server_error", message: "The printer jammed. Try again." });
  }
  if ((count ?? 0) >= DAILY_LIMIT) {
    return send(429, { error: "rate_limited", message: "That's a lot of ideas for one day. Try again tomorrow." });
  }

  // Reads and checks the request.
  const raw = await req.text();
  if (raw.length > MAX_BODY_BYTES) return send(413, { error: "too_large" });
  let body: unknown;
  try {
    body = JSON.parse(raw);
  } catch {
    return send(400, { error: "bad_json" });
  }
  const parsed = GiftRequestSchema.safeParse(body);
  if (!parsed.success) {
    return send(400, { error: "bad_request", issues: parsed.error.issues.map((i) => i.path.join(".")) });
  }
  const request = parsed.data;

  const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiKey) {
    console.error("ANTHROPIC_API_KEY is not set in Edge Function secrets.");
    return send(500, { error: "server_setup", message: SETUP_MESSAGE });
  }

  // Counts this receipt before calling Claude, so retries can't slip past the cap.
  await admin.from("gift_requests").insert({ user_id: user.id });

  const client = new Anthropic({ apiKey });
  try {
    const response = await client.beta.messages.parse({
      model: "claude-opus-5-5",
      max_tokens: 16000,
      // If the model declines for a safety reason, the API retries on its default fallback model.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      // Gift ideas don't need deep reasoning, and people are waiting on the screen.
      output_config: { effort: "low", format: betaZodOutputFormat(GiftPicksSchema) },
      system: SYSTEM_PROMPT,
      messages: [{ role: "user", content: describeRequest(request) }],
    });

    if (response.stop_reason === "refusal") {
      return send(422, { error: "declined", message: "GIFTED couldn't print ideas for that one. Try changing the details." });
    }
    const out = response.parsed_output;
    if (!out || out.picks.length === 0) {
      console.error(`No picks came back (stop reason: ${response.stop_reason}).`);
      return send(502, { error: "no_picks", message: "The printer jammed. Try again." });
    }

    // Keep the receipt honest: five lines, whole dollars, nothing over budget.
    const picks = out.picks.slice(0, 5).map((p) => {
      const low = Math.max(1, Math.round(Math.min(p.priceLow, p.priceHigh)));
      const high = Math.min(request.budgetMax, Math.round(Math.max(p.priceLow, p.priceHigh)));
      return { ...p, priceLow: Math.min(low, high), priceHigh: Math.max(low, high) };
    });
    return send(200, { picks, thankYou: out.thankYou });
  } catch (err) {
    if (err instanceof Anthropic.RateLimitError) {
      return send(503, { error: "busy", message: "GIFTED is busy right now. Try again in a minute." });
    }
    if (err instanceof Anthropic.AuthenticationError) {
      console.error("The Claude API key was refused. Check ANTHROPIC_API_KEY in Edge Function secrets.");
      return send(500, { error: "server_setup", message: SETUP_MESSAGE });
    }
    if (err instanceof Anthropic.APIError) {
      console.error(`Claude API error ${err.status}: ${err.message}`);
      return send(502, { error: "upstream", message: "The printer jammed. Try again." });
    }
    console.error(err);
    return send(500, { error: "server_error", message: "The printer jammed. Try again." });
  }
});
