import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import { z } from "zod";

/** What the app sends. Every field is checked before it reaches the model. */
export const GiftRequestSchema = z.object({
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
export type GiftRequest = z.infer<typeof GiftRequestSchema>;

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

export const GiftPicksSchema = z.object({
  picks: z.array(GiftPickSchema).describe("Exactly five picks."),
  thankYou: z.string().describe("One short line for the bottom of the receipt, like 'Thank you for thinking of Maya.'"),
});
export type GiftPicks = z.infer<typeof GiftPicksSchema>;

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
export function describeRequest(r: GiftRequest): string {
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

export class GiftDeclinedError extends Error {}
export class GiftFormatError extends Error {}

/** Asks Claude for five picks and returns them checked against the schema. */
export async function generatePicks(client: Anthropic, request: GiftRequest): Promise<GiftPicks> {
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
    throw new GiftDeclinedError("The request was declined.");
  }
  const parsed = response.parsed_output;
  if (!parsed || parsed.picks.length === 0) {
    throw new GiftFormatError(`No picks came back (stop reason: ${response.stop_reason}).`);
  }

  // Keep the receipt honest: five lines, whole dollars, nothing over budget.
  const picks = parsed.picks.slice(0, 5).map((p) => {
    const low = Math.max(1, Math.round(Math.min(p.priceLow, p.priceHigh)));
    const high = Math.min(request.budgetMax, Math.round(Math.max(p.priceLow, p.priceHigh)));
    return { ...p, priceLow: Math.min(low, high), priceHigh: Math.max(low, high) };
  });
  return { picks, thankYou: parsed.thankYou };
}
