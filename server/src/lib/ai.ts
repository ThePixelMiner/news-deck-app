import { GoogleGenAI } from '@google/genai';
import { z } from 'zod';
import { config } from './config.js';

const ai = new GoogleGenAI({ vertexai: true, project: config.GCP_PROJECT, location: config.GCP_LOCATION });

export async function embed(text: string): Promise<number[]> {
  const res = await ai.models.embedContent({ model: config.EMBED_MODEL, contents: text.slice(0, 8000) });
  const values = res.embeddings?.[0]?.values;
  if (!values) throw new Error('no embedding returned');
  return values;
}

// What the writer must return for one story.
export const Draft = z.object({
  style: z.enum(['photo', 'number', 'sides']),
  headline_en: z.string().max(90),
  headline_ta: z.string().max(120),
  summary_en: z.string(),
  summary_ta: z.string(),
  big_number: z.string().nullable(),
  side_govt: z.string().nullable(),
  side_opp: z.string().nullable(),
  record_shows: z.string().nullable(),
  topic: z.string(),
  risk: z.enum(['death', 'court', 'communal', 'breaking']).nullable(),
  ring_slides: z.array(z.object({ title: z.string(), text: z.string() })).min(3).max(6),
});
export type Draft = z.infer<typeof Draft>;

const PROMPT_VERSION = 'write-v1';

const RULES = `You write one news card for a Tamil Nadu news app from the reports given.
Rules:
- Use only facts that appear in at least two of the reports. If a fact is in one report only, leave it out.
- Quote people only with words that appear exactly in a report.
- Headline: plain, under 12 words, no clickbait, no question unless it is a real policy question.
- Summary: about 60 words, what happened, who it affects, what happens next.
- style: "number" when one figure is the story (rain mm, price, count); "sides" when the topic is politics
  and there are clear government and opposition positions; otherwise "photo".
- For "sides": state each side fairly in their own terms; record_shows is one checkable fact from a report.
- Never use party colours, never take a side, never guess.
- risk: "death", "court", "communal" or "breaking" if the story involves any of these, else null.
- Tamil text must be natural spoken-written Tamil, not a word-for-word translation.`;

export async function writeCard(reports: { outlet: string; title: string; body: string }[]): Promise<{ draft: Draft; promptVersion: string }> {
  const text = reports.map((r, i) => `REPORT ${i + 1} (${r.outlet})\n${r.title}\n${r.body}`).join('\n\n');
  const res = await ai.models.generateContent({
    model: config.WRITE_MODEL,
    contents: [{ role: 'user', parts: [{ text: `${RULES}\n\n${text}` }] }],
    config: { responseMimeType: 'application/json', temperature: 0.2 },
  });
  const draft = Draft.parse(JSON.parse(res.text ?? '{}'));
  return { draft, promptVersion: PROMPT_VERSION };
}

// Second pass: a separate call checks the draft against the reports.
export const Check = z.object({
  facts_two_sources: z.boolean(),
  quotes_match: z.boolean(),
  problems: z.array(z.string()),
});

export async function checkCard(draft: Draft, reports: { outlet: string; title: string; body: string }[]) {
  const text = reports.map((r, i) => `REPORT ${i + 1} (${r.outlet})\n${r.title}\n${r.body}`).join('\n\n');
  const res = await ai.models.generateContent({
    model: config.WRITE_MODEL,
    contents: [{ role: 'user', parts: [{ text: `Check this news card against the reports. List every claim not supported by at least two reports and every quote that does not match a report word for word. Answer JSON {facts_two_sources, quotes_match, problems}.\n\nCARD\n${JSON.stringify(draft)}\n\n${text}` }] }],
    config: { responseMimeType: 'application/json', temperature: 0 },
  });
  return Check.parse(JSON.parse(res.text ?? '{}'));
}

