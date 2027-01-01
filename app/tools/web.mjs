// What the app takes from the web version, and how the two are compared. It only reads there.
//
//   node app/tools/web.mjs data <looks>                         countries.json and moments.json for the app, numbers.json for the tests
//   node app/tools/web.mjs pictures <looks> <folder>            the moments as the web version draws them, without what Step 1 leaves out
//   node app/tools/web.mjs against <looks> <folder> [<web>]     pictures from the app (the artifact of ios.yml) against those
//
// <looks> is the folder of the web version, with its node_modules. Step 1 has no creature, so golden.mjs --against finds a hole where it
// stands. Here the web version is asked for the same moments without creature, seeds, birds, cloth, heather, slabs and steam, and the
// measure is that of golden.mjs: pixels off by more than 8 of 255, how many of them lie within an area, and the rest at a sixth.
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const [verb, where, folder, web] = process.argv.slice(2), app = dirname(dirname(fileURLToPath(import.meta.url)));
if (!['data', 'pictures', 'against'].includes(verb) || !where || (verb !== 'data' && !folder)) { console.log(readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(0, 11).join('\n')); process.exit(2); }
const looks = resolve(where), need = createRequire(join(looks, 'package.json')), W = 1179, H = 2556;
/** country, who the camera looks at, hour, seconds, more: names as in golden.mjs. */
const MOMENTS = [['wind', 'pip', 0, 6], ['wind', 'umber', 0.5, 6], ['wind', 'hark', 1, 6, 'mood=afraid'], ['heath', 'whisk', 0, 6], ['heath', 'trestle', 1, 6]];
const name = ([c, w, h, s, more]) => `${c}-${w}-${h}-${s}${more ? '-' + more.replace(/[=,]/g, '_') : ''}`;
const r = (v) => Number(Number(v).toPrecision(9)), list = (l) => Array.from(l, r);
const json = (o) => JSON.stringify(o, null, 1).replace(/\[\s+(-?[\d.e+-]+(?:,\s+-?[\d.e+-]+)*)\s+\]/g, (_, l) => `[${l.replace(/\s+/g, ' ')}]`) + '\n';

/** Opens the web version at each moment, without what the app doesn't have, and gives the page to f. */
async function moments(f) {
  const { launch } = await import(pathToFileURL(join(looks, 'tools', 'browser.mjs')).href), b = await launch();
  try {
    for (const m of MOMENTS) {
      const [c, w, h, s, more] = m, p = await b.newPage(); p.on('pageerror', (e) => { throw e; });
      await p.evaluateOnNewDocument(() => {
        let country; Object.defineProperty(window, 'COUNTRY', { get: () => country, set(v) {
          const build = v.build; country = v; v.build = (k) => {
            const W = build.call(v, k); window.STONES = null;
            // What stays: land, ridges, sky, clouds, water, and in Wind country grass, tree and stones.
            const first = k.scene.children.filter((o) => o.userData.cast === true), still = v.id === 'wind' ? first : [];
            for (const o of [...k.scene.children]) { const g = o.geometry, u = o.material?.uniforms ?? {}, n = o.renderOrder, keep = still.includes(o) || (o.userData.cast !== true && ((u.uStone && n === 3) || n === 3 || n === 4 || n === 8 || n === 9 || n === 2 || (v.id === 'wind' && k.plants[0].lods.some((l) => l.m === o)))) && g.type !== 'PlaneGeometry'; if (u.uStone && n === 3) window.STONES = u; if (!keep) k.scene.remove(o); }
            if (v.id !== 'wind') k.plants.length = 0;
            return W;
          };
        } });
      });
      await p.setViewport({ width: 393, height: 852, deviceScaleFactor: 3 });
      await p.goto(pathToFileURL(join(looks, 'wild', 'world.html')).href + `?still&country=${c}&who=${w}&hour=${h}&safe=59,0,34,0${more ? '&' + more : ''}`);
      await p.waitForFunction(() => document.documentElement.dataset.ready === '1', { timeout: 60000 });
      await p.evaluate((s) => { look.pet.group.visible = false; const h = look.state.hour; look.step(s - 2 / 60); // for one step the hour is another one: then the shadow map is drawn again in the last, as the app does it
        look.state.hour = h < 1 ? 1 : 0; look.step(1 / 60); look.state.hour = h; look.step(1 / 60); document.querySelector('.u').style.display = 'none'; }, s);
      await f(name(m), p, m); await p.close();
    }
  } finally { await b.close(); }
}
const take = async (to) => { mkdirSync(to, { recursive: true }); await moments(async (n, p) => { await p.screenshot({ type: 'png', path: join(to, n + '.png') }); console.log(n); }); };

if (verb === 'pictures') await take(resolve(folder));

if (verb === 'against') {
  const sharp = need('sharp'), from = resolve(folder), own = !web, to = own ? join(tmpdir(), `morrow-web-${process.pid}`) : resolve(web); if (own) await take(to); let bad = 0;
  for (const m of MOMENTS) {
    const f = join(from, name(m) + '.png'); if (!existsSync(f)) { console.log(`MISSING ${name(m)}`); bad++; continue; }
    const [x, y] = await Promise.all([join(to, name(m) + '.png'), f].map((b) => sharp(b).resize(W, H, { fit: 'fill' }).removeAlpha().raw().toBuffer())), far = new Uint8Array(W * H); let n = 0, within = 0, most = 0;
    for (let k = 0, j = 0; k < W * H; k++, j += 3) if (Math.max(Math.abs(x[j] - y[j]), Math.abs(x[j + 1] - y[j + 1]), Math.abs(x[j + 2] - y[j + 2])) > 8) { far[k] = 255; n++; }
    for (let q = 2; q < H - 2; q++) for (let i = 2, k = q * W + 2; i < W - 2; i++, k++) if (far[k] && far[k - 1] && far[k + 1] && far[k - W] && far[k + W] && far[k - 2] && far[k + 2] && far[k - 2 * W] && far[k + 2 * W]) within++;
    const [u, v] = await Promise.all([x, y].map((b) => sharp(b, { raw: { width: W, height: H, channels: 3 } }).resize(197, 426).raw().toBuffer())); for (let j = 0; j < u.length; j++) most = Math.max(most, Math.abs(u[j] - v[j]));
    const off = (n / W / H) * 100, ok = off < 1 && within < 400; if (!ok) bad++;
    console.log(`${ok ? 'ok   ' : 'LOOK '} ${name(m).padEnd(30)} ${off.toFixed(3).padStart(7)} % off   ${String(within).padStart(6)} within an area   ${String(most).padStart(3)} at a sixth`);
    await sharp(far, { raw: { width: W, height: H, channels: 1 } }).png().toFile(join(from, 'off-' + name(m) + '.png'));
  }
  if (own) rmSync(to, { recursive: true }); console.log(bad ? `${bad} to look at; off-*.png in ${from} says where` : 'fine'); process.exitCode = bad ? 1 : 0;
}

if (verb === 'data') {
  const { build } = need('esbuild'), resources = join(app, 'Core', 'Sources', 'MorrowCore', 'Resources'), tests = join(app, 'Core', 'Tests', 'MorrowCoreTests'); for (const d of [resources, tests]) mkdirSync(d, { recursive: true });
  const out = await build({ stdin: { contents: `export { default as wind } from './wild/countries/wind/index.js'; export { default as heath } from './wild/countries/heath/index.js'; export { Paint } from './wild/kit/paint.js'; export { Wind, hash } from './wild/kit/wind.js'; export { random, wander, Spring } from './base/motion.js'; export { rough, hills } from './base/land.js'; export { Follow } from './base/follow.js'; export { blades } from './wild/kit/plants.js'; export * as THREE from 'three';`, resolveDir: looks }, bundle: true, format: 'esm', platform: 'node', write: false, logLevel: 'error' });
  const tmp = join(tmpdir(), `morrow-web-${process.pid}.mjs`); writeFileSync(tmp, out.outputFiles[0].text); const A = await import(pathToFileURL(tmp).href); rmSync(tmp); const { THREE } = A;
  // The two countries as data, as wild/tools/apart.mjs writes them, but only what the app reads.
  const SUN = [[-0.6, 0.6, 0.5], [-0.8, 0.2, -0.5], [0.2, 0.205, -0.96]];
  writeFileSync(join(resources, 'countries.json'), json([A.wind, A.heath].map((c) => ({ id: c.id, name: c.name, hours: [c.hours.day, c.hours.dusk, c.hours.night].map((h) => ({ colors: Object.fromEntries(Object.entries(h).filter(([, v]) => typeof v === 'string')), numbers: Object.fromEntries(Object.entries(h).filter(([, v]) => typeof v === 'number')) })), air: c.paint?.air ?? [16, 0.0125, 7], cloudy: c.paint?.clouds ?? 1, lamps: !!c.paint?.lamps, wind: c.wind, sun: c.sun ?? SUN, shade: c.shade ?? [-15, -4] }))));

  // Numbers. Countries are built for real, only without a graphics card.
  const N = {}, rand = A.random(7), places = [[0.3, 0.7], [-4.6, -3.2], [12.25, -31.5], [-77.1, 40.9], [3.5, -2.25]], sum = (l) => { let s = 0; for (let i = 0; i < l.length; i++) s += l[i] * ((i % 97) + 1); return s / l.length; };
  N.random = list(Array.from({ length: 12 }, () => rand())); N.hash = list(places.map(([x, z]) => A.hash(x, z))); N.wander = list(places.map(([x, z]) => A.wander(x, z))); N.rough = list(places.map(([x, z]) => A.rough(x, z))); N.hills = list(places.map(([x, z]) => A.hills(x, z, 3))); N.places = places;
  { const s = new A.Spring(1, 2, 0.4), t = new A.Spring(-1, 0.34, 1), a = []; for (let i = 0; i < 90; i++) { s.step(1 / 60, 3); t.step(1 / 60, 2); if (i % 30 === 29) a.push(s.x, t.x); } N.spring = list(a); }
  const countries = {}; for (const C of [A.wind, A.heath]) {
    const every = [], k = { rand: A.random(7), scene: new THREE.Scene(), paint: new A.Paint(C.hours, C.paint), wind: new A.Wind(C.wind), plants: [], before: [], blocks: [], state: {}, hour: 0, at: new THREE.Vector3(), each: (f) => every.push(f), cam: new THREE.PerspectiveCamera(46, 393 / 852, 0.12, 900) }, made = C.build(k), o = (countries[C.id] = {}), at = (x, z) => r(k.land.y(x, z));
    o.y = places.map(([x, z]) => at(x, z)); o.normal = list(places.flatMap(([x, z]) => k.land.normal(x, z).toArray())); o.slopes = r(sum(k.land.slopes()));
    const mesh = (m) => { const g = m.geometry, p = g.attributes.position; return { vertices: p.count, triangles: (g.index ? g.index.count : p.count) / 3, positions: r(sum(p.array)), normals: r(sum(g.attributes.normal.array)), colors: r(sum(g.attributes.color.array)), shades: r(sum(g.attributes.shade.array)) }; }, all = k.scene.children;
    o.land = mesh(all.find((m) => m.renderOrder === 3)); o.ridges = all.filter((m) => m.renderOrder === 4 && m.geometry.attributes.shade).map(mesh); o.worn = r(sum(k.tracks.d)); { const c = all.find((m) => m.renderOrder === 8).geometry.attributes; o.clouds = { count: c.iC.count, at: r(sum(c.iC.array)), ball: r(sum(c.iB.array)) }; }
    if (C.id === 'wind') {
      o.still = all.filter((m) => m.userData.cast === true).map(mesh); o.blocks = list(k.blocks.flatMap((b) => [b.x, b.z, b.r]));
      // Which squares are seen, and what grows there.
      const g = k.plants[0], cam = k.cam; cam.updateProjectionMatrix(); o.planted = [[2, 1.2, 4, 0.1, 0.4, -1], [-6, 2.5, 2, 9, -1, -9], [3, 1.4, -4, -4, 0.2, -3]].map((e) => { cam.position.set(e[0], e[1], e[2]); cam.lookAt(e[3], e[4], e[5]); cam.updateMatrixWorld(); g.update(cam); return { eye: e, fov: 46, aspect: 393 / 852, squares: g.key.split(';').length - 1, key: g.key, plants: g.lods.map((l) => l.g.instanceCount), sums: g.lods.map((l) => r(sum(l.a.array.slice(0, l.g.instanceCount * 4)))) }; });
      o.blades = g.lods.map((l) => ({ vertices: l.g.attributes.position.count, indices: list(l.g.index.array).slice(0, 15), positions: r(sum(l.g.attributes.position.array)), high: r(sum(l.g.attributes.high.array)) }));
      // The wind: ten seconds of it, with a gust.
      const w = k.wind, l = []; for (let i = 0; i < 600; i++) { if (i === 420) w.gust(-5, -3, 1, 0.3, 1.1); w.step(1 / 60); if (i % 120 === 119) l.push(...w.at(0.4, -1.2), ...w.at(6, -5)); } o.wind = list(l); o.windUniforms = { wind: list(w.uniforms.uWind.value), at: list(w.moved), gust: list(w.uniforms.uGust.value[0]), way: list(w.uniforms.uGustDir.value[0]).slice(0, 2) };
      const cam2 = { position: new THREE.Vector3(), lookAt(x, y, z) { this.to = [x, y, z]; }, updateMatrixWorld() {} }, f = new A.Follow(cam2, { near: 4, far: 6, fov: 46, pitch: 0.075, clear: 0.7, over: 0.8, slack: 0.3, lead: 0.2, rise: 0.45, drift: 0.14, hold: 6, low: -0.12, high: 0.8 }), c = []; for (let i = 0; i < 900; i++) { const t = i / 60; f.step(1 / 60, { x: 0.4 + 0.5 * t, y: k.land.y(0.4 + 0.5 * t, -1.2) + 0.4, z: -1.2 - 0.3 * t, speed: 0.58, heading: 2.11 }, k.land, { near: 4.6, side: -0.08, instant: i === 0 }); if (i % 300 === 299) c.push(...cam2.position.toArray(), ...cam2.to); } o.follow = list(c);
    } else { const c = made.crust; o.crust = places.flatMap(([x, z]) => { const q = c.at(x, z); return [r(q.d), r(q.id)]; }); o.near = list(c.near(0.3, -0.9).slice(0, 4).flat()); o.map = r(sum(c.map.image.data)); o.points = r(sum(c.points.image.data)); }
  }
  // Colors of the hours, mixed in light.
  for (const C of [A.wind, A.heath]) { const p = new A.Paint(C.hours, C.paint); p.at(0.3); countries[C.id].colors = Object.fromEntries(Object.entries(p.hours.u).map(([n, u]) => [n, typeof u.value === 'number' ? r(u.value) : list(u.value.toArray())])); }
  Object.assign(N, countries);

  // The moments: what a creature that isn't there has done to camera, wind and grass.
  const M = []; await moments(async (n, p, [c, , hour, seconds]) => {
    const m = await p.evaluate(() => {
      const { k, pet, see } = look, U = k.paint.uniforms, v = (q) => q.toArray(), cam = k.cam, e = cam.matrixWorld.elements, sun = v(U.uToSun.value), V = k.at.constructor, center = (M) => { const c = new V(0, 0, 0).applyMatrix4(M.clone().invert()); return [0, 1, 2].map((i) => c.toArray()[i] + sun[i] * 0.25); }, ball = k.scene.children.find((o) => o.userData.cast === 'live' && o.geometry?.type === 'BufferGeometry' && o.position.equals(k.ball)), pressed = [], d = k.tracks.d; for (let i = 0; i < d.length; i += 4) if (d[i]) pressed.push(i / 4, d[i]);
      const S = window.STONES;
      return { eye: v(cam.position), right: [e[0], e[1], e[2]], up: [e[4], e[5], e[6]], back: [e[8], e[9], e[10]], fov: cam.fov, aspect: cam.aspect, air: U.uAir.value.x, seen: v(U.uSeen.value), fearing: U.uFearing.value, push: k.wind.uniforms.uPush.value.map(v), ball: v(ball.position), turn: v(ball.quaternion), radius: ball.geometry.boundingSphere?.radius ?? (ball.geometry.computeBoundingSphere(), ball.geometry.boundingSphere.radius), shade: { at: center(U.uShadeM.value), half: U.uShadeR.value.y }, own: { at: center(U.uOwnM.value), half: U.uOwnR.value.y }, lamps: U.uLamp.value.map(v), lampColors: U.uLampC.value.map(v), pressed, warm: S ? S.uStone.value.map((q) => q.w) : [], waves: S ? S.uWave.value.map(v) : [], calm: S ? v(S.uCalm.value) : [], follow: see.o, size: pet.size, shadeMatrix: v(U.uShadeM.value), ownMatrix: v(U.uOwnM.value), sun, wind: v(k.wind.uniforms.uWind.value), windAt: v(k.wind.moved), drift: v(U.uDrift.value), time: U.uTime.value, planted: k.plants.map((q) => q.lods.map((l) => l.g.instanceCount))[0] ?? [] };
    }), deep = (o) => (typeof o === 'number' ? r(o) : Array.isArray(o) ? o.map(deep) : o && typeof o === 'object' ? Object.fromEntries(Object.entries(o).map(([a, b]) => [a, deep(b)])) : o);
    const { follow, size, shadeMatrix, ownMatrix, sun, wind, windAt, drift, time, planted, ...state } = deep(m); void follow; void size;
    M.push({ name: n, country: c, hour, seconds, ...state }); (N.moments ??= {})[n] = { shadeMatrix, ownMatrix, sun, wind, windAt, drift, time, planted }; console.log(n, 'near', JSON.stringify(follow), 'size', size);
  });
  writeFileSync(join(resources, 'moments.json'), json(M)); writeFileSync(join(tests, 'numbers.json'), json(N)); console.log('written: countries.json, moments.json, numbers.json');
}
