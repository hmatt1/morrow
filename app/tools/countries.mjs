// The countries after Wind country and the heath's ground: what the app takes from the web version, and how the two are compared. It only reads there.
//
//   node app/tools/countries.mjs data <looks> [id ...]               for each country-<id>.json, moments-<id>.json, numbers-<id>.json for the tests, and
//                                                                    its moments as pictures into app/tools/moments
//   node app/tools/countries.mjs against <looks> <folder> [id ...]   pictures from the app (the artifact of ios.yml) against those
//   node app/tools/countries.mjs cards <looks> <folder> [id ...]     the same moments from this computer's other graphics card, into that folder, against
//                                                                    those: how far two that are both right may differ. LIMITS come from that
//
// A moment here has everything but the creature, which is being translated by itself. What has come about by chance and by what the creature did
// (where each light is, how far each flower is open) is written down, and the app draws just that. All that follows from time it works out itself.
//
// To add a country: a line in COUNTRIES, and in `state` and `numbers` what only it has.
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { against } from './same.mjs';

/** act: what calls it up, in ontology/samples/countries.jsonld. aloud: what VoiceOver says for its word. moments: who the camera looks at, hour, seconds, more,
 *  as in golden.mjs, and what is called up first, in the page. limits: most % beyond an edge, places, color. says: its lines by the web version's verbs, where those there say something the app has no verb
 *  for, or something that is only true now and then. */
const COUNTRIES = {
  marsh: { act: 'Action_CallTheLights', aloud: 'Wake the lights in the flowers', moments: [['lull', 0.5, 6], ['eddy', 1, 6], ['lull', 0, 6]], limits: [0.15, 1, 1] },
  heath: { act: 'Action_WarmAStone', aloud: 'Send warmth through the ground', moments: [['trestle', 1, 6], ['whisk', 0, 6], ['pip', 0.5, 6], ['umber', 1, 6, 'mood=afraid'], ['pip', 1, 2, '', 'look.W.happen()']], limits: [0.15, 1, 1] },
  canyon: { act: 'Action_WakeTheEcho', aloud: 'Call into the canyon', moments: [['hark', 0, 6], ['pip', 0.5, 6], ['hollin', 1, 6], ['pip', 0.5, 9, 'mood=afraid'], ['pip', 0, 3, '', 'look.W.happen()']], limits: [0.15, 1, 1] },
  high: { act: 'Action_CallTheCloud', aloud: 'Let the cloud come up', moments: [['dander', 0, 6], ['choir', 0.5, 6], ['pip', 1, 6], ['pip', 0.5, 9, 'mood=afraid'], ['pip', 0, 9, '', 'look.W.happen()']], limits: [0.5, 6, 1] },
  bones: { act: 'Action_CallTheRain', aloud: 'Let it rain', moments: [['vesper', 1, 6], ['eddy', 0, 6], ['pip', 0.5, 6], ['pip', 1, 9, 'mood=afraid'], ['pip', 0, 5, '', 'look.W.happen()'], ['pip', 1, 14, '', 'look.W.happen()']], limits: [0.15, 1, 1] },
};
/** What the web version's creatures do, by the names of the ontology. What isn't here the ontology doesn't know. */
const DOING = { watch: [''], roam: ['Action_Wander'], wade: ['Action_Wander'], sniff: ['Action_Investigate'], graze: ['Action_Eat'], drink: ['Action_Paddle'], nap: ['Action_Sleep'], bask: ['Action_Bask'], play: ['Action_Hop'], greet: ['Action_RunToMeet', 'Action_ComeWhenCalled'], chase: ['Action_PlayCatch'], call: ['Action_CallOut'], heard: ['Happening_ThirdVoice'], edge: ['PlaceKind_MeadowEdge'], meet: ['Action_GreetTheGiant'], rain: ['Action_BatheInRain'], afraid: ['Action_Hide', 'WarningSign_Cowering'] };

const [verb, where, ...rest] = process.argv.slice(2), app = dirname(dirname(fileURLToPath(import.meta.url))), kept = join(app, 'tools', 'moments'), resources = join(app, 'Core', 'Sources', 'MorrowCore', 'Resources'), tests = join(app, 'Core', 'Tests', 'MorrowCoreTests', 'Numbers');
const folder = verb === 'data' ? null : rest.shift(), ids = rest.length ? rest : Object.keys(COUNTRIES);
if (!['data', 'against', 'cards'].includes(verb) || !where || (verb !== 'data' && !folder) || ids.some((i) => !COUNTRIES[i])) { console.log(readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(0, 13).join('\n')); process.exit(2); }
const looks = resolve(where), need = createRequire(join(looks, 'package.json')), name = (id, [w, h, s, more]) => `${id}-${w}-${h}-${s}${more ? '-' + more.replace(/[=,]/g, '_') : ''}`;
const r = (v) => Number(Number(v).toPrecision(9)), list = (l) => Array.from(l, r), deep = (o) => (typeof o === 'number' ? r(o) : Array.isArray(o) ? o.map(deep) : o && typeof o === 'object' ? Object.fromEntries(Object.entries(o).map(([a, b]) => [a, deep(b)])) : o);
const json = (o) => JSON.stringify(o, null, 1).replace(/\[\s+(-?[\d.e+-]+(?:,\s+-?[\d.e+-]+)*)\s+\]/g, (_, l) => `[${l.replace(/\s+/g, ' ')}]`) + '\n';

/** Opens the web version at each moment without its creature, and gives the page to f. */
async function moments(id, weak, f) {
  const { launch } = await import(pathToFileURL(join(looks, 'tools', 'browser.mjs')).href), b = await launch({ weak });
  try {
    for (const m of COUNTRIES[id].moments) {
      const [who, hour, seconds, more, first] = m, p = await b.newPage(); p.on('pageerror', (e) => { throw e; }); await p.setViewport({ width: 393, height: 852, deviceScaleFactor: 3 });
      await p.goto(pathToFileURL(join(looks, 'wild', 'world.html')).href + `?still&country=${id}&who=${who}&hour=${hour}&safe=59,0,34,0${more ? '&' + more : ''}`); await p.waitForFunction(() => document.documentElement.dataset.ready === '1', { timeout: 60000 });
      // Chance from a sine is another one on every graphics card: two of them differ by 5 % in the cloud. So it comes from whole numbers here, as in the app.
      await p.evaluate(() => look.k.scene.traverse((o) => { const s = o.material?.fragmentShader, t = s?.replace('fract(sin(dot(c, vec2(41.3, 289.1))) * vec4(43758.5, 22578.1, 19642.3, 34717.7))', 'vec4(cH(c), cH(c + 17.), cH(c + 31.), cH(c + 47.))'); if (t !== s) { o.material.fragmentShader = t; o.material.needsUpdate = true; } }));
      if (first) await p.evaluate(first);
      // Nothing is left out because three.js takes it for outside of the picture: it goes by the shape before a shader opens or moves it, so a flower at
      // the edge was missing that is half in it.
      await p.evaluate((s) => { look.k.scene.traverse((o) => { o.frustumCulled = false; }); look.pet.group.visible = false; if (look.k.echo) look.k.echo.c.group.visible = false; for (const m of look.pet.meshes ?? []) m.visible = false; const h = look.state.hour; look.step(s - 2 / 60); // for one step the hour is another one: then the shadow map is drawn again in the last, as the app does it
        look.state.hour = h < 1 ? 1 : 0; look.step(1 / 60); look.state.hour = h; look.step(1 / 60); document.querySelector('.u').style.display = 'none'; }, seconds);
      await f(name(id, m), p, m); await p.close();
    }
  } finally { await b.close(); }
}

if (verb === 'against') { let bad = 0; for (const id of ids) bad += await against(need('sharp'), kept, resolve(folder), COUNTRIES[id].moments.map((m) => name(id, m)), COUNTRIES[id].limits); console.log(bad ? `${bad} to look at; off-*.png in ${resolve(folder)} says where` : 'fine'); process.exitCode = bad ? 1 : 0; }
if (verb === 'cards') { mkdirSync(folder, { recursive: true }); for (const id of ids) { await moments(id, true, (n, p) => p.screenshot({ type: 'png', path: join(resolve(folder), n + '.png') })); await against(need('sharp'), kept, resolve(folder), COUNTRIES[id].moments.map((m) => name(id, m)), COUNTRIES[id].limits); } }

/** What chance and the creature have brought about by then, in the page. Lists of lists of numbers, by name: the country's own file in the app reads them. */
const state = {
  marsh: () => {
    const { W, k } = look, v = (q) => q.toArray(), seeds = k.scene.children.find((o) => o.isInstancedMesh), V = k.at.constructor, Q = k.cam.quaternion.constructor, M = k.cam.matrix.constructor;
    const lights = W.L.mesh.geometry.attributes.iP.array, motes = []; for (let i = 0; i < seeds.count; i++) { const m = new M(), p = new V(), q = new Q(), s = new V(); seeds.getMatrixAt(i, m); m.decompose(p, q, s); motes.push([...v(p), s.x], v(q)); }
    return { flowers: W.F.map((f) => [f.u.uOpen.value, f.u.uLit.value, ...v(f.m.quaternion)]), lights: Array.from({ length: lights.length / 4 }, (_, i) => [...lights.slice(i * 4, i * 4 + 4)]), motes, rings: W.pond.mesh.material.uniforms.uRing.value.map(v) };
  },
  heath: () => {
    const v = (q) => q.toArray(), u = (n) => look.k.scene.children.find((o) => o.material?.uniforms?.[n]).material.uniforms[n].value;
    return { stones: [u('uStone').map((q) => q.w)], waves: u('uWave').map(v), calm: [v(u('uCalm'))], gone: [u('uGone')], force: [u('uForce')], sip: [v(u('uSip'))] };
  },
  // The tower: where, how much higher than it is built, and how broad, which the app only has as 1.
  canyon: () => {
    const { W, k } = look, v = (q) => q.toArray(), all = k.scene.children, u = (n) => all.find((o) => o.material?.uniforms?.[n]).material.uniforms[n].value, much = u('uMuch'), at = k.echo.at;
    return { voices: W.voices.map((o, i) => [...v(o.at), much[i]]), rings: u('uRing').map(v), tower: [[at[0], k.echo.c.land.y() - 0.55, at[1], k.echo.reach / 0.6]] };
  },
  // How wet the sand is, how far the flowers are open, how hard it rains, and how high its cloud is; the one in the stars: how far it has gone, bent down, and
  // brightened; and where somebody has gone.
  bones: () => {
    const { W, k } = look, all = k.scene.children, u = (n) => all.find((o) => o.material?.uniforms?.[n]).material.uniforms[n].value, worn = [], d = k.tracks.d; for (let i = 0; i < d.length; i += 4) if (d[i + 1]) worn.push([i / 4, d[i + 1]]);
    return { rain: [[k.wet.value, u('uBloom'), W.W.fall, u('uUp')]], middle: [u('uMid').toArray()], sky: [[W.stars.t, W.stars.bow, W.stars.glow]], rings: u('uRing').map((q) => q.toArray()), worn };
  },
  // The cloud: how far it has risen, and how much there is of the large one; how far the sea has gone; and where the large one stands.
  high: () => {
    const { W, k } = look, v = (q) => q.toArray(), c = k.paint.hours.u, u = W.S.u; return { cloud: [[c.mist.value, c.giant.value]], go: [v(u.uGo.value)], giant: [v(u.uFigAt.value)], right: [[...v(u.uRight.value), 0]], head: [[...v(u.uHead.value), 0]], back: [v(u.uBack.value)], rings: W.pool.mesh.material.uniforms.uRing.value.map(v) };
  },
};
/** Birds far off: two rows each, where, and its turn. */
const birds = () => look.k.scene.children.filter((o) => o.visible && o.material?.uniforms?.o && o.geometry.attributes.position.count === 15).flatMap((o) => [[...o.position.toArray(), 0], o.quaternion.toArray()]);
/** What the air carries, in every country that has such: two rows each, where and how large, and its turn. */
const motes = () => {
  const { k } = look, seeds = k.scene.children.find((o) => o.isInstancedMesh), V = k.at.constructor, Q = k.cam.quaternion.constructor, M = k.cam.matrix.constructor, l = [];
  for (let i = 0; i < (seeds?.count ?? 0); i++) { const m = new M(), p = new V(), q = new Q(), s = new V(); seeds.getMatrixAt(i, m); m.decompose(p, q, s); l.push([...p.toArray(), s.x], q.toArray()); } return l;
};

/** What a mesh is, however it is cut into triangles: how large its faces are, where their middle is, and where they look. */
const form = (m) => {
  const g = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry, p = g.attributes.position.array, q = g.attributes.normal.array, s = [0, 0, 0, 0, 0, 0, 0];
  for (let i = 0; i < p.length; i += 9) { const u = [0, 1, 2].map((c) => p[i + 3 + c] - p[i + c]), w = [0, 1, 2].map((c) => p[i + 6 + c] - p[i + c]), a = Math.hypot(u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]) / 2; s[0] += a; for (let c = 0; c < 3; c++) { s[1 + c] += (a * (p[i + c] + p[i + 3 + c] + p[i + 6 + c])) / 3; s[4 + c] += (a * ((q[i + c] || 0) + (q[i + 3 + c] || 0) + (q[i + 6 + c] || 0))) / 3; } }
  return [s[0], ...s.slice(1).map((v) => v / s[0])];
};
/** What only one country has, for its tests. W: what its build() gives back. */
const numbers = {
  marsh: (W, k, sum) => ({ moods: W.F.map((f) => f.mood), tops: W.F.flatMap((f) => f.top.toArray()), turns: W.F.flatMap((f) => f.m.quaternion.toArray()), petals: W.F.map((f) => sum(f.m.geometry.attributes.position.array)) }),
  heath: (W, k, sum) => {
    const c = W.crust, all = k.scene.children, [slabs, mountain, bowl, water] = all.filter((m) => m.renderOrder === -1 && m.geometry.attributes.shade), puffs = all.find((m) => m.geometry.attributes.iH).geometry.attributes, clouds = all.find((m) => m.renderOrder === 8).geometry.attributes, at = [[0.3, 0.7], [-4.6, -3.2], [12.25, -31.5], [-77.1, 40.9], [3.5, -2.25]];
    return { crust: at.flatMap(([x, z]) => { const q = c.at(x, z); return [q.d, q.id]; }), near: c.near(0.3, -0.9).slice(0, 4).flat(), map: [sum(c.map.image.data), sum(c.points.image.data)], slabs: form(slabs), mountain: form(mountain), bowl: form(bowl), water: form(water), puffs: [puffs.iC.count, sum(puffs.iC.array), sum(puffs.iH.array)], clouds: [clouds.iC.count, sum(clouds.iC.array), sum(clouds.iB.array)] };
  },
  bones: (W, k, sum) => {
    const all = k.scene.children, clouds = all.find((m) => m.renderOrder === 8).geometry.attributes, rain = all.find((m) => m.geometry.attributes.iR).geometry.attributes.iR.array, star = all.find((m) => m.geometry.attributes.iD).geometry.attributes, s = W.stars; s.k.fear = 0; s.t = 3.217; s.bow = 0.4; s.glow = 0.3; s.step(0, 0, 1, 0.3); const bones = all.find((m) => m.userData.mirror === true && m.geometry.attributes.shade), uv = bones.geometry.attributes.uv.array; let hollow = 0; for (let i = 0; i < uv.length; i += 2) hollow += uv[i];
    return { rain: [sum(rain)], stars: [sum(star.iD.array), sum(star.iS.array)], ancient: [s.pos.count, sum(s.pos.array)], hollow: [hollow], clouds: [clouds.iC.count, sum(clouds.iC.array), sum(clouds.iB.array)] };
  },
  high: (W, k, sum) => {
    const all = k.scene.children, near = all.find((m) => m.userData.cast === true && m.renderOrder === 2), sea = all.find((m) => m.renderOrder === 6), clouds = all.find((m) => m.renderOrder === 8).geometry.attributes, u = near.geometry.attributes.color.array; let rock = 0; for (let i = 0; i < u.length; i += 3) rock += u[i + 1];
    return { near: form(near), rock: [rock], sea: [sum(sea.geometry.attributes.position.array), sum(sea.geometry.index.array)], heaps: [sum(W.S.u.uHeap.value.image.data)], clouds: [clouds.iC.count, sum(clouds.iC.array), sum(clouds.iB.array)] };
  },
  canyon: (W, k) => {
    const [near, far, ledge, sand, plain] = k.scene.children.filter((m) => m.geometry.attributes.shade && m.renderOrder <= 0 && m.visible && m.userData.mirror !== true), marks = (m) => { const u = m.geometry.attributes.uv.array, s = [0, 0]; for (let i = 0; i < u.length; i++) s[i % 2] += u[i]; return s; };
    return { near: form(near), far: form(far), ledge: form(ledge), sand: form(sand), plain: form(plain), marks: [...marks(near), ...marks(far)] };
  },
};

if (verb === 'data') {
  const { build } = need('esbuild'), all = JSON.parse(readFileSync(join(looks, 'wild', 'data', 'countries.json'), 'utf8')), dir = mkdtempSync(join(tmpdir(), 'morrow-countries-')); for (const d of [resources, tests, kept]) mkdirSync(d, { recursive: true });
  const out = join(dir, 'web.mjs'); await build({ stdin: { contents: `${ids.map((i) => `export { default as ${i} } from './wild/countries/${i}/index.js';`).join('')} export { Paint } from './wild/kit/paint.js'; export { Wind } from './wild/kit/wind.js'; export { random } from './base/motion.js'; export * as THREE from 'three';`, resolveDir: looks }, bundle: true, format: 'esm', platform: 'node', outfile: out, logLevel: 'error' });
  const A = await import(pathToFileURL(out).href), { THREE } = A, SUN = [[-0.6, 0.6, 0.5], [-0.8, 0.2, -0.5], [0.2, 0.205, -0.96]], sum = (l) => { let s = 0; for (let i = 0; i < l.length; i++) s += l[i] * ((i % 97) + 1); return r(s / l.length); };
  const places = [[0.3, 0.7], [-4.6, -3.2], [12.25, -31.5], [-77.1, 40.9], [3.5, -2.25]], eyes = [[2, 1.2, 4, 0.1, 0.4, -1], [-6, 2.5, 2, 9, -1, -9], [3, 1.4, -4, -4, 0.2, -3]];

  for (const id of ids) {
    const c = all.find((q) => q.id === id), C = A[id], own = COUNTRIES[id], lines = {}; for (const [v, l] of Object.entries({ ...c.says.any, ...own.says })) for (const a of DOING[v] ?? []) lines[a] = [...(lines[a] ?? []), ...[l?.changes ?? l].flat()].filter((x, i, every) => every.indexOf(x) === i);
    writeFileSync(join(resources, `country-${id}.json`), json({ id, name: c.name, word: { says: c.happening.word, aloud: own.aloud, act: own.act }, lines, hours: [c.hours.day, c.hours.dusk, c.hours.night].map((h) => ({ colors: Object.fromEntries(Object.entries(h).filter(([, v]) => typeof v === 'string')), numbers: Object.fromEntries(Object.entries(h).filter(([, v]) => typeof v === 'number')) })), air: c.paint?.air ?? [16, 0.0125, 7], cloudy: c.paint?.clouds ?? 1, lamps: !!c.paint?.lamps, wind: c.wind, sun: c.sun ?? SUN, shade: c.shade ?? [-15, -4] }));

    // Numbers. The country is built for real, only without a graphics card.
    const every = [], k = { rand: A.random(7), scene: new THREE.Scene(), paint: new A.Paint(C.hours, C.paint), wind: new A.Wind(C.wind), plants: [], before: [], blocks: [], state: {}, hour: 0, at: new THREE.Vector3(), each: (f) => every.push(f), cam: new THREE.PerspectiveCamera(46, 393 / 852, 0.12, 900) }, made = C.build(k), children = k.scene.children, N = {};
    const mesh = (m) => { const g = m.geometry, p = g.attributes.position; return { vertices: p.count, triangles: (g.index ? g.index.count : p.count) / 3, positions: sum(p.array), normals: sum(g.attributes.normal.array) }; };
    if (k.land.raw) k.land = Object.getPrototypeOf(k.land); // the sea's floor, and not what swims on it
    N.places = places; N.y = places.map(([x, z]) => r(k.land.y(x, z))); N.normal = list(places.flatMap(([x, z]) => k.land.normal(x, z).toArray())); N.slopes = sum(k.land.slopes()); N.land = mesh(children.find((m) => m.renderOrder === 3)); N.ridges = children.filter((m) => m.renderOrder === 4 && m.geometry.attributes.shade).map(mesh); N.worn = sum(k.tracks.d); N.blocks = list(k.blocks.flatMap((b) => [b.x, b.z, b.r]));
    N.landHidden = !children.find((m) => m.renderOrder === 3).visible || id === 'high'; // there it is cut along its edge
    N.stands = children.filter((m) => m.userData.mirror === true && m.geometry.attributes.shade).map(mesh); k.cam.updateProjectionMatrix();
    N.plants = k.plants.map((g) => ({
      shapes: g.lods.map((l) => { const a = l.g.attributes; return { vertices: a.position.count, indices: sum(l.g.index.array), positions: sum(a.position.array), high: sum(a.high.array), kind: sum(a.kind.array) }; }),
      seen: eyes.map((e) => { k.cam.position.set(e[0], e[1], e[2]); k.cam.lookAt(e[3], e[4], e[5]); k.cam.updateMatrixWorld(); g.update(k.cam); return { eye: e, fov: 46, aspect: 393 / 852, key: g.key, plants: g.lods.map((l) => l.g.instanceCount), sums: g.lods.map((l) => (l.g.instanceCount ? sum(l.a.array.slice(0, l.g.instanceCount * 4)) : 0)) }; }),
    }));
    { const p = new A.Paint(C.hours, C.paint); p.at(0.3); N.colors = Object.fromEntries(Object.entries(p.hours.u).map(([n, u]) => [n, typeof u.value === 'number' ? [r(u.value)] : list(u.value.toArray())])); }
    if (numbers[id]) N.own = deep(numbers[id](made, k, sum));

    const M = [], T = {}; await moments(id, false, async (n, p, [, hour, seconds]) => {
      const m = deep(await p.evaluate(() => {
        const { k } = look, U = k.paint.uniforms, v = (q) => q.toArray(), cam = k.cam, e = cam.matrixWorld.elements, sun = v(U.uToSun.value), V = k.at.constructor, center = (M) => { const c = new V(0, 0, 0).applyMatrix4(M.clone().invert()); return [0, 1, 2].map((i) => c.toArray()[i] + sun[i] * 0.25); }, pressed = [], d = k.tracks.d, ball = k.scene.children.find((o) => o.userData.cast === 'live' && o.geometry?.type === 'BufferGeometry' && o.position.equals(k.ball)); for (let i = 0; i < d.length; i += 4) if (d[i]) pressed.push(i / 4, d[i]); ball.geometry.computeBoundingSphere();
        return { eye: v(cam.position), right: [e[0], e[1], e[2]], up: [e[4], e[5], e[6]], back: [e[8], e[9], e[10]], fov: cam.fov, aspect: cam.aspect, air: U.uAir.value.x, seen: v(U.uSeen.value), fearing: U.uFearing.value, push: k.wind.uniforms.uPush.value.map(v), ball: v(ball.position), turn: v(ball.quaternion), radius: ball.geometry.boundingSphere.radius, shade: { at: center(U.uShadeM.value), half: U.uShadeR.value.y }, own: { at: center(U.uOwnM.value), half: U.uOwnR.value.y }, lamps: U.uLamp.value.map(v), lampColors: U.uLampC.value.map(v), pressed, warm: [], waves: [], calm: [],
          ownMatrix: v(U.uOwnM.value), sun, wind: v(k.wind.uniforms.uWind.value), windAt: v(k.wind.moved), drift: v(U.uDrift.value), time: U.uTime.value, planted: k.plants.map((q) => q.lods.map((l) => l.g.instanceCount)) };
      })), { ownMatrix, sun, wind, windAt, drift, time, planted, ...seen } = m;
      M.push({ name: n, country: id, hour, seconds, ...seen, here: deep({ motes: await p.evaluate(motes), birds: await p.evaluate(birds), ...(await p.evaluate(state[id])) }) }); T[n] = { ownMatrix, sun, wind, windAt, drift, time, planted }; await p.screenshot({ type: 'png', path: join(kept, n + '.png') }); console.log(n);
    });
    writeFileSync(join(resources, `moments-${id}.json`), json(M)); writeFileSync(join(tests, `numbers-${id}.json`), json({ ...N, moments: T })); console.log(`written: country-${id}.json, moments-${id}.json, numbers-${id}.json and the pictures in ${kept}`);
  }
  rmSync(dir, { recursive: true });
}
