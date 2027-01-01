// node app/Beasts/tools/web.mjs <folder of the web version> [check]
//   What the tests of app/Beasts compare with, taken from the web version (branch `looks`, which is only read).
//   Copies what that has written itself (steps.json, numbers.json, founding.json, creatures.json) and adds what isn't in there:
//     more.json     ties         two checksums of each mesh, with ties settled (see TIES)
//                   acts         eight bodies of different ages through every feeling and everything one can do: what is asked, bones, face, paint, puffs
//                   company      two and three together, in everything they do with each other
//                   life         a pet's own wishes, for a minute
//                   eggs         how an egg rocks
//     shading.json  pixels of skin and eyes out of the real shaders, on this computer's graphics card. Needs Chrome or Edge
//   With `check` nothing is written: it says whether anything would change.
import { existsSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const [where, verb] = process.argv.slice(2), here = dirname(dirname(fileURLToPath(import.meta.url)));
if (!where) { console.log(readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(0, 11).join('\n')); process.exit(2); }
const looks = resolve(where), need = createRequire(join(looks, 'package.json')), { build } = need('esbuild'), resources = join(here, 'Sources', 'MorrowBeasts', 'Resources'), tests = join(here, 'Tests', 'MorrowBeastsTests', 'Numbers');

/** Where two things are equally near, the web version lets the sixteenth digit decide, which is another one on every system: a place outside of a
 *  bend in the spine is as far from one piece of it as from the next, and in the middle of a body a left leg holds it as much as a right one.
 *  The app lets the first win, unless the other is nearer by more than a billionth. Here the web version is told the same, and nothing else. */
const TIES = [
  ['if (d < b) { b = d; u = (a + t + r0) / all;', 'if (d < b - 1e-9) { b = d; u = (a + t + r0) / all;'],
  ['.filter((q) => q[1] > 0.01).sort((p, q) => q[1] - p[1])', '.filter((q) => q[1] > 0.01).sort((p, q) => Math.round(q[1] * 1e9) - Math.round(p[1] * 1e9))'],
  ['w.sort((a, b) => b[1] - a[1]);', 'w.sort((a, b) => Math.round(b[1] * 1e9) - Math.round(a[1] * 1e9));'],
  ['if (d < b) { b = d; k = i; }', 'if (d < b - 1e-9) { b = d; k = i; }'],
];
const settled = { name: 'ties', setup(b) { b.onLoad({ filter: /maker[\\/]form\.js$/ }, (a) => { let s = readFileSync(a.path, 'utf8'); for (const [from, to] of TIES) { if (s.split(from).length !== 2) throw Error('form.js has changed: ' + from); s = s.replace(from, to); } return { contents: s, loader: 'js' }; }); } };
const ALL = `export { build } from './wild/maker/form.js'; export { plan, V } from './wild/maker/plan.js'; export { grown } from './wild/maker/grow.js'; export { by, EVERYBODY } from './wild/creatures/everybody.js'; export { Creature, being } from './wild/maker/creature.js'; export { Paint } from './wild/kit/paint.js'; export { Company } from './wild/kit/company.js'; export { Life } from './base/life.js'; export { FEELINGS } from './wild/maker/feel.js'; export { skin, Eyes } from './wild/maker/skin.js'; export { default as wind } from './wild/countries/wind/index.js'; export * as motion from './base/motion.js'; export * as THREE from 'three';`;
const bundle = async (contents, plugins, more = {}) => (await build({ stdin: { contents, resolveDir: looks }, plugins, bundle: true, format: 'esm', platform: 'node', write: false, logLevel: 'error', ...more })).outputFiles[0].text;
async function load(plugins) { const tmp = join(tmpdir(), `beasts-web-${process.pid}-${plugins.length}.mjs`); writeFileSync(tmp, await bundle(ALL, plugins)); try { return await import(pathToFileURL(tmp).href); } finally { rmSync(tmp); } }
const was = await load([]), A = await load([settled]), { random } = A.motion;
const r = (v) => (typeof v === 'number' ? Math.round(v * 1e5) / 1e5 || 0 : v), list = (l) => Array.from(l, r), sum = (l) => { let s = 0; for (let i = 0; i < l.length; i++) s += l[i] * ((i % 97) + 1); return l.length ? r(s / l.length) : 0; };
const json = (o) => JSON.stringify(o, null, 1).replace(/\[\s+(-?[\d.e+-]+(?:,\s+-?[\d.e+-]+)*)\s+\]/g, (_, l) => `[${l.replace(/\s+/g, ' ')}]`) + '\n';

const steps = readFileSync(join(looks, 'wild', 'data', 'steps.json'), 'utf8'), bodies = JSON.parse(steps).bodies, more = { ties: {}, acts: {}, company: {}, life: {}, eggs: {} };
const dataOf = (n) => bodies[n + ', grown']?.data ?? A.by(n), both = ['pip', 'eddy', 'tatter', 'casement', 'cobble', 'far descendant'].flatMap((n) => [[n + ', grown', dataOf(n), undefined], [n + ', newborn', dataOf(n), 0]]);

// ---- Meshes with ties settled, and proof that nothing but ties has changed ----
{ let corners = 0, other = 0, far = 0, places = 0; for (const [name, data, age] of both) {
  const make = (M) => { const G = M.grown(data, age), P = Object.assign(M.plan(G.data, G.life), { detail: 1 }); return M.build(P).solid; }, a = make(was), b = make(A); corners += a.n;
  for (let i = 0; i < a.n; i++) {
    for (let k = 0; k < 3; k++) places = Math.max(places, Math.abs(a.d.position[i * 3 + k] - b.d.position[i * 3 + k])); const u = Math.abs(a.d.how[i * 4 + 1] - b.d.how[i * 4 + 1]); far = Math.max(far, u);
    const hold = (g) => { const o = {}; for (let k = 0; k < 4; k++) o[g.d.skinIndex[i * 4 + k]] = (o[g.d.skinIndex[i * 4 + k]] ?? 0) + g.d.skinWeight[i * 4 + k]; return o; }, x = hold(a), y = hold(b); if (u > 1e-9 || Object.keys(y).some((k) => Math.abs((x[k] ?? 0) - y[k]) > 1e-6)) other++;
  }
  more.ties[name] = { how: sum(b.d.how), skinIndex: sum(b.d.skinIndex), skinWeight: sum(b.d.skinWeight) };
} console.log(`ties: ${other} of ${corners} corners are marked or held by another of two that are equal. No place has moved (${places}); round the body at most ${far.toFixed(3)}`); }

// ---- Every feeling and every act ----
const c8 = '#888888', hour = { sky: c8, low: c8, far: c8, cloud: c8, cloud2: c8, disc: c8, ground: c8, ground2: c8, veil: c8, dim: 0, moon: 0 }, paint = new A.Paint({ day: hour, dusk: hour, night: hour }), bumpy = { y: (x, z) => 0.1 * Math.sin(x) * Math.cos(z), normal: (x, z, o) => o.set(0, 1, 0), hit: () => null };
const eye = new A.THREE.Vector3(2, 1.5, 6), nose = new A.THREE.Vector3(0.4, 0.05, 0.6);
/** Sums of everything one can see of it. */
function look(C, asked) {
  const R = C.a, u = C.skin.uniforms, n = C.puffs.l.length, o = asked && { asked: sum([...Object.keys(R.v).map((k) => asked.pose[k] ?? (k === 'look' ? 1 : 0)), asked.pose.up ?? 0]), rest: [asked.breath, asked.tremble, asked.slow].map(r) };
  return { ...o, bones: sum(R.bones.flatMap((b) => [...b.matrixWorld.elements])), head: [R.head.x, R.head.y, R.head.z].map(r), mid: [R.mid.x, R.mid.y, R.mid.z].map(r), paint: [u.uFade, u.uGreen, u.uCold, u.uSneeze, u.uRibs, u.uTorn].map((q) => r(q.value)).concat([r(u.uSore.value.x), u.uSore.value.y, r(u.uSnowOn.value)]), wound: sum(u.uWound.value.elements), mouth: list(u.uMouth.value.toArray()), eyes: C.eyes ? [C.eyes.lid, C.eyes.gaze, ...C.eyes.m].map((a) => sum(a.array)) : null, puffs: [n, sum(C.puffs.at.array.slice(0, n * 4))], hair: C.hair ? [sum(C.hair.p), sum(C.hair.pos.array), sum(C.hair.nor.array)] : null, webs: C.webs.length ? [sum(C.webs.flatMap((w) => [...w.pos.array])), sum(C.webs.flatMap((w) => [...w.nor.array]))] : null };
}
const WHO = [['pip', undefined], ['eddy', undefined], ['umber', undefined], ['shingle', undefined], ['hark', undefined], ['cobble', 0], ['casement', 116], ['far descendant', 4]];
const ACTS = { ...Object.fromEntries([...Object.keys(A.FEELINGS), 'curious', 'flatten'].map((f) => [f, { feel: { [f]: 1 } }])), ...Object.fromEntries(['watch', 'greet', 'play', 'catch', 'mind', 'bow', 'gust', 'shake', 'stretch', 'nap'].map((d) => ['to ' + d, { doing: d }])), ...Object.fromEntries(['drink', 'graze', 'nuzzle', 'sniff'].map((d) => ['to ' + d, { doing: d, nose }])),
  'half hurt and hungry': { feel: { limping: 0.5, hunger: 0.7, tiredness: 0.6 } }, 'trusting, asleep': { doing: 'nap', feel: { trusting: 1 } }, touched: { poke: true }, 'on its way, and hurt': { go: [1.5, 2, { speed: 1 }], feel: { limping: 1 } }, 'round a stone': { go: [0.8, 3, { speed: 1.2, face: 1 }], blocks: [{ x: 0.4, z: 1.6, r: 0.3 }] }, 'in deep water': { go: [1.5, 2, { speed: 1 }], water: 1.2 } };
for (const [who, age] of WHO) for (const act in ACTS) {
  const o = ACTS[act], land = o.water ? { ...bumpy, water: () => o.water } : bumpy, C = new A.Creature(dataOf(who), { paint, land, rand: random(7), age }), R = C.a, step = R.step.bind(R); let asked; R.step = (dt, t, x) => { asked = x; step(dt, t, x); }; R.put(0.2, 0.1, 0.6); if (o.go) R.go(...o.go); const at = ((more.acts[`${who}, ${age ?? 'grown'}`] ??= {})[act] = []);
  for (let i = 0; i < 180; i++) { if (o.poke && i === 30) C.poke(); const t = i / 60; C.step(1 / 60, t, { doing: o.doing ?? null, age: t, left: 9, feel: o.feel ?? {}, see: eye, nose: o.nose ?? null, wind: [0.3, 0.1], blocks: o.blocks ?? [] }); if (i === 69 || i === 179) at.push(look(C, asked)); }
}

// ---- Company, a pet's own wishes, eggs ----
for (const [name, who, wish] of [['play', ['pip', 'cobble'], 'play'], ['look', ['pip', 'umber'], 'look'], ['rest', ['pip', 'umber'], 'rest'], ['rest, both large', ['umber', 'hark'], 'rest'], ['sulk', ['eddy', 'pip'], 'sulk'], ['three', ['pip', 'hollin', 'umber'], null], ['parent and child', ['umber', ['pip', 2]], null], ['tall parent and two', ['lull', ['whisk', 1], ['pip', 1]], null], ['parent and egg', ['hark', ['pip', 'egg']], null], ['one of them is ill', ['pip', 'umber'], 'apart']]) {
  const rand = random(11), all = who.map((w) => { const [id, age] = [].concat(w); return A.being(dataOf(id), { age, paint, land: bumpy, rand: random(7) }); }); all.forEach((c, i) => c.a.put(i * 1.2 - 0.6, 0.4 * i, 0.3 * i)); const T = new A.Company({ rand }, all, { home: [0, 0], free: () => true, sees: () => true }), log = [];
  for (let i = 0; i < 1800; i++) { const t = i / 60, is = T.step(1 / 60, t, { wish: wish === 'apart' ? null : wish, apart: wish === 'apart', yaw: 0.2, eye }); all.forEach((c, k) => c.step(1 / 60, t, { doing: is[k].doing, age: is[k].age, left: 9, feel: is[k].feel, see: is[k].see, nose: is[k].nose, wind: [0.1, 0], blocks: [] })); if (i % 300 === 299) log.push({ mode: T.mode, doing: is.map((o) => o.doing), at: all.flatMap((c) => [r(c.a.pos.x), r(c.a.pos.z), r(c.a.heading)]), age: is.map((o) => r(o.age)), room: [r(T.more), r(T.breadth)], see: is.flatMap((o) => (o.see ? [r(o.see.x), r(o.see.y), r(o.see.z)] : [])) }); }
  more.company[name] = { who, wish, log };
}
{ const log = [], animal = { goal: null, go(x, z) { this.goal = { x, z }; this.left = 1; }, stop() { this.goal = null; } }, rand = random(5), life = new A.Life(rand, animal, { watch: { time: [2, 4], weigh: () => 1 }, drink: { at: () => ({ x: 1, z: 1 }), time: [3, 5], weigh: (l) => 3 * l.need.thirst ** 2, eases: { thirst: 1 } }, nap: { time: [5, 9], weigh: (l) => 5 * l.need.sleep ** 2, eases: { sleep: 1 } }, hide: { time: [3, 4], weigh: () => 0 } }, 'watch'); life.on((v, how) => log.push(`${v} ${how}`));
  for (let i = 0; i < 7200; i++) { if (animal.goal && (animal.left -= 1 / 60) < 0) animal.goal = null; life.step(1 / 60, { afraid: i > 3000 && i < 3400, hide: 'hide' }); } more.life = { log, need: list(Object.values(life.need)), fear: r(life.fear), joy: r(life.joy) }; }
for (const [who, age] of [['pip', 'egg'], ['umber', 'ripe']]) { const E = A.being(dataOf(who), { age, paint, land: bumpy, rand: random(7) }); E.a.put(0.3, 0.2, 0.5); const at = []; for (let i = 0; i < 360; i++) { if (i === 200) E.poke(); E.step(1 / 60, i / 60, {}); if (i % 90 === 89) { const m = E.mesh; m.updateMatrix(); at.push({ at: [m.position.x, m.position.y, m.position.z].map(r), turned: [m.rotation.x, m.rotation.y, m.rotation.z].map(r), large: r(m.scale.x) }); } } const u = E.mesh.material.uniforms, g = E.mesh.geometry; more.eggs[who] = { age, high: r(E.h), crack: r(E.crack.value), lit: list(u.uO.value.toArray()), dim: list(u.uO2.value.toArray()), seed: r(u.uSeed.value), much: r(u.uMuch.value), corners: g.attributes.position.count, triangles: g.index.count / 3, position: sum(g.attributes.position.array), normal: sum(g.attributes.normal.array), steps: at }; }

// ---- Pixels ----
/** Runs in the browser: the shaders of skin and eyes with everything a triangle would hand them given from outside, one pixel at a time. */
const PAGE = ALL.replaceAll('export ', 'import ') + `
window.shade = (bodies, who, hours) => {
  const R = new THREE.WebGLRenderer(), T = new THREE.WebGLRenderTarget(1, 1, { type: THREE.FloatType, magFilter: THREE.NearestFilter, minFilter: THREE.NearestFilter }), cam = new THREE.Camera(), S = new THREE.Scene(), quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); quad.frustumCulled = false; S.add(quad); const out = new Float32Array(4), paint = new Paint(hours, { air: [1e9, 0, 7] }), rand = motion.random(21), round = (v) => Math.round(v * 1e5) / 1e5 || 0;
  const V3 = (l) => ({ value: new THREE.Vector3(...l) }), V4 = (l) => ({ value: new THREE.Vector4(...l) }), draw = (m) => { quad.material = m; R.setRenderTarget(T); R.render(S, cam); R.readRenderTargetPixels(T, 0, 0, 1, 1, out); if (R.getContext().getError()) throw Error('the graphics card'); return [...out].map(round); };
  const put = (s, from, to) => { if (s.split(from).length !== 2) throw Error('skin.js has changed: ' + from); return s.replace(from, to); }, flat = 'void main() { gl_Position = vec4(position.xy, 0., 1.); }', res = [];
  const noise = new THREE.ShaderMaterial({ uniforms: { ...paint.uniforms, uAt: { value: new THREE.Vector2() } }, vertexShader: flat, fragmentShader: paint.frag + ' uniform vec2 uAt; void main() { gl_FragColor = vec4(cN(uAt), 0., 0., 1.); }' }), cN = (x, y) => { noise.uniforms.uAt.value.set(x, y); return draw(noise)[0]; };
  for (const [name, data, age] of who.map((w) => [w[0], bodies[w[0]], w[1]])) {
    const G = grown(data, age), P = Object.assign(plan(G.data, G.life), { detail: 1 }), g = build(P).solid, d = g.d, m = skin(paint, P), o = { who: name, age: age ?? null, points: [], eyes: [] }; res.push(o);
    let f = put(m.fragmentShader, 'varying vec3 vP, vN, vA, vB, vA2, vB2, vRest; varying vec4 vHow, vMore;', 'uniform vec3 vP, vN, vA, vB, vA2, vB2, vRest; uniform vec4 vHow, vMore; uniform float uT, uWhat;'); f = put(f, 'float t = tone(vP, n, .08);', 'if (uWhat < .5) { gl_FragColor = vec4(a, k); return; } if (uWhat < 1.5) { gl_FragColor = vec4(b, k); return; } float t = uT;'); f = put(f, 'vec4 o = done(away(c, vP));', 'vec4 o = vec4(c, 1.);');
    const mat = new THREE.ShaderMaterial({ vertexShader: flat, fragmentShader: f, side: THREE.DoubleSide, uniforms: { ...m.uniforms, vP: V3([0, 0, 0]), vN: V3([0, 1, 0]), vA: V3([0, 0, 0]), vB: V3([0, 0, 0]), vA2: V3([0, 0, 0]), vB2: V3([0, 0, 0]), vRest: V3([0, 0, 0]), vHow: V4([0, 0, 0, 0]), vMore: V4([0, 0, 0, 0]), uT: { value: 0 }, uWhat: { value: 0 } } }), u = mat.uniforms, tri = (k, i) => d[k].slice(i * 3, i * 3 + 3), face = [...Array(g.n).keys()].filter((i) => d.more[i * 4 + 2] > 0.9 && (d.position[i * 3 + 2] - P.headC.z) / P.headR > 0.35), lips = face.filter((i) => Math.hypot(d.position[i * 3] - u.uMouthAt.value.x, d.position[i * 3 + 1] - u.uMouthAt.value.y, d.position[i * 3 + 2] - u.uMouthAt.value.z) < u.uMouthR.value * 1.3), legs = [...Array(g.n).keys()].filter((i) => d.more[i * 4 + 3] >= 3);
    const wound = new THREE.Matrix4().makeScale(1 / P.R, 1 / P.R, 1 / P.R).multiply(new THREE.Matrix4().makeTranslation(-P.rest.p[2].x, -P.rest.p[2].y, -P.rest.p[2].z)); u.uWound.value.copy(wound);
    for (const [feel, now] of Object.entries({ well: {}, singing: { open: 0.9, smile: 1 }, hungry: { ribs: 1, open: 0.4, smile: -0.6 }, sick: { green: 1, fade: 0.4, smile: -1 }, cold: { cold: 1, sneeze: 1 }, hurt: { torn: 1, sore: 1 } })) for (let n = 0; n < 16; n++) {
      const from = n < 5 && lips.length ? lips : n < 9 && face.length ? face : n < 11 && legs.length ? legs : null, i = from ? from[Math.floor(rand() * from.length)] : Math.floor(rand() * g.n), t = n % 2, h = (n >> 1) % 2, white = n % 5 === 4 ? 0.8 : 0, p = tri('position', i); paint.at(h);
      u.uFade.value = now.fade ?? 0; u.uGreen.value = now.green ?? 0; u.uCold.value = now.cold ?? 0; u.uSneeze.value = now.sneeze ?? 0; u.uRibs.value = now.ribs ?? 0; u.uTorn.value = now.torn ?? 0; u.uSore.value.set(now.sore ?? 0, P.legs.length ? 1 : -1); u.uSnowOn.value = 1; u.uMouth.value.y = now.open ?? 0; u.uMouth.value.z = now.smile ?? 0.25; u.uWhite.value = white;
      u.vP.value.set(...p); u.vRest.value.set(...p); u.vN.value.set(...tri('normal', i)); u.vA.value.set(...tri('color', i)); u.vB.value.set(...tri('shade', i)); u.vA2.value.set(...tri('color2', i)); u.vB2.value.set(...tri('shade2', i)); u.vHow.value.set(...d.how.slice(i * 4, i * 4 + 4)); u.vMore.value.set(...d.more.slice(i * 4, i * 4 + 4)); u.uT.value = t;
      const frost = cN(p[0] * 9 + p[1] * 7, p[2] * 9 + p[1] * 7), snow = cN(p[0] * 5, p[2] * 5), one = (w) => { u.uWhat.value = w; return draw(mat); }; const a = one(0), b = one(1), c = one(2); o.points.push({ feel, corner: i, t, night: h, white, noise: [frost, snow], lit: a.slice(0, 3), dim: b.slice(0, 3), marked: a[3], color: c.slice(0, 3) });
    }
    if (!P.eyes.length) continue; const E = new Eyes(paint, P); let e = put(E.mesh.material.fragmentShader, 'varying vec3 vP, vN, vS, vS2; varying vec2 q, vK; varying vec4 vL, vG, vI, vW;', 'uniform vec3 vP, vN, vS, vS2; uniform vec2 q, vK; uniform vec4 vL, vG, vI, vW; uniform float uT;'); e = put(e, 'float t = tone(vP, n, .08), up', 'float t = uT, up'); e = put(e, 'gl_FragColor = done(away(k, vP));', 'gl_FragColor = vec4(k, 1.);');
    const em = new THREE.ShaderMaterial({ vertexShader: flat, fragmentShader: e, uniforms: { ...E.mesh.material.uniforms, vP: V3([0, 0, 0]), vN: V3([0, 1, 0]), vS: V3([0, 0, 0]), vS2: V3([0, 0, 0]), q: { value: new THREE.Vector2() }, vK: { value: new THREE.Vector2() }, vL: V4([0, 0, 0, 0]), vG: V4([0, 0, 0, 0]), vI: V4([0, 0, 0, 0]), vW: V4([0, 0, 0, 0]), uT: { value: 0 } } }), v = em.uniforms;
    for (let n = 0; n < 30; n++) { const i = n % P.eyes.length, rr = Math.sqrt(rand()), a = rand() * 6.283, q = [round(rr * Math.sin(a)), round(rr * Math.cos(a))], lid = [round(n % 7 ? 1 - 0.5 * rand() : 0.1), round(rand() * 0.6 - 0.3), round(n % 3 ? 0 : rand()), round(n % 4 ? 0 : rand())], gaze = [round(rand() - 0.5), round(rand() * 0.6 - 0.3), round(0.72 + 0.36 * rand())], t = n % 2, h = (n >> 1) % 2, fade = n % 5 ? 0 : 0.5; paint.at(h); const g3 = (b, s) => [...b.array.slice(i * s, i * s + s)];
      v.q.value.set(...q); v.vL.value.set(...lid); v.vG.value.set(...gaze, 0); v.vI.value.set(...g3(E.iris, 4)); v.vW.value.set(...g3(E.white, 4)); v.vS.value.set(...g3(E.skin, 3)); v.vS2.value.set(...g3(E.skin2, 3)); v.vK.value.set(...g3(E.kind, 2)); v.uFade.value = fade; v.uT.value = t; o.eyes.push({ eye: i, q, lid, gaze, t, night: h, fade, color: draw(em).slice(0, 3) }); }
  }
  const at = (h) => { paint.at(h); const u = paint.uniforms; return { dim: round(u.c_dim.value), veil: u.c_veil.value.toArray().map(round) }; }; return { hours: [at(0), at(1)], bodies: res };
};`;
async function pixels() {
  const { launch } = await import(pathToFileURL(join(looks, 'tools', 'browser.mjs')).href), code = await bundle(PAGE, [settled], { platform: 'browser', format: 'esm' }), b = await launch();
  try {
    const p = await b.newPage(), wrong = []; p.on('pageerror', (e) => wrong.push(String(e.message ?? e))); p.on('console', (m) => { if (m.type() === 'error') wrong.push(m.text().slice(0, 600)); }); await p.setContent('<!doctype html><body></body>'); await p.addScriptTag({ content: code, type: 'module' }); await p.waitForFunction(() => window.shade, { timeout: 30000 });
    const who = [['pip'], ['cobble'], ['umber'], ['hark'], ['eddy'], ['tatter'], ['casement'], ['winkle'], ['far descendant'], ['pip', 0]], h = A.wind.hours, o = await p.evaluate((d, w, h) => window.shade(d, w, h), Object.fromEntries(who.map(([w]) => [w, dataOf(w)])), who, { day: h.day, dusk: h.dusk, night: h.night }); if (wrong.length) throw Error(wrong.join('\n')); return o;
  } finally { await b.close(); }
}
const shading = await pixels(); { const all = shading.bodies.flatMap((b) => b.points); console.log(`pixels: ${all.length} of skin, ${all.filter((p) => p.marked > 0.5).length} of them marked, and ${shading.bodies.flatMap((b) => b.eyes).length} of eyes`); }

let changed = 0; const put = (file, text) => { const before = existsSync(file) ? readFileSync(file, 'utf8').replace(/\r\n/g, '\n') : ''; if (before === text.replace(/\r\n/g, '\n')) return; changed++; console.log((verb === 'check' ? 'OTHER: ' : 'written: ') + file); if (verb !== 'check') writeFileSync(file, text); };
for (const f of ['steps.json', 'numbers.json', 'founding.json']) put(join(tests, f), readFileSync(join(looks, 'wild', 'data', f), 'utf8')); put(join(resources, 'creatures.json'), readFileSync(join(looks, 'wild', 'data', 'creatures.json'), 'utf8')); put(join(tests, 'more.json'), json(more)); put(join(tests, 'shading.json'), json(shading));
if (/NaN|null, null, null|Infinity/.test(json(more.acts))) throw Error('a number that is none');
if (verb === 'check') { console.log(changed ? 'something has changed' : 'the same numbers as before'); process.exit(changed ? 1 : 0); }
