// The game itself on a PC without a Mac, in any moment, as somebody sees it but without words: its own core and its own renderer (tools/soft), and whoever
// stands in for life. Or a real life, with somebody who plays.
//
//   node app/tools/game.mjs <folder> <moment> ...      pictures, and sheet.jpg with all of them side by side
//   node app/tools/game.mjs <folder> faces <who> ...   portraits for the pages, by number and day: 1:5, 7:x:sleep
//   node app/tools/game.mjs <folder> widgets           the pictures in the widgets
//   node app/tools/game.mjs <folder> life 14 5         two weeks of somebody real (app/Life) whose seed is 5: moments, what is said and done, its pages.
//                                                      4-9 after that: nobody comes on those days. 4+9: somebody only sees to it
//
// A moment: who it is as for the app's own `-as`, then, all of it if one likes
//   :taps7        so many taps of a finger on an egg. egg:taps12+5 has hatched
//   :Ball.toss    a finger takes that and does something with it: toss, hold, over (its head), feint, hit, mouth, back (from the mouth), lay (over it), off (laid over it, and pulled off again after 6 s), drag, tug, bough.
//                 Ball and Blanket are there, an apple with ^Apple. Also :tap.nose, tap.ear, tap.tail ... and before that :turn-120, a finger that is drawn so far over the land.
//   :findstone+0.3  a finger taps the first stone in the picture, or bark, fern, sky; :at30x77 taps there, in hundredths; :toTarn+2 one walks there, :toTarn,wait8,call+6 and calls from there
//   :toSeaArch,wait8,look.marsh+0.5  one stands where a way leads out, and looks along it; :go.tide+1.5 on the way into that country, :with.tide+4 somebody comes in after one
//   :touch,give   what one does after three seconds: a deed, a gift, or an action of the ontology that somebody does
//   &7            with whom            #7#9   who else is there        @Den  @marsh   where
//   ^Berries      what has come there, and what it does something with: known:Eat^Berries, known:ChaseOff^Butterfly
//   +12           seconds after that   ~0.5   the hour, 0 day to 1 night
//
// SWIFT and SDKROOT as for soft.mjs. LOOKS is the folder of the web version, for the package sharp.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join, resolve } from 'node:path';
import { build } from './soft/soft.mjs';

const [out, ...rest] = process.argv.slice(2), faces = rest[0] === 'faces', own = faces || rest[0] === 'widgets' || rest[0] === 'life'; if (!rest.length) { console.log(readFileSync(new URL(import.meta.url), 'utf8').split('\n').slice(3, 22).join('\n')); process.exit(2); }
const sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'), dir = resolve(out), { exe, env } = build(), made = []; mkdirSync(dir, { recursive: true });
const said = execFileSync(exe, [own ? rest[0] : 'game', dir, ...(own ? rest.slice(1) : rest)], { env, encoding: 'utf8', maxBuffer: 1 << 28 });
for (const l of said.split('\n')) {
  const m = l.match(/^picture (\S+) (\d+) (\d+)/); if (!m) { if (l.trim()) console.log(l); continue; }
  const f = join(dir, m[1] + '.bgra'), b = readFileSync(f); for (let i = 0; i < b.length; i += 4) { const q = b[i]; b[i] = b[i + 2]; b[i + 2] = q; }
  await sharp(b, { raw: { width: +m[2], height: +m[3], channels: 4 } }).png().toFile(join(dir, m[1] + '.png')); rmSync(f); made.push([m[1], +m[2], +m[3]]);
}
const H = faces ? 220 : rest[0] === 'widgets' ? 420 : 860, wide = made.map(([, w, h]) => Math.round((w * H) / h) + 8), left = wide.map((_, i) => wide.slice(0, i).reduce((a, b) => a + b, 0));
const parts = await Promise.all(made.map(async ([n], i) => ({ input: await sharp(join(dir, n + '.png')).resize({ height: H }).png().toBuffer(), left: left[i], top: 0 })));
await sharp({ create: { width: wide.reduce((a, b) => a + b, 0), height: H, channels: 3, background: '#3a6a5a' } }).composite(parts).jpeg({ quality: 88 }).toFile(join(dir, 'sheet.jpg')); console.log(made.map((m) => m[0]).join(' '));
