// Moments of a friend's visit, drawn on a PC with the app's own renderer (tools/soft) and the app's own VisitStage: what lies in the land, without words.
//
//   node app/tools/visit.mjs [out folder] [romp,nest,egg@8,all-signs] [hour] [country]     `@8`: after so many seconds of it, and `@8@eddy`: with another guest. all-signs: the sixteen signs in one picture
//
// SWIFT and SDKROOT as for soft.mjs. LOOKS is the folder of the web version, whose `sharp` writes the PNGs. One picture takes about ten seconds.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { build } from './soft/soft.mjs';

const [to = join(tmpdir(), 'visit'), which = 'signs,many,theirs,coming@4.6,here,romp@3,romp@8,chase,race,nest,half,egg,away,parted@5,all-signs', hour = '0', country = 'wind'] = process.argv.slice(2), out = resolve(to);
const sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'); mkdirSync(out, { recursive: true });
let made; try { made = build(); } catch (e) { console.log(e.message); process.exit(1); }
const said = execFileSync(made.exe, ['visits', out, which, hour, country], { env: made.env, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'inherit'] });
const done = []; for (const l of said.split('\n')) { const m = l.match(/^picture (\S+) (\d+) (\d+)/); if (!m) { if (l.trim()) console.log(l.trim()); continue; } const f = join(out, m[1] + '.bgra'), b = readFileSync(f); for (let i = 0; i < b.length; i += 4) { const t = b[i]; b[i] = b[i + 2]; b[i + 2] = t; } await sharp(b, { raw: { width: +m[2], height: +m[3], channels: 4 } }).png().toFile(join(out, m[1] + '.png')); rmSync(f); done.push(m[1]); }
const w = 400, h = 867, n = Math.min(5, done.length); if (n) await sharp({ create: { width: n * (w + 6), height: Math.ceil(done.length / n) * (h + 6), channels: 3, background: '#888' } }).composite(await Promise.all(done.map(async (d, i) => ({ input: await sharp(join(out, d + '.png')).resize(w, h).toBuffer(), left: (i % n) * (w + 6), top: Math.floor(i / n) * (h + 6) })))).png().toFile(join(out, 'all.png')); console.log(join(out, 'all.png'));
