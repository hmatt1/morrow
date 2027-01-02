// The first minute in each country, and the goodbye, drawn on this PC by the app's own renderer (tools/soft) with the game's own camera: where the egg lies by day,
// at dusk and at night, what the country does while it is tapped and as it hatches, and what comes up where somebody lay. For the eye, as tools/lives.mjs.
//
//   node app/tools/beginnings.mjs [country ...] [--only day,tapped]     pictures in <temp>/beginnings. SWIFT, SDKROOT as for tools/soft/soft.mjs
//   node app/tools/beginnings.mjs sheet <file.png>                    one sheet of all that lie there, a row for each country, with what is said
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

/** Whose egg it is there: one of those who are found in that country. */
const WHO = { wind: 'pip', tide: 'dollop', marsh: 'lull', canyon: 'cobble', snow: 'wane', wood: 'button', heath: 'whisk', rain: 'casement', bones: 'vesper', high: 'dander' };
const NAMES = { wind: 'Wind country', tide: 'Tidelands', marsh: 'Lantern marsh', canyon: 'Red canyon', snow: 'Snow country', wood: 'Giant wood', heath: 'Ember heath', rain: 'Rain terraces', bones: 'Bone desert', high: 'High meadow' };
/** open: seconds after the last tap. */
const SHOTS = { day: { hour: 0 }, dusk: { hour: 0.5 }, night: { hour: 1 }, tapped: { hour: 0.62, tapped: 2 }, hatching: { hour: 0, open: 5.7 }, goodbye: { hour: 0, gone: true } };
const SAYS = { day: 'Found, by day', dusk: 'At dusk', night: 'At night', tapped: 'Tapped', hatching: 'It has hatched', goodbye: 'After a goodbye' };
const here = dirname(fileURLToPath(import.meta.url)), sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'), dir = join(tmpdir(), 'beginnings'), args = process.argv.slice(2); mkdirSync(dir, { recursive: true });

if (args[0] === 'sheet') {
  const words = JSON.parse(readFileSync(join(here, '..', 'Core', 'Sources', 'MorrowCore', 'Resources', 'beginnings.json'), 'utf8')), W = 330, H = Math.round((W * 2556) / 1179), gap = 14, left = 400, top = 190, ids = Object.keys(WHO), shots = Object.keys(SHOTS), fonts = join(here, '..', 'Morrow', 'Fonts');
  const text = async (s, font, size, color, width) => ({ input: await sharp({ text: { text: `<span foreground="${color}">${s}</span>`, font: `${font} ${size}`, fontfile: join(fonts, font.replace(' ', '') + '.ttf'), width, rgba: true, dpi: 72 } }).png().toBuffer() });
  const parts = [], put = async (x, y, ...t) => { const p = await text(...t), m = await sharp(p.input).metadata(); parts.push({ ...p, left: Math.round(x), top: Math.round(y) }); return y + m.height; }, wide = left + shots.length * (W + gap) + 40, high = top + ids.length * (H + gap) + 40;
  await put(40, 36, 'Ten beginnings', 'Beasts Title', 58, '#2c2338', 900); for (const [i, s] of shots.entries()) await put(left + i * (W + gap), top - 42, SAYS[s], 'Beasts Word', 27, '#2c2338', W);
  for (const [j, id] of ids.entries()) {
    const y = top + j * (H + gap), w = words[id]; let at = await put(40, y + 8, NAMES[id], 'Beasts Name', 42, '#2c2338', left - 70);
    for (const [s, size, color, room] of [[w.found[0], 29, '#2c2338', 26], [w.found[1], 23, '#6a5c74', 10], ['After a goodbye', 19, '#a04a58', 40], [w.next[0], 25, '#2c2338', 6], ['Where somebody lay', 19, '#a04a58', 34], [w.stays[0], 25, '#2c2338', 6]]) at = await put(40, at + room, s, 'Beasts Line', size, color, left - 70);
    for (const [i, s] of shots.entries()) { const f = join(dir, `${id}-${s}.png`); if (existsSync(f)) parts.push({ input: await sharp(f).resize(W, H).png().toBuffer(), left: left + i * (W + gap), top: y }); }
  }
  await sharp({ create: { width: wide, height: high, channels: 3, background: '#f3ead9' } }).composite(parts).png({ compressionLevel: 9 }).toFile(resolve(args[1])); console.log(`${resolve(args[1])}, ${wide} by ${high}`);
} else {
  const { draw } = await import('./soft/soft.mjs'), only = args.includes('--only') ? args[args.indexOf('--only') + 1].split(',') : Object.keys(SHOTS), ids = args.filter((a) => WHO[a]), file = join(dir, 'starts.json');
  writeFileSync(file, JSON.stringify((ids.length ? ids : Object.keys(WHO)).flatMap((id) => only.map((s) => ({ name: `${id}-${s}`, country: id, who: WHO[id], ...SHOTS[s] }))))); console.log((await draw(file, dir, sharp, [], ['beginnings'])).trim());
}
