// A country as it lives, drawn on this PC (tools/soft) with the app's own camera: for the eye, since there is nothing to compare it with. What happens there,
// what it does when somebody is afraid, where they drink, and where each of its places is. Somebody stands in (StandIn.swift).
//
//   node app/tools/lives.mjs <country> [name ...]      one strip of pictures, <temp>/lives/<country>.png. SWIFT, SDKROOT as for tools/soft/soft.mjs
//
// A scene is a list of steps. Each says what is so from then on (place, action, signs, hour), what is asked for (happen: 1 to the right, -1 to the left), what life says (hear), how many
// seconds go by, and what the picture is called that is taken then.
import { mkdirSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { draw } from './soft/soft.mjs';

const at = (place, action, more) => ({ place: 'PlaceKind_' + place, action: action && 'Action_' + action, ...more }), afraid = { signs: ['WarningSign_Cowering'], action: 'Action_Hide' };
const SCENES = {
  marsh: [at('BlackWater', null, { hour: 1, seconds: 8, name: 'night' }), at('BlackWater', null, { happen: 1, seconds: 5, name: 'word' }), { ...afraid, seconds: 9, name: 'afraid' }, at('StreamBank', 'Paddle', { hour: 0.5, signs: [], seconds: 14, name: 'drinks' })],
  wood: [at('Glade', null, { hour: 0, seconds: 8, name: 'day' }), at('Glade', 'Wander', { happen: 1, seconds: 2, name: 'word' }), { seconds: 6, name: 'after-it' }, { ...afraid, seconds: 8, name: 'afraid' }, at('Rill', 'Paddle', { hour: 0.5, signs: [], seconds: 14, name: 'drinks' }), at('FernHall', 'Wander', { seconds: 12, name: 'ferns' }), at('RootArch', 'Wander', { hour: 1, seconds: 14, name: 'arch' }), at('UnderRoots', 'Sleep', { seconds: 14, name: 'sleeps' })],
  tide: [at('TidalFlats', null, { hour: 0, seconds: 8, name: 'out' }), at('TidalFlats', 'Wander', { happen: 1, seconds: 10, name: 'word' }), { seconds: 9, name: 'in' }, { seconds: 24, name: 'out-again' }, { ...afraid, hour: 0.5, seconds: 9, name: 'afraid' }, at('TidePools', 'Paddle', { signs: [], seconds: 16, name: 'drinks' }), at('SeaArch', 'Wander', { hour: 1, seconds: 26, name: 'arch' }), at('DryRock', 'Sleep', { seconds: 22, name: 'sleeps' })],
  snow: [at('Snowfield', null, { hour: 0, seconds: 8, name: 'day' }), at('Snowfield', 'Wander', { seconds: 12, name: 'line' }), at('Snowfield', null, { happen: 1, seconds: 6, name: 'snows' }), at('Snowfield', null, { hour: 1, seconds: 16, name: 'night' }), { happen: 1, seconds: 4, name: 'word' }, { hear: { Signal_SkyLights: 0.9 }, seconds: 40 }, { seconds: 4, name: 'moves' }, { hear: { Signal_SkyLights: 0, Signal_Rain: 0.5 }, hour: 0, seconds: 40, name: 'rain' }, { hear: { Signal_Rain: 1 }, seconds: 8, name: 'storm' }, { ...afraid, hear: { Signal_Rain: 0 }, hour: 1, seconds: 24, name: 'afraid' }, at('IceHole', 'Paddle', { hour: 0.5, signs: [], seconds: 16, name: 'drinks' }), at('Firs', 'Wander', { seconds: 14, name: 'firs' }), at('SnowHollow', 'Sleep', { seconds: 14, name: 'sleeps' })],
  rain: [at('Terraces', null, { hour: 0, seconds: 8, name: 'day' }), at('Terraces', null, { happen: 1, seconds: 8, name: 'word' }), { seconds: 30, name: 'after-it' }, { hear: { Signal_Rain: 0.5 }, seconds: 12, name: 'rain' }, { ...afraid, hear: { Signal_Rain: 0 }, seconds: 9, name: 'afraid' }, at('Paddies', 'Paddle', { hour: 0.5, signs: [], seconds: 16, name: 'drinks' }), at('BigLeaf', 'Wander', { happen: 1, seconds: 14, name: 'leaf' }), at('DryMound', 'Sleep', { hour: 1, seconds: 14, name: 'sleeps' })],
};
const [country, ...only] = process.argv.slice(2), steps = SCENES[country]; if (!steps) { console.log('which country? ' + Object.keys(SCENES).join(' ')); process.exit(2); }
const sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'), dir = join(tmpdir(), 'lives', country); mkdirSync(dir, { recursive: true });
const file = join(dir, 'steps.json'); writeFileSync(file, JSON.stringify({ country, steps: steps.map((s) => (only.length && s.name && !only.includes(s.name) ? { ...s, name: undefined } : s)) }));
console.log((await draw(file, dir, sharp, [], ['lives'])).trim()); const names = steps.map((s) => s.name).filter((n) => n && (!only.length || only.includes(n))), w = 400, h = 867;
await sharp({ create: { width: names.length * (w + 6), height: h, channels: 3, background: '#888' } }).composite(await Promise.all(names.map(async (n, i) => ({ input: await sharp(join(dir, n + '.png')).resize(w, h, { fit: 'fill' }).toBuffer(), left: i * (w + 6), top: 0 })))).png().toFile(join(tmpdir(), 'lives', country + '.png'));
