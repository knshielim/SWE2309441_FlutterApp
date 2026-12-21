// Emergency live location: the page a contact sees when they open the shared link.
// Pure functions only, so they can be tested without Firebase.

const TOKEN_RE = /^[a-f0-9]{32}$/;

function isValidToken(t) {
  return typeof t === "string" && TOKEN_RE.test(t);
}

function validFix(lat, lng) {
  return (
    typeof lat === "number" && typeof lng === "number" &&
    Number.isFinite(lat) && Number.isFinite(lng) &&
    Math.abs(lat) <= 90 && Math.abs(lng) <= 180 &&
    !(lat === 0 && lng === 0)
  );
}

function toDate(t) {
  if (!t) return null;
  if (typeof t.toDate === "function") return t.toDate(); // Firestore Timestamp
  const d = new Date(t);
  return Number.isNaN(d.getTime()) ? null : d;
}

// Picks the position to show: the collar's newest GPS fix (newest first in `readings`),
// otherwise the owner's phone position saved when they shared the link.
function pickPosition(readings, phone) {
  for (const r of readings || []) {
    if (validFix(r.latitude, r.longitude)) {
      return { lat: r.latitude, lng: r.longitude, at: toDate(r.timestamp), source: "collar" };
    }
  }
  if (phone && validFix(phone.latitude, phone.longitude)) {
    return { lat: phone.latitude, lng: phone.longitude, at: toDate(phone.at), source: "phone" };
  }
  return null;
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;" })[c]);
}

function timeAgo(at, now) {
  if (!at) return "";
  const min = Math.max(0, Math.round((now - at.getTime()) / 60000));
  if (min < 1) return "just now";
  if (min < 60) return `${min} min ago`;
  const h = Math.round(min / 60);
  if (h < 48) return `${h} h ago`;
  return `${Math.round(h / 24)} days ago`;
}

const STYLE = `body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;background:#f8fafc;color:#1e293b}
main{max-width:640px;margin:0 auto;padding:16px}h1{font-size:22px;margin:8px 0}
.card{background:#fff;border:1px solid #e2e8f0;border-radius:16px;padding:16px;margin:12px 0}
.badge{display:inline-block;background:#ef4444;color:#fff;font-weight:700;font-size:12px;border-radius:20px;padding:3px 10px}
.muted{color:#64748b;font-size:14px}iframe{width:100%;height:320px;border:0;border-radius:12px}
a.btn{display:block;text-align:center;background:#0f9b8e;color:#fff;text-decoration:none;font-weight:700;padding:14px;border-radius:12px;margin-top:12px}`;

function page(title, body, { refresh = false } = {}) {
  return `<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex">${refresh ? "\n<meta http-equiv=\"refresh\" content=\"60\">" : ""}
<title>${escapeHtml(title)}</title><style>${STYLE}</style></head>
<body><main>${body}<p class="muted">Shared with HavaPaw.</p></main></body></html>`;
}

// Page shown while sharing is on. `pos` is from pickPosition (or null).
function renderLivePage({ petName, pos, now = Date.now() }) {
  const name = escapeHtml(petName || "The pet");
  if (!pos) {
    return page(`${petName || "Pet"}: live location`, `<span class="badge">EMERGENCY</span>
<h1>${name} is missing or needs help</h1>
<div class="card"><p>No position yet. The collar has not found its GPS position and the owner's phone
position was not shared. This page checks again every minute.</p></div>`, { refresh: true });
  }
  const lat = pos.lat.toFixed(6);
  const lng = pos.lng.toFixed(6);
  const d = 0.004;
  const bbox = [pos.lng - d, pos.lat - d, pos.lng + d, pos.lat + d].map((v) => v.toFixed(6)).join(",");
  const source = pos.source === "collar"
    ? `Position from ${name}'s collar`
    : "Position of the owner's phone (the collar has no GPS position yet)";
  const when = pos.at ? `, updated ${escapeHtml(timeAgo(pos.at, now))}` : "";
  return page(`${petName || "Pet"}: live location`, `<span class="badge">EMERGENCY</span>
<h1>${name} is missing or needs help</h1>
<p class="muted">${source}${when}. This page updates every minute while the owner is sharing.</p>
<div class="card"><iframe title="Map" src="https://www.openstreetmap.org/export/embed.html?bbox=${bbox}&amp;layer=mapnik&amp;marker=${lat},${lng}"></iframe>
<a class="btn" href="https://www.google.com/maps/search/?api=1&amp;query=${lat},${lng}">Open in Google Maps</a></div>`, { refresh: true });
}

function renderEndedPage() {
  return page("Location sharing has ended", `<h1>Location sharing has ended</h1>
<div class="card"><p>The owner has switched emergency mode off, so this pet's location is no longer shared.</p></div>`);
}

// A link is live only while its share is active AND the pet still points at this
// token. Turning emergency mode off removes the token from the pet, so sharing
// stops even if marking the share inactive failed.
function isShareLive(share, pet, token) {
  return Boolean(share && share.active === true && pet && pet.emergencyShareToken === token);
}

module.exports = { isValidToken, isShareLive, pickPosition, renderLivePage, renderEndedPage, escapeHtml, timeAgo };
