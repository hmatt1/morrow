// The lines for particular creatures: what the web version says of one and of nobody else, by the ontology's name of its line. It only reads there.
//
//   node app/tools/lines.mjs <looks>      writes lines.json for the app, and says what it left out
//
// Two kinds: what is said of it in one country (countries.json), and what is said of it anywhere (creatures.json). Countries/Lines.swift in the core chooses.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const looks = process.argv[2], app = dirname(dirname(fileURLToPath(import.meta.url))); if (!looks) { console.log('node app/tools/lines.mjs <looks>'); process.exit(2); }
const read = (n) => JSON.parse(readFileSync(join(resolve(looks), 'wild', 'data', n), 'utf8'));
/** What the web version's creatures do, by the names of the ontology: as in countries.mjs, and what only particular ones have a line for. */
const WATCH = ['', 'Action_KeepWatch'], DOING = {
  watch: WATCH, roam: ['Action_Wander'], wade: ['Action_Wander'], sniff: ['Action_Investigate'], graze: ['Action_Eat'], drink: ['Action_Paddle'], nap: ['Action_Sleep'], bask: ['Action_Bask'], play: ['Action_Hop'], greet: ['Action_RunToMeet', 'Action_ComeWhenCalled'], chase: ['Action_PlayCatch'],
  call: ['Action_CallOut'], gust: ['Action_GoWithTheWind'], meet: ['Action_GreetTheGiant'], answer: ['Action_AnswerTheSky', 'Happening_SkyLights'], bathe: ['Action_BatheInRain'], soaked: ['Happening_AfternoonRain'], shelter: ['Action_SeekShelter'], afraid: ['Action_Hide', 'WarningSign_Cowering'],
};
/** The same word means a place in one country and another one in the next. */
const PLACES = { high: { edge: ['PlaceKind_MeadowEdge'] }, tide: { refuge: ['PlaceKind_DryRock'] } };
/** Of lines that change with the tide or the rain the web version's data has the one for when the sea is out and it doesn't rain. Only these are true at any time. */
const ALWAYS = ['tide.cobble.afraid', 'tide.umber.afraid', 'rain.umber.afraid'];
/** Skim is called quill in the web version's files. The families that were bred there have no line in the ontology, and no lines here. */
const line = (id) => 'Line_' + (id === 'quill' ? 'Skim' : id[0].toUpperCase() + id.slice(1));

const out = { anywhere: {} }, left = [];
function put(country, who, says, places = {}) {
  for (const [verb, l] of Object.entries(says ?? {})) {
    const at = `${country}.${who}.${verb}`, to = places[verb] ?? DOING[verb]; if (!to || (l?.changes && !ALWAYS.includes(at))) { left.push(at); continue; }
    const own = ((out[country] ??= {})[line(who)] ??= {}); for (const k of to) own[k] = [l?.changes ?? l].flat().map((s) => s.replaceAll("'", '’'));
  }
}
for (const c of read('countries.json')) for (const [who, says] of Object.entries(c.says)) if (who !== 'any') put(c.id, who, says, PLACES[c.id]);
for (const c of read('creatures.json')) put('anywhere', c.id, c.says);
writeFileSync(join(app, 'Core', 'Sources', 'MorrowCore', 'Resources', 'lines.json'), JSON.stringify(out, null, 1).replace(/\[\s+("[^\]]*")\s+\]/g, (_, l) => `[${l.replace(/\s*\n\s*/g, ' ')}]`) + '\n');
console.log(`${Object.values(out).flatMap((c) => Object.values(c)).flatMap((l) => Object.keys(l)).length} keys, for ${new Set(Object.values(out).flatMap((c) => Object.keys(c))).size} lines. Left out: ${left.join(', ') || 'nothing'}`);
