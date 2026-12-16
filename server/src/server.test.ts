import { test } from "node:test";
import assert from "node:assert/strict";
import { RateLimiter } from "./rateLimit.js";
import { GiftRequestSchema, describeRequest } from "./picks.js";

test("rate limiter allows up to the limit, then resets after the window", () => {
  let now = 0;
  const limiter = new RateLimiter(2, 1000, () => now);
  assert.equal(limiter.allow("a"), true);
  assert.equal(limiter.allow("a"), true);
  assert.equal(limiter.allow("a"), false);
  assert.equal(limiter.allow("b"), true);
  now = 1001;
  assert.equal(limiter.allow("a"), true);
});

test("request schema accepts the app's request and fills defaults", () => {
  const r = GiftRequestSchema.parse({
    name: "Maya",
    relationship: "Friend",
    age: 24,
    occasion: "Housewarming",
    vibes: ["Cozy", "Artsy"],
    budgetMax: 75,
    details: "Loves pour-over coffee and old books",
  });
  assert.deepEqual(r.avoid, []);
  const text = describeRequest(r);
  assert.match(text, /Name: Maya/);
  assert.match(text, /Budget: up to \$75/);
  assert.match(text, /Vibe: Cozy, Artsy/);
});

test("request schema rejects more than three vibes and a missing name", () => {
  assert.equal(GiftRequestSchema.safeParse({ name: "", occasion: "Birthday", budgetMax: 50 }).success, false);
  assert.equal(
    GiftRequestSchema.safeParse({ name: "Leo", occasion: "Birthday", budgetMax: 50, vibes: ["a", "b", "c", "d"] }).success,
    false,
  );
});
