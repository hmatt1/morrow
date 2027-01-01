// The icon: Pip looks at you out of the long grass, as the app's own renderer draws it (tools/soft). By day, for a dark home screen, and in gray for a tinted one.
//
//   node app/tools/icon.mjs <folder>        icon.png, icon-dark.png, icon-tinted.png, 1024 by 1024. Without a folder: into app/Morrow/Assets.xcassets
//
// Two tones and hard edges, as everything in the game. SWIFT and SDKROOT as for tools/soft/soft.mjs; LOOKS is the folder of the web version, for sharp.
import { mkdirSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { draw } from './soft/soft.mjs';

const sharp = createRequire(join(resolve(process.env.LOOKS ?? '../morrow-game-looks'), 'package.json'))('sharp'), to = process.argv[2] ? resolve(process.argv[2]) : fileURLToPath(new URL('../Morrow/Assets.xcassets/AppIcon.appiconset/', import.meta.url)), dir = join(tmpdir(), 'icon'), N = 2048;
mkdirSync(dir, { recursive: true }); mkdirSync(to, { recursive: true });
const LOOKS = [['icon', { sky: '#57bdbb', low: '#8fd6c6', back: '#5f9a44', grass: '#c9c94f' }], ['icon-dark', { sky: '#0b2733', low: '#123c47', back: '#174d4b', grass: '#4f9d86' }]];
// Straight from the front: its ears go out of the picture to both sides, and its tail stands behind it like a flame. At night the same light lies on it.
const face = { name: 'pip', who: 'pip', from: 0, reach: 2.36, up: 0.76, size: N }, file = join(dir, 'faces.json');
writeFileSync(file, JSON.stringify([face])); await draw(file, dir, sharp, [], ['faces']);

/** Blades as broad as paper: each bows to one side. */
const blades = (color, l) => l.map(([x, h, lean, w]) => `<path fill="${color}" d="M${x - w} ${N} Q${x - w * 0.7 + lean * 0.25} ${N - h * 0.55} ${x + lean} ${N - h} Q${x + w * 0.9 + lean * 0.35} ${N - h * 0.5} ${x + w} ${N} Z"/>`).join('');
const svg = (s) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${N}" height="${N}">${s}</svg>`), BACK = [[60, 560, -120, 110], [300, 470, 90, 110], [1740, 480, -110, 120], [1980, 600, 90, 120]], FRONT = [[-20, 430, 110, 130], [210, 330, -90, 120], [430, 300, 120, 110], [700, 190, -70, 110], [960, 150, 90, 120], [1230, 180, -90, 120], [1500, 280, 110, 120], [1760, 340, -120, 120], [2020, 450, -60, 140]];
/** What it drew lies on clear ground, with its colors already as thin as its edges. */
const thick = async (f) => { const { data, info } = await sharp(f).ensureAlpha().raw().toBuffer({ resolveWithObject: true }); for (let i = 0; i < data.length; i += 4) { const a = data[i + 3]; if (a && a < 255) for (let c = 0; c < 3; c++) data[i + c] = Math.min(255, Math.round((data[i + c] * 255) / a)); } return sharp(data, { raw: info }).png().toBuffer(); };

const pip = await thick(join(dir, 'pip.png'));
for (const [name, c] of LOOKS) {
  const ground = svg(`<rect width="${N}" height="${N}" fill="${c.sky}"/><path fill="${c.low}" d="M0 1330 Q520 1240 1024 1320 T2048 1290 V2048 H0 Z"/>${blades(c.back, BACK)}`);
  await sharp(ground).composite([{ input: pip }, { input: svg(blades(c.grass, FRONT)) }]).png().toFile(join(dir, name + '-large.png'));
  await sharp(join(dir, name + '-large.png')).resize(1024).removeAlpha().png({ compressionLevel: 9 }).toFile(join(to, name + '.png'));
}
// Tinted: iOS lays one color over it, so only light and dark may say anything. Nothing but Pip, on black.
await sharp(svg(`<rect width="${N}" height="${N}" fill="#0c0c0c"/>`)).composite([{ input: pip }, { input: svg(blades('#4a4a4a', FRONT)) }]).png().toFile(join(dir, 'icon-tinted-large.png'));
await sharp(join(dir, 'icon-tinted-large.png')).resize(1024).removeAlpha().greyscale().png({ compressionLevel: 9 }).toFile(join(to, 'icon-tinted.png'));
console.log('icon.png, icon-dark.png, icon-tinted.png in ' + to);
