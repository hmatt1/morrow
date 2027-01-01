// Are two pictures the same, but for the edges that every graphics card samples a little differently? What counts is explained at the top of web.mjs,
// which says the same and began it.
import { existsSync } from 'node:fs';
import { join } from 'node:path';

const W = 1179, H = 2556, T = 24;

/** kept, from: folders with pictures of the same names. limits: most % beyond an edge, places, color. Writes off-*.png into `to`. Returns how many are wrong. */
export async function against(sharp, kept, from, names, limits, to = from) {
  let bad = 0;
  for (const name of names) {
    const f = join(from, name + '.png'); if (!existsSync(f)) { console.log(`MISSING ${name}`); bad++; continue; }
    const [x, y] = await Promise.all([join(kept, name + '.png'), f].map((b) => sharp(b).resize(W, H, { fit: 'fill' }).removeAlpha().raw().toBuffer())), far = new Uint8Array(W * H), tiles = []; let n = 0;
    const beyond = (a, b, k) => { for (let c = 0; c < 3; c++) { let lo = 255, hi = 0; for (let q = -1; q < 2; q++) for (let i = -1; i < 2; i++) { const v = b[(k + q * W + i) * 3 + c]; if (v < lo) lo = v; if (v > hi) hi = v; } const v = a[k * 3 + c]; if (v < lo - 8 || v > hi + 8) return true; } return false; };
    for (let q = 1; q < H - 1; q++) for (let i = 1, k = q * W + 1; i < W - 1; i++, k++) if (beyond(x, y, k) || beyond(y, x, k)) { far[k] = 255; n++; }
    let places = 0; for (let q = 0; q + T <= H; q += T) for (let i = 0; i + T <= W; i += T) { let c = 0; const s = [0, 0, 0]; for (let r = q; r < q + T; r++) for (let k = r * W + i; k < r * W + i + T; k++) { if (far[k]) c++; for (let j = 0; j < 3; j++) s[j] += y[k * 3 + j] - x[k * 3 + j]; } if (c > (T * T) / 4) places++; tiles.push(Math.max(...s.map(Math.abs)) / T / T); }
    const off = (n / W / H) * 100, color = tiles.sort((a, b) => a - b)[tiles.length >> 1], ok = off < limits[0] && places <= limits[1] && color < limits[2]; if (!ok) bad++;
    console.log(`${ok ? 'ok   ' : 'LOOK '} ${name.padEnd(27)} ${off.toFixed(4).padStart(8)} % beyond an edge (${limits[0]})   ${String(places).padStart(3)} places (${limits[1]})   color ${color.toFixed(2)} (${limits[2]})`);
    await sharp(far, { raw: { width: W, height: H, channels: 1 } }).png().toFile(join(to, 'off-' + name + '.png'));
  }
  return bad;
}
