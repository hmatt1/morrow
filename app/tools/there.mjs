// What comes and goes in each country by itself, as the ontology has it: which things can be at which of its places, how much rain and wind gets there, and what
// each happening gives. It only reads the ontology.
//
//   node app/tools/there.mjs <ontology>      writes there.json for the app. <ontology> is the folder with samples in it
//
// How all of it looks is in Kit/There.swift, Kit/Weather.swift and a file for each country. A test holds the two together: what can come has to have a look.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const from = process.argv[2], app = dirname(dirname(fileURLToPath(import.meta.url))); if (!from) { console.log('node app/tools/there.mjs <ontology>'); process.exit(2); }
const dir = join(resolve(from), 'samples'), all = readdirSync(dir).filter((f) => f.endsWith('.jsonld')).flatMap((f) => JSON.parse(readFileSync(join(dir, f), 'utf8'))['@graph'] ?? []);
const list = (v) => (v === undefined ? [] : [v].flat()), bare = (s) => s.replace(/^life:/, ''), by = new Map(all.map((e) => [e['@id'], e])), type = (t) => all.filter((e) => e['@type'] === t);
const states = (p) => Object.fromEntries(list(p.startsWith).map((s) => [bare(s.state), s.level]));

// A happening says what it needs of a place. What changes by the hour, the season or the weather isn't asked here: life knows that.
const changes = /^life:(Signal_|State_Dampness)/, makers = type('HappeningDefinition').filter((h) => h.makes), needs = (h) => list(h.onlyWhen).filter((w) => w.quantity && !changes.test(w.quantity));
const homes = {};
for (const h of type('HomeKindDefinition')) {
  const id = bare(h['@id']).replace('HomeKind_', '').toLowerCase(); if (id === 'cottage') continue; // it has no country
  const rain = list(h.emits).find((e) => e.signal === 'life:Signal_Rain')?.level ?? 0, places = {};
  for (const p of list(h.opensWith)) {
    const s = states(by.get(p)), kinds = makers.filter((m) => needs(m).every((w) => (s[bare(w.quantity)] ?? 0) >= (w.atLeast ?? 0))).flatMap((m) => list(m.makes).map((q) => bare(q.madeKind)));
    places[bare(p)] = { sky: s.State_OpenSky ?? 0, windy: s.State_Windswept ?? 0, kinds: [...new Set(kinds)].sort() };
  }
  homes[id] = { rain, places };
}
const happenings = Object.fromEntries(type('HappeningDefinition').filter((h) => h.emits).map((h) => [bare(h['@id']), list(h.emits).filter((e) => !/Festivity|Remembrance|Novelty/.test(e.signal)).map((e) => ({ signal: bare(e.signal), level: e.level }))]).filter(([, l]) => l.length));
// Thunder never comes in deep winter, and then rain is snow: the same number says where that begins.
const winter = list(by.get('life:Happening_Thunder').onlyWhen).find((w) => w.quantity === 'life:Signal_Winter').below;
writeFileSync(join(app, 'Core', 'Sources', 'MorrowCore', 'Resources', 'there.json'), JSON.stringify({ winter, happenings, homes }, null, 1).replace(/\[\s+((?:"[^"]*"(?:,\s+)?)+)\s+\]/g, (_, l) => `[${l.replace(/\s*\n\s*/g, ' ').trim()}]`).replace(/\{\s+"signal": ("[^"]*"),\s+"level": ([\d.]+)\s+\}/g, '{ "signal": $1, "level": $2 }') + '\n');
for (const [id, h] of Object.entries(homes)) console.log(id.padEnd(7), 'rain', h.rain, ' ', Object.entries(h.places).map(([p, q]) => `${p.replace('PlaceKind_', '')}${q.windy ? ' (wind ' + q.windy + ')' : ''}: ${q.kinds.map((k) => k.replace('ThingKind_', '')).join(', ') || '-'}`).join(' | '));
