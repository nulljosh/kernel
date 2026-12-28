// POST { text, title, question } -> { answer }
// Answers one question about one chapter, from that chapter only; of a long chapter, from the parts that match the question. Signed-in accounts
// only, and metered in KV like the voices (per account per day, the whole app per month), so it
// cannot become a free unmetered model proxy.
import { tooMany, slowDown } from "../../src/lib/quota.js";
import { userOf, spend, needsPro } from "./speak.js";

const MODEL = "@cf/meta/llama-3.3-70b-instruct-fp8-fast";
const MAX_CHARS = 12000;

export async function onRequest({ request, env }) {
  if (await tooMany(request, "ask")) return slowDown();
  if (request.method !== "POST") return json({ error: "POST only" }, 405);
  const uid = await userOf(request.headers.get("authorization") || "");
  if (!uid) return json({ error: "Sign in required." }, 401);
  if (await needsPro(request, env, uid)) return json({ error: "Ask a chapter needs Kernel Pro.", pro: true }, 402);
  const body = await request.json().catch(() => ({}));
  const question = String(body.question || "").trim().slice(0, 500);
  const { text, part } = excerpt(String(body.text || "").trim().slice(0, 1.9e6), question);
  if (!text || !question) return json({ error: "Ask a question about a chapter." }, 400);
  const over = await spend(env.TTS_KV, `u:${uid}`, text.length + question.length, { day: +env.ASK_DAILY_CHARS || 150000, month: +env.ASK_MONTHLY_CHARS || 5000000 }, new Date(), "ask:");
  if (over) return json({ error: over === "day" ? "That is enough questions for today. Try again tomorrow." : "Questions are paused for the rest of the month." }, 429);
  let out;
  try {
    out = await env.AI.run(MODEL, { messages: messages(String(body.title || "this book").slice(0, 200), text, question, part), max_tokens: 400 });
  } catch {
    return json({ error: "Could not answer that right now." }, 502);
  }
  const answer = (out?.response || "").trim();
  return answer ? json({ answer: part ? `${answer}\n\nThis chapter is long, so the answer comes from the parts closest to your question.` : answer }) : json({ error: "Could not answer that right now." }, 502);
}

// A whole book's chapter can run to 100,000 characters. Keep the pieces that share the question's rarer words, with the
// piece on either side of each, in reading order. ponytail: words, not meaning; embeddings if answers miss too often.
export function excerpt(text, question, max = MAX_CHARS) {
  if (text.length <= max) return { text, part: false };
  const pieces = [""];
  for (const s of text.split(/(?<=[.!?]["'\u201D\u2019)]?)\s+|\n\s*\n/)) for (let i = 0; i < s.length; i += 900) {
    if (pieces.at(-1).length + s.length > 900) pieces.push("");
    pieces[pieces.length - 1] += (pieces.at(-1) ? " " : "") + s.slice(i, i + 900);
  }
  const words = [...new Set(question.toLowerCase().match(/[\p{L}\d]{4,}/gu) || [])].map(w => w.length > 5 ? w.slice(0, -2) : w);   // "battles" finds "battle"
  const low = pieces.map(p => p.toLowerCase());
  const rare = words.map(w => { const n = low.filter(p => p.includes(w)).length; return n ? 1 / n : 0; });
  const score = low.map(p => words.reduce((sum, w, k) => sum + (p.includes(w) ? rare[k] : 0), 0));
  const keep = new Set();
  let left = max;
  const take = i => { if (pieces[i] && !keep.has(i) && pieces[i].length + 7 <= left) { keep.add(i); left -= pieces[i].length + 7; } };
  for (const i of score.map((_, i) => i).filter(i => score[i] > 0).sort((a, b) => score[b] - score[a])) { take(i); take(i + 1); take(i - 1); }
  for (let i = 0; i < pieces.length && left > 900; i++) take(i);   // nothing matched, or room to spare: from the top
  return { text: [...keep].sort((a, b) => a - b).map((i, k, all) => (k && all[k - 1] !== i - 1 ? "[...]\n" : "") + pieces[i]).join("\n"), part: true };
}

export function messages(title, text, question, part = false) {
  return [
    { role: "system", content:
      "You answer a reader's question about one book chapter, using only the chapter notes given. " +
      "Plain spoken English, 1 to 4 short sentences, no markdown, no lists. " +
      (part ? "You are given only parts of a long chapter, so never say the chapter does not mention something; say you did not find it. " : "") +
      "If the notes do not cover it, say so in one sentence and offer what they do say that is closest." },
    { role: "user", content: `Book: ${title}\n\nChapter notes:\n${text}\n\nQuestion: ${question}` },
  ];
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), { status, headers: { "content-type": "application/json" } });
}
