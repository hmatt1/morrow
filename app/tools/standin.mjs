// A stand-in for whoever will live in the app: Pip from the web version, in a few still poses. It goes as soon as app/Beasts is there.
//
//   node app/tools/standin.mjs <looks>        writes app/Core/Sources/MorrowCore/Resources/standin.bin
//
// The file: how many corners, indices, poses, and poses in a stride (four whole numbers), how long a stride is and how high somebody's head is
// (two floats). For each corner 16 half floats: color and shade, the same two for its markings, where on the head it is (in radii; on an eye
// where on the eye), and how far inside its marking, or 9 on an eye. Then the indices, 16 bits each. Then for each pose and corner three
// half floats, where it is, seen from between its feet with the face along +z, and four signed bytes, its normal. Poses are named in POSES.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const looks = resolve(process.argv[2] ?? '.'), to = join(dirname(dirname(fileURLToPath(import.meta.url))), 'Core', 'Sources', 'MorrowCore', 'Resources'), STRIDE = 8, POSES = ['stand', 'look', 'down', 'sleep', 'glad'];
const { launch } = await import(pathToFileURL(join(looks, 'tools', 'browser.mjs')).href), b = await launch(), p = await b.newPage(); p.on('pageerror', (e) => { throw e; });
await p.setViewport({ width: 393, height: 852, deviceScaleFactor: 1 }); await p.goto(pathToFileURL(join(looks, 'wild', 'world.html')).href + '?still&country=wind&who=pip&hour=0&with=,'); await p.waitForFunction(() => document.documentElement.dataset.ready === '1');
const got = await p.evaluate((STRIDE, POSES) => {
  const { k, pet, life } = look, A = pet.a, P = pet.P, V = k.at.constructor, flat = k.land; flat.y = () => 0; flat.normal = (x, z, out = new V()) => out.set(0, 1, 0); k.blocks.length = 0; look.set({ mood: 'content' });
  const body = pet.meshes.find((m) => m.isSkinnedMesh), eyes = pet.eyes?.mesh, g = body.geometry.attributes, U = pet.skin.uniforms, v = new V(), n = g.position.count, head = U.uHead.value, R = U.uHeadR.value, r4 = (x) => Math.round(x * 1e4) / 1e4, still = [];
  const marked = (i) => { const u = g.how.getX(i), w = g.how.getY(i), m = g.how.getZ(i), kind = Math.floor(g.how.getW(i) + 0.5); if (m < 0.035) return -1; return kind === 4 ? u - 1 + m * 0.62 : kind === 5 ? u - 1 + m + 0.05 * (Math.abs(((((w * 2.4) % 1) + 1) % 1) - 0.5) * 4 - 1) : -1; };
  for (let i = 0; i < n; i++) still.push(...['color', 'shade', 'color2', 'shade2'].flatMap((a) => [g[a].getX(i), g[a].getY(i), g[a].getZ(i)]), ...(g.more.getZ(i) > 0.5 ? [(g.position.getX(i) - head.x) / R, (g.position.getY(i) - head.y) / R, (g.position.getZ(i) - head.z) / R] : [0, -9, 0]), marked(i));
  const index = [...body.geometry.index.array], e = eyes.geometry, E = e.attributes, count = e.instanceCount; for (let j = 0; j < count; j++) { const at = still.length / 16; for (let i = 0; i < E.position.count; i++) still.push(E.iris.getX(j), E.iris.getY(j), E.iris.getZ(j), E.white.getX(j), E.white.getY(j), E.white.getZ(j), E.skin.getX(j), E.skin.getY(j), E.skin.getZ(j), E.skin2.getX(j), E.skin2.getY(j), E.skin2.getZ(j), E.position.getX(i), E.position.getY(i), E.position.getZ(i), 9); for (const q of e.index.array) index.push(at + q); }
  const pose = () => {
    k.scene.updateMatrixWorld(true); const o = [], N = [], h = A.heading, c = Math.cos(h), s = Math.sin(h), put = (v) => { const x = v.x - A.pos.x, z = v.z - A.pos.z; o.push(r4(x * c - z * s), r4(v.y), r4(x * s + z * c)); };
    for (let i = 0; i < n; i++) { body.getVertexPosition(i, v); put(v); }
    for (let j = 0; j < count; j++) for (let i = 0; i < E.position.count; i++) { const x = E.position.getX(i), y = E.position.getY(i), z = E.position.getZ(i), q = (a) => E.m0['get' + a](j) * x + E.m1['get' + a](j) * y + E.m2['get' + a](j) * z + E.m3['get' + a](j); put(v.set(q('X'), q('Y'), q('Z'))); }
    N.length = o.length; N.fill(0); const P3 = (i) => [o[i * 3], o[i * 3 + 1], o[i * 3 + 2]], same = new Map(), first = []; for (let i = 0; i < still.length / 16; i++) { const key = i < n ? [g.position.getX(i), g.position.getY(i), g.position.getZ(i), g.normal.getX(i), g.normal.getY(i), g.normal.getZ(i)].map((x) => x.toFixed(4)).join() : 'e' + i; if (!same.has(key)) same.set(key, i); first.push(same.get(key)); }
    for (let t = 0; t < index.length; t += 3) { const [a, b, d] = [index[t], index[t + 1], index[t + 2]], A0 = P3(a), B0 = P3(b), C0 = P3(d), x = [0, 1, 2].map((i) => B0[i] - A0[i]), y = [0, 1, 2].map((i) => C0[i] - A0[i]), f = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]; for (const q of [a, b, d]) for (let i = 0; i < 3; i++) N[first[q] * 3 + i] += f[i]; }
    const out = []; for (let i = 0; i < first.length; i++) { const q = first[i] * 3, l = Math.hypot(N[q], N[q + 1], N[q + 2]) || 1; out.push(N[q] / l, N[q + 1] / l, N[q + 2] / l); } return { at: o, normal: out.map(r4) };
  };
  const doing = { stand: 'watch', look: 'greet', down: 'graze', sleep: 'nap', glad: 'play' }, poses = []; let tall = 0;
  for (const name of POSES) { life.begin('watch', { at: { x: A.pos.x, z: A.pos.z, face: A.heading }, time: 99 }); life.fear = 0; look.step(1); life.begin(doing[name], { at: { x: A.pos.x, z: A.pos.z, face: look.see.angle }, time: 99 }); look.step(name === 'glad' ? 0.9 : name === 'sleep' ? 9 : 4); poses.push(pose()); if (name === 'stand') tall = A.head.y; }
  // A stride: from one time the first foot is set down to the next, in even parts of the way.
  life.begin('watch', { at: { x: A.pos.x, z: A.pos.z, face: 0 }, time: 1 }); look.step(1); life.begin('watch', { at: { x: A.pos.x, z: A.pos.z + 400 }, time: 99 }); A.go(A.pos.x, A.pos.z + 400, { speed: 0.9 }); look.step(4); const leg = A.legs[0], downs = []; let was = false, t = 0; const way = []; while (downs.length < 3 && t < 900) { look.step(1 / 60); t++; const up = (leg.footNow ?? leg.w).y > 0.02; if (was && !up) downs.push([t, A.pos.z]); was = up; way.push(pose()); }
  const from = downs[0][0], to = downs[1][0], long = downs[1][1] - downs[0][1]; for (let i = 0; i < STRIDE; i++) poses.push(way[Math.round(from + ((to - from) * i) / STRIDE) - 1]);
  return { still, index, poses, long, tall, legs: A.legs.length, frames: to - from, mouthAt: U.uMouthAt.value.toArray().map((x, i) => (x - head.toArray()[i]) / R), mouthR: U.uMouthR.value / R, mouth: U.uMouth.value.toArray(), ink: U.uInk.value.toArray(), n };
}, STRIDE, POSES);
await b.close();
const half = (x) => { const f = new Float32Array([x]), u = new Uint32Array(f.buffer)[0], s = (u >>> 16) & 0x8000, e = ((u >>> 23) & 255) - 112, m = (u >>> 13) & 1023; return e <= 0 ? (e < -10 ? s : s | (((m | 1024) >> (1 - e)) & 1023)) : e > 30 ? s | 0x7bff : s | (e << 10) | m; };
const corners = got.still.length / 16, parts = [Buffer.from(new Uint32Array([corners, got.index.length, got.poses.length, STRIDE]).buffer), Buffer.from(new Float32Array([got.long, got.tall]).buffer), Buffer.from(Uint16Array.from(got.still, half).buffer), Buffer.from(Uint16Array.from(got.index).buffer)];
for (const q of got.poses) { const d = Buffer.alloc(corners * 10); for (let i = 0; i < corners; i++) { for (let j = 0; j < 3; j++) { d.writeUInt16LE(half(q.at[i * 3 + j]), i * 10 + j * 2); d.writeInt8(Math.round(Math.max(-1, Math.min(1, q.normal[i * 3 + j])) * 127), i * 10 + 6 + j); } } parts.push(d); }
mkdirSync(to, { recursive: true }); const all = Buffer.concat(parts); writeFileSync(join(to, 'standin.bin'), all);
console.log(`${corners} corners, ${got.index.length / 3} triangles, ${got.poses.length} poses, a stride ${got.long.toFixed(3)} in ${got.frames} frames, head at ${got.tall.toFixed(2)}, ${Math.round(all.length / 1024)} KB`, JSON.stringify({ mouthAt: got.mouthAt, mouthR: got.mouthR, mouth: got.mouth, ink: got.ink }));
