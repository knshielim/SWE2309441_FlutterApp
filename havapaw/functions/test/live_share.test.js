const test = require("node:test");
const assert = require("node:assert");
const ls = require("../lib/live_share");

test("token must be 32 lowercase hex characters", () => {
  assert.ok(ls.isValidToken("a".repeat(32)));
  assert.ok(!ls.isValidToken("A".repeat(32)));
  assert.ok(!ls.isValidToken("a".repeat(31)));
  assert.ok(!ls.isValidToken("../../etc"));
});

test("prefers the newest collar fix and skips empty or 0,0 readings", () => {
  const pos = ls.pickPosition(
    [{ steps: 3 }, { latitude: 0, longitude: 0 }, { latitude: 2.83, longitude: 101.7, timestamp: "2026-12-17T10:00:00Z" }],
    { latitude: 3.1, longitude: 101.6 },
  );
  assert.deepStrictEqual([pos.lat, pos.lng, pos.source], [2.83, 101.7, "collar"]);
});

test("falls back to the owner's phone when the collar has no GPS fix", () => {
  const pos = ls.pickPosition([{ steps: 3 }], { latitude: 3.1, longitude: 101.6, at: "2026-12-17T10:00:00Z" });
  assert.strictEqual(pos.source, "phone");
  assert.strictEqual(ls.pickPosition([], null), null);
});

test("live page links to a map at the position and escapes the pet name", () => {
  const html = ls.renderLivePage({
    petName: "<b>Peach</b>",
    pos: { lat: 2.83, lng: 101.7, at: new Date("2026-12-17T10:00:00Z"), source: "collar" },
    now: Date.parse("2026-12-17T10:05:00Z"),
  });
  assert.ok(html.includes("query=2.830000,101.700000"));
  assert.ok(html.includes("&lt;b&gt;Peach&lt;/b&gt;"));
  assert.ok(!html.includes("<b>Peach</b>"));
  assert.ok(html.includes("5 min ago"));
});

test("ended page says sharing has stopped", () => {
  assert.ok(ls.renderEndedPage().includes("Location sharing has ended"));
});

test("link stops when the share is inactive or the pet no longer has this token", () => {
  const t = "a".repeat(32);
  const share = { active: true, uid: "u", petId: "p" };
  assert.ok(ls.isShareLive(share, { emergencyShareToken: t }, t));
  assert.ok(!ls.isShareLive({ ...share, active: false }, { emergencyShareToken: t }, t));
  assert.ok(!ls.isShareLive(share, {}, t));
  assert.ok(!ls.isShareLive(share, { emergencyShareToken: "b".repeat(32) }, t));
  assert.ok(!ls.isShareLive(share, null, t));
  assert.ok(!ls.isShareLive(null, { emergencyShareToken: t }, t));
});
