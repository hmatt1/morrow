// The countries' moments (countries.mjs), drawn by the app's own renderer on this PC (tools/soft), against the web version's pictures in tools/moments.
// So whoever builds a country sees it within a minute, and GitHub only has the last word.
//
//   node app/tools/moments.mjs [id ...] [--near]    draws and compares; pictures, and off-*.png where they differ, in <temp>/moments. SWIFT and SDKROOT
//                                                   as for tools/soft/soft.mjs. --near: also beside-*.png, web version and app next to each other
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { against } from './same.mjs';
import { draw } from './soft/soft.mjs';

const tools = dirname(fileURLToPath(import.meta.url)), resources = join(tools, '..', 'Core', 'Sources', 'MorrowCore', 'Resources'), dir = join(tmpdir(), 'moments'), args = process.argv.slice(2), kept = join(tools, 'moments');
const sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'), limits = Object.fromEntries([...readFileSync(join(tools, 'countries.mjs'), 'utf8').matchAll(/^ {2}(\w+): \{ act:.*limits: (\[[\d., ]+\])/gm)].map((m) => [m[1], JSON.parse(m[2])]));
const ids = args.filter((a) => !a.startsWith('--')); if (!ids.length) ids.push(...Object.keys(limits)); mkdirSync(dir, { recursive: true });
const all = ids.flatMap((id) => JSON.parse(readFileSync(join(resources, `moments-${id}.json`), 'utf8'))), file = join(dir, 'scenes.json'); writeFileSync(file, JSON.stringify(all.map((m) => ({ name: m.name, eye: m.eye, moment: m, beings: [] }))));
const said = (await draw(file, dir, sharp, [['World.swift', 'planting.near = 0', 'planting.near += 0']])).split('\n').filter((l) => /fail|times/.test(l)); if (said.length) console.log(said.join('\n'));
let bad = 0; for (const id of ids) bad += await against(sharp, kept, dir, all.filter((m) => m.country === id).map((m) => m.name), limits[id]);
if (args.includes('--near')) for (const m of all) { const [a, b] = await Promise.all([join(kept, m.name + '.png'), join(dir, m.name + '.png')].map((f) => sharp(f).resize(786).toBuffer())); await sharp({ create: { width: 1580, height: 1704, channels: 3, background: '#888' } }).composite([{ input: a, left: 0, top: 0 }, { input: b, left: 794, top: 0 }]).png().toFile(join(dir, 'beside-' + m.name + '.png')); }
console.log(bad ? `${bad} to look at, in ${dir}` : 'fine'); process.exitCode = bad ? 1 : 0;
