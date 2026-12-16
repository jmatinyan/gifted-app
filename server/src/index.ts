import Anthropic from "@anthropic-ai/sdk";
import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import { timingSafeEqual } from "node:crypto";
import { networkInterfaces } from "node:os";
import { GiftDeclinedError, GiftFormatError, GiftRequestSchema, generatePicks } from "./picks.js";
import { RateLimiter } from "./rateLimit.js";

const PORT = Number(process.env.PORT ?? 8787);
const APP_TOKEN = process.env.APP_TOKEN ?? "";
const MAX_BODY_BYTES = 16 * 1024;
const SETUP_MESSAGE =
  "The server is running but can't sign in to Claude yet. On your Mac, run `ant auth login` or add ANTHROPIC_API_KEY to server/.env, then restart the server.";

if (!APP_TOKEN || APP_TOKEN === "change-me") {
  console.warn("APP_TOKEN is not set to your own value in .env. Anyone who finds this server could use it.");
}

// Reads ANTHROPIC_API_KEY (or an `ant auth login` profile) from the environment.
const client = new Anthropic();
const limiter = new RateLimiter(Number(process.env.RATE_LIMIT_PER_HOUR ?? 30), 60 * 60 * 1000);

function send(res: ServerResponse, status: number, body: unknown) {
  res.writeHead(status, { "content-type": "application/json; charset=utf-8" });
  res.end(JSON.stringify(body));
}

function tokenMatches(header: string | undefined): boolean {
  if (!APP_TOKEN) return true;
  const given = Buffer.from((header ?? "").replace(/^Bearer\s+/i, ""));
  const expected = Buffer.from(APP_TOKEN);
  return given.length === expected.length && timingSafeEqual(given, expected);
}

async function readJson(req: IncomingMessage): Promise<unknown> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += (chunk as Buffer).length;
    if (size > MAX_BODY_BYTES) throw new RangeError("Body too large");
    chunks.push(chunk as Buffer);
  }
  return JSON.parse(Buffer.concat(chunks).toString("utf8"));
}

async function handlePicks(req: IncomingMessage, res: ServerResponse) {
  if (!tokenMatches(req.headers.authorization)) return send(res, 401, { error: "unauthorized" });

  const who = req.socket.remoteAddress ?? "unknown";
  if (!limiter.allow(who)) {
    return send(res, 429, { error: "rate_limited", message: "That's a lot of ideas in an hour. Try again a little later." });
  }

  let body: unknown;
  try {
    body = await readJson(req);
  } catch {
    return send(res, 400, { error: "bad_json" });
  }
  const parsed = GiftRequestSchema.safeParse(body);
  if (!parsed.success) {
    return send(res, 400, { error: "bad_request", issues: parsed.error.issues.map((i) => i.path.join(".")) });
  }

  try {
    const picks = await generatePicks(client, parsed.data);
    return send(res, 200, picks);
  } catch (err) {
    if (err instanceof GiftDeclinedError) {
      return send(res, 422, { error: "declined", message: "GIFTED couldn't print ideas for that one. Try changing the details." });
    }
    if (err instanceof GiftFormatError) {
      console.error(err.message);
      return send(res, 502, { error: "no_picks", message: "The printer jammed. Try again." });
    }
    if (err instanceof Anthropic.RateLimitError) {
      return send(res, 503, { error: "busy", message: "GIFTED is busy right now. Try again in a minute." });
    }
    if (err instanceof Anthropic.CredentialsError) {
      console.error("No Claude sign-in found. Run `ant auth login`, or set ANTHROPIC_API_KEY in .env, then restart.");
      return send(res, 500, { error: "server_setup", message: SETUP_MESSAGE });
    }
    if (err instanceof Anthropic.AuthenticationError) {
      console.error("The Claude API key was refused. Check ANTHROPIC_API_KEY in .env.");
      return send(res, 500, { error: "server_setup", message: SETUP_MESSAGE });
    }
    if (err instanceof Anthropic.APIError) {
      console.error(`Claude API error ${err.status}: ${err.message}`);
      return send(res, 502, { error: "upstream", message: "The printer jammed. Try again." });
    }
    console.error(err);
    return send(res, 500, { error: "server_error" });
  }
}

const server = createServer((req, res) => {
  const path = (req.url ?? "/").split("?")[0];
  if (req.method === "GET" && path === "/health") return send(res, 200, { ok: true });
  // Lets the app's "Test connection" button check the token too.
  if (req.method === "GET" && path === "/v1/ping") {
    if (!tokenMatches(req.headers.authorization)) return send(res, 401, { error: "unauthorized" });
    return send(res, 200, { ok: true });
  }
  if (req.method === "POST" && path === "/v1/picks") {
    handlePicks(req, res).catch((err) => {
      console.error(err);
      if (!res.headersSent) send(res, 500, { error: "server_error" });
    });
    return;
  }
  send(res, 404, { error: "not_found" });
});

/** This Mac's addresses on the local network, for testing on a real iPhone. */
function lanAddresses(): string[] {
  return Object.values(networkInterfaces())
    .flat()
    .filter((net) => net && net.family === "IPv4" && !net.internal)
    .map((net) => net!.address);
}

server.listen(PORT, () => {
  console.log(`GIFTED server listening on http://localhost:${PORT}`);
  console.log(`  Simulator: use http://localhost:${PORT}`);
  for (const address of lanAddresses()) {
    console.log(`  iPhone on the same Wi-Fi: use http://${address}:${PORT}`);
  }
});
