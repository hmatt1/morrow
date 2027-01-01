// Whoever lives there, as the app draws them, against the web version.
//
//   node app/tools/skin.mjs web <looks>               takes the scenes below from the web version: pictures, and everything the app's shaders are given.
//                                                     Then `scenes` writes app/tools/creatures.json, which the workflow gives to the simulator
//   node app/tools/skin.mjs draw [name,name] [--alive]   draws them with the app's own renderer on this PC (tools/soft), and compares them.
//                                                     --alive: nothing is taken over but the place; they live by app/Beasts until that moment
//   node app/tools/skin.mjs things                    what the web version has no such scenes of: egg, hatching, flowers
//   node app/tools/skin.mjs against <folder>          pictures of creatures.json from elsewhere, such as the simulator (the artifact of ios.yml): against
//                                                     the web version where it has such a scene, and else against this PC
//
// Everything is kept outside of the repository, in <temp>/skin. LOOKS is the folder of the web version, if it isn't said. What is compared, and how
// much may differ, is as in web.mjs: a pixel counts if it isn't between what lies round it in the other picture. Here it is counted once more where
// whoever is there can be seen, they and their shadow: a whole creature can be wrong and still be less than 1 % of a picture. Where that is, two
// pictures of the app tell, one with them and one without.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { draw } from './soft/soft.mjs';

const args = process.argv.slice(2), verb = args[0], alive = args.includes('--alive'), rest = args.slice(1).filter((a) => !a.startsWith('--')), dir = join(tmpdir(), 'skin'), W = 1179, H = 2556, looks = resolve(verb === 'web' && rest[0] ? rest[0] : process.env.LOOKS ?? '../morrow-game-looks');
const need = createRequire(join(looks, 'package.json')), sharp = need('sharp'); mkdirSync(join(dir, 'web'), { recursive: true });
/** country, who, hour, seconds, more: as in golden.mjs. The first eight are golden pictures; then one for each thing that only some have. */
const SCENES = [['wind', 'pip', 0, 6], ['wind', 'umber', 0.5, 6], ['wind', 'hark', 1, 6, 'mood=afraid'], ['heath', 'whisk', 0, 6], ['heath', 'trestle', 1, 6], ['wind', 'pip', 0, 6, 'age=0'], ['wind', 'vesper', 0, 6, 'feels=listless'], ['wind', 'fiddle', 0, 6, 'feels=shivering'],
  ['wind', 'cobble', 0, 6], ['wind', 'eddy', 0.5, 6], ['wind', 'late1', 0, 6], ['wind', 'casement', 1, 6], ['wind', 'lull', 0, 6], ['wind', 'hollin', 0, 6], ['wind', 'umber', 0, 6, 'age=128&feels=fading'],
  ['wind', 'pip', 0, 7, 'feels=injury'], ['wind', 'umber', 0, 7, 'feels=injury'], ['wind', 'whisk', 0, 7, 'feels=hunger'], ['wind', 'pip', 0, 7, 'feels=limping'], ['wind', 'pip', 0, 7, 'feels=sneezing'], ['wind', 'cobble', 0, 7, 'feels=queasy'], ['wind', 'choir', 0, 6], ['wind', 'late4', 0.5, 6], ['wind', 'whisk', 0, 9, 'with=hark,eddy,umber'], ['wind', 'pip', 0, 6, 'age=egg'], ['wind', 'umber', 0.5, 6, 'age=ripe'], ['wind', 'casement', 1, 6, 'age=ripe'],
  ['marsh', 'lull', 0, 6], ['marsh', 'lull', 0.5, 6], ['marsh', 'eddy', 1, 6], ['marsh', 'pip', 1, 6], ['marsh', 'umber', 0.5, 6], ['marsh', 'pip', 1, 6, 'mood=afraid'],
  ['wood', 'button', 0, 6], ['wood', 'umber', 0.5, 6], ['wood', 'pip', 1, 6, 'mood=afraid'], ['tide', 'dollop', 1, 6], ['tide', 'lateen', 0.5, 6], ['tide', 'pip', 0, 6]];
/** Countries the app has whole: nothing is taken out of the web version there, and what chance has brought about comes along, as countries.mjs writes it. */
const COUNTRIES = readFileSync(new URL('./countries.mjs', import.meta.url), 'utf8'), WHOLE = new Function('return ' + COUNTRIES.match(/const state = (\{[\s\S]*?\n\});/)[1])(), AIR = COUNTRIES.match(/const motes = (\(\) => \{[\s\S]*?\n\});/)?.[1];
const name = ([c, w, h, s, more]) => `${c}-${w}-${h}-${s}${more ? '-' + more.replace(/[=,&]/g, '_') : ''}`;

if (verb === 'web') {
  const { launch } = await import(pathToFileURL(join(looks, 'tools', 'browser.mjs')).href), b = await launch(), all = [];
  try { for (const m of SCENES) {
    if (rest[1] && !rest[1].split(',').some((n) => name(m).includes(n))) continue;
    const [c, w, h, s, more] = m, p = await b.newPage(); p.on('pageerror', (e) => { throw e; });
    await p.evaluateOnNewDocument((whole) => { window.BEINGS = []; Object.defineProperty(Object.prototype, 'group', { configurable: true, get: () => undefined, set(v) { Object.defineProperty(this, 'group', { value: v, writable: true, enumerable: true, configurable: true }); window.BEINGS.push(this); } }); /* everybody, guests too: the page itself doesn't say who is there */ if (whole) return; let country; Object.defineProperty(window, 'COUNTRY', { get: () => country, set(v) { const build = v.build; country = v; v.build = (k) => {
      const W = build.call(v, k); window.STONES = null; const first = k.scene.children.filter((o) => o.userData.cast === true), still = v.id === 'wind' ? first : []; // what the app has of this country: as in web.mjs
      for (const o of [...k.scene.children]) { const g = o.geometry, u = o.material?.uniforms ?? {}, n = o.renderOrder, keep = still.includes(o) || (o.userData.cast !== true && ((u.uStone && n === 3) || n === 3 || n === 4 || n === 8 || n === 9 || n === 2 || (v.id === 'wind' && k.plants[0].lods.some((l) => l.m === o)))) && g.type !== 'PlaneGeometry'; if (u.uStone && n === 3) window.STONES = u; if (!keep) k.scene.remove(o); }
      if (v.id !== 'wind') k.plants.length = 0; return W; }; } }); }, !!WHOLE[c]);
    await p.setViewport({ width: 393, height: 852, deviceScaleFactor: 3 }); await p.goto(pathToFileURL(join(looks, 'wild', 'world.html')).href + `?still&country=${c}&who=${w}&hour=${h}&safe=59,0,34,0${more ? '&' + more : ''}`); await p.waitForFunction(() => document.documentElement.dataset.ready === '1', { timeout: 60000 });
    const got = await p.evaluate((s, name) => {
      // Somebody's own scene tells who else is there: the groups of creatures.
      const { k, pet, see } = look, guests = window.BEINGS.filter((c) => c !== pet && (c.skin || c.egg) && c.a && c.meshes), groups = []; const h = look.state.hour; if (!window.STONES) { k.scene.traverse((o) => { o.frustumCulled = false; }); pet.group.traverse((o) => { o.userData.mirror = true; }); } /* its eyes were missing in the water */ look.step(s - 2 / 60); look.state.hour = h < 1 ? 1 : 0; look.step(1 / 60); look.state.hour = h; look.step(1 / 60); document.querySelector('.u').style.display = 'none'; void see;
      const U = k.paint.uniforms, v = (q) => Array.from(q.toArray()), cam = k.cam, e = cam.matrixWorld.elements, sun = v(U.uToSun.value), V = k.at.constructor, center = (M) => { const c = new V(0, 0, 0).applyMatrix4(M.clone().invert()); return [0, 1, 2].map((i) => c.toArray()[i] + sun[i] * 0.25); }, ball = k.scene.children.find((o) => o.userData.cast === 'live' && o.geometry?.type === 'BufferGeometry' && o.position.equals(k.ball)), pressed = [], d = k.tracks.d; for (let i = 0; i < d.length; i += 4) if (d[i]) pressed.push(i / 4, d[i]); const S = window.STONES; void groups;
      const f = (a, n = a.length) => Array.from(a.slice(0, n)), rows = (m) => [m[0], m[4], m[8], m[12], m[1], m[5], m[9], m[13], m[2], m[6], m[10], m[14]], pairs = (a, b) => { const o = []; for (let i = 0; i < a.length; i += 3) o.push(a[i], a[i + 1], a[i + 2], b[i], b[i + 1], b[i + 2]); return o; };
      const q = new URLSearchParams(location.search), aged = q.get('age'), list = [pet, ...guests].map((c, i) => {
        if (c.egg) return { body: c.data, egg: c.ripe, x: c.pos.x, z: c.pos.z, heading: c.a.heading, place: rows(c.mesh.matrixWorld.elements), crack: c.crack.value };
        const u = c.skin.uniforms, sk = c.meshes[0].skeleton; sk.update(); const bones = []; for (let b = 0; b < sk.bones.length; b++) bones.push(...rows(sk.boneMatrices.slice(b * 16, b * 16 + 16))); const clear = (w) => Math.max(w.p.clearness, w.q.clearness) > 0.35 && !!c.glass, webs = (on) => c.webs.filter((w) => clear(w) === on).flatMap((w) => pairs(w.pos.array, w.nor.array)), E = c.eyes, eyes = []; if (E) for (let i = 0; i < E.n; i++) { for (const m of E.m) eyes.push(...f(m.array.slice(i * 3, i * 3 + 3)), 0); eyes.push(...f(E.lid.array.slice(i * 4, i * 4 + 4)), ...f(E.gaze.array.slice(i * 4, i * 4 + 4))); }
        return { body: c.data, day: !i && aged !== null ? Number(aged) : undefined, few: c.P.detail < 1, x: c.pos.x, z: c.pos.z, heading: c.a.heading, bones, hair: c.hair ? pairs(c.hair.pos.array, c.hair.nor.array) : [], webs: webs(false), clearWebs: webs(true), eyes, puffs: f(c.puffs.at.array, c.puffs.l.length * 4), now: [u.uFade, u.uGreen, u.uCold, u.uSneeze, u.uRibs, u.uTorn].map((q) => q.value).concat([u.uSore.value.x, u.uSore.value.y, u.uSnowOn.value]), mouth: [u.uMouth.value.x, u.uMouth.value.y, u.uMouth.value.z], wound: rows(u.uWound.value.elements) };
      });
      const box = [1e9, 1e9, -1e9, -1e9]; for (const c of [pet, ...guests]) { for (const at of c.egg ? [new V(c.pos.x, c.a.mid.y - c.h / 2, c.pos.z), new V(c.pos.x, c.a.mid.y + c.h / 2, c.pos.z)] : c.meshes[0].skeleton.bones.map((b) => new V().setFromMatrixPosition(b.matrixWorld))) { const p = at.project(cam), x = (p.x * 0.5 + 0.5) * innerWidth * 3, y = (0.5 - p.y * 0.5) * innerHeight * 3; box[0] = Math.min(box[0], x); box[1] = Math.min(box[1], y); box[2] = Math.max(box[2], x); box[3] = Math.max(box[3], y); } }
      return { box, scene: { name, seconds: s, eye: v(cam.position), white: U.uWhite.value, gust: k.wind.uniforms.uGust.value.map(v), way: k.wind.uniforms.uGustDir.value.map(v), moment: { eye: v(cam.position), right: [e[0], e[1], e[2]], up: [e[4], e[5], e[6]], back: [e[8], e[9], e[10]], fov: cam.fov, aspect: cam.aspect, air: U.uAir.value.x, seen: v(U.uSeen.value), fearing: U.uFearing.value, push: k.wind.uniforms.uPush.value.map(v), ball: v(ball.position), turn: v(ball.quaternion), radius: (ball.geometry.computeBoundingSphere(), ball.geometry.boundingSphere.radius), shade: { at: center(U.uShadeM.value), half: U.uShadeR.value.y }, own: { at: center(U.uOwnM.value), half: U.uOwnR.value.y }, lamps: U.uLamp.value.map(v), lampColors: U.uLampC.value.map(v), pressed, warm: S ? S.uStone.value.map((q) => q.w) : [], waves: S ? S.uWave.value.map(v) : [], calm: S ? v(S.uCalm.value) : [] }, beings: list } };
    }, s, name(m));
    if (WHOLE[c]) got.scene.moment.here = { ...(await p.evaluate(WHOLE[c])), ...(AIR ? { motes: await p.evaluate(`(${AIR})()`) } : {}) }; Object.assign(got.scene.moment, { name: name(m), country: c, hour: h, seconds: s }); for (const b of got.scene.beings) { b.feel = Object.fromEntries((more?.match(/feels=([\w,]+)/)?.[1] ?? (more === 'mood=afraid' ? 'cowering' : '')).split(',').filter(Boolean).map((f) => [f, 1])); }
    await p.screenshot({ type: 'png', path: join(dir, 'web', name(m) + '.png') }); writeFileSync(join(dir, 'web', name(m) + '.json'), JSON.stringify(got)); console.log(name(m), got.scene.beings.length, 'there,', got.scene.beings.map((b) => (b.egg ? 'an egg' : b.bones.length / 12 + ' bones')).join(', ')); all.push(m); await p.close();
  } } finally { await b.close(); }
}

/** How two pictures differ, in all and round whoever is there. Writes where. */
async function compare(n, file, box, without, web = join(dir, 'web', n + '.png'), whole = file) {
  const [x, y, all_] = await Promise.all([web, file, whole].map((b) => sharp(b).resize(W, H, { fit: 'fill' }).removeAlpha().raw().toBuffer())), far = new Uint8Array(W * H), T = 24, bare = existsSync(without ?? '') ? await sharp(without).removeAlpha().raw().toBuffer() : null, they = new Uint8Array(W * H); let all = 0, near = 0, many = 0; if (bare) for (let k = 0; k < W * H; k++) if (Math.max(Math.abs(bare[k * 3] - all_[k * 3]), Math.abs(bare[k * 3 + 1] - all_[k * 3 + 1]), Math.abs(bare[k * 3 + 2] - all_[k * 3 + 2])) > 12) { they[k] = 1; many++; }
  const beyond = (a, b, k) => { for (let c = 0; c < 3; c++) { let lo = 255, hi = 0; for (let q = -1; q < 2; q++) for (let i = -1; i < 2; i++) { const v = b[(k + q * W + i) * 3 + c]; if (v < lo) lo = v; if (v > hi) hi = v; } const v = a[k * 3 + c]; if (v < lo - 8 || v > hi + 8) return true; } return false; };
  const g = 90, [x0, y0, x1, y1] = [Math.max(1, box[0] - g), Math.max(1, box[1] - g), Math.min(W - 1, box[2] + g), Math.min(H - 1, box[3] + g)].map(Math.round), inside = (i, q) => (bare ? they[q * W + i] === 1 : i >= x0 && i < x1 && q >= y0 && q < y1); if (!bare) many = (x1 - x0) * (y1 - y0);
  for (let q = 1; q < H - 1; q++) for (let i = 1, k = q * W + 1; i < W - 1; i++, k++) if (beyond(x, y, k) || beyond(y, x, k)) { far[k] = 255; all++; if (inside(i, q)) near++; }
  const places = (within) => { let n = 0; for (let q = 0; q + T <= H; q += T) for (let i = 0; i + T <= W; i += T) { if (within && !inside(i + T / 2, q + T / 2)) continue; let c = 0; for (let r = q; r < q + T; r++) for (let k = r * W + i; k < r * W + i + T; k++) if (far[k]) c++; if (c > (T * T) / 4) n++; } return n; };
  const o = { all: (all / W / H) * 100, near: (near / Math.max(1, many)) * 100, places: places(false), here: places(true) }, ok = o.near < 0.7 && o.here <= 1;
  console.log(`${ok ? 'ok   ' : 'LOOK '} ${n.padEnd(40)} ${o.all.toFixed(3).padStart(7)} % beyond an edge, ${String(o.places).padStart(3)} places   on them ${o.near.toFixed(3).padStart(7)} %, ${String(o.here).padStart(3)} places`);
  // web, app, where: cut out round whoever is there
  const c = { left: x0, top: y0, width: x1 - x0, height: y1 - y0 }, cut = (b) => sharp(b).extract(c).png().toBuffer(), off = await sharp(far, { raw: { width: W, height: H, channels: 1 } }).extract(c).png().toBuffer(), w = c.width + 8;
  await sharp({ create: { width: w * 3, height: c.height, channels: 3, background: '#888' } }).composite([{ input: await cut(web), left: 0, top: 0 }, { input: await cut(file), left: w, top: 0 }, { input: off, left: w * 2, top: 0 }]).png().toFile(join(dir, 'beside-' + n + '.png')); return ok;
}
/** A moment of the app has no closer blades, since the web version had none when those were taken. It has them now. */
const BLADES = [['World.swift', 'planting.near = 0', 'planting.near += 0']];
const chosen = () => SCENES.map(name).filter((n) => existsSync(join(dir, 'web', n + '.json')) && (!rest[0] || verb !== 'draw' || rest[0].split(',').some((r) => n.includes(r))));

if (verb === 'draw') {
  const got = chosen().map((n) => JSON.parse(readFileSync(join(dir, 'web', n + '.json'), 'utf8'))), out = join(dir, alive ? 'alive' : 'app'); if (alive) for (const g of got) for (const b of g.scene.beings) delete b.bones;
  const scenes = join(dir, 'scenes.json'); writeFileSync(scenes, JSON.stringify(got.map((g) => g.scene))); console.log((await draw(scenes, out, sharp, BLADES)).trim()); let bad = 0; for (const g of got) if (!(await compare(g.scene.name, join(out, g.scene.name + '.png'), g.box, join(out, g.scene.name + '-without.png')))) bad++; console.log(bad ? `${bad} to look at: ${join(dir, 'beside-*.png')}` : 'fine');
}
const KEPT = new URL('./creatures.json', import.meta.url);
if (verb === 'scenes') {
  // A few that say the most. Then the same without the web version's poses: those live by app/Beasts, on whatever it is that draws them.
  const few = ['wind-pip-0-6', 'wind-umber-0.5-6', 'wind-hark-1-6-mood_afraid', 'heath-whisk-0-6', 'heath-trestle-1-6', 'wind-pip-0-6-age_0', 'wind-fiddle-0-6-feels_shivering', 'wind-eddy-0.5-6', 'wind-late1-0-6', 'wind-casement-1-6', 'wind-umber-0-7-feels_injury', 'wind-whisk-0-7-feels_hunger', 'wind-pip-0-7-feels_sneezing', 'wind-cobble-0-7-feels_queasy', 'wind-late4-0.5-6', 'wind-whisk-0-9-with_hark_eddy_umber', 'wind-umber-0.5-6-age_ripe', 'marsh-eddy-1-6', 'marsh-pip-1-6', 'wood-umber-0.5-6', 'wood-pip-1-6-mood_afraid', 'tide-pip-0-6', 'tide-lateen-0.5-6'], read = (n) => JSON.parse(readFileSync(join(dir, 'web', n + '.json'), 'utf8')).scene, l = few.map(read);
  const again = (n, name, f) => { const s = read(n); s.name = name; s.moment.name = name; f(s); l.push(s); }, alone = (s) => { for (const b of s.beings) for (const k of ['bones', 'hair', 'webs', 'clearWebs', 'eyes', 'puffs', 'now', 'mouth', 'wound']) delete b[k]; };
  again('wind-pip-0-6', 'alive-pip', alone); again('wind-umber-0.5-6', 'alive-umber', alone); again('wind-casement-1-6', 'alive-casement', alone); for (const t of [1.9, 3.4, 8]) again('wind-pip-0-6-age_0', 'hatch-' + t, (s) => { alone(s); s.hatch = t; s.beings[0].egg = 1; delete s.beings[0].day; });
  again('wind-umber-0-6-age_128_feels_fading', 'flowers', (s) => { alone(s); const [b] = s.beings; s.flowers = [-2, -1, 0, 1, 2].map((i) => [b.x + 0.68 * i * 0.34, b.z + 0.73 * i * 0.34, 0.5]); });
  writeFileSync(KEPT, '[\n' + l.map((s) => JSON.stringify(s, (k, v) => (typeof v === 'number' ? Number(v.toPrecision(7)) : v))).join(',\n') + '\n]\n'); console.log(l.length + ' scenes');
}
if (verb === 'against') {
  // Drawn once more here: what the web version has no scene of is compared with this, and where somebody can be seen is known from it.
  const here = join(dir, 'kept'), from = resolve(rest[0]); let bad = 0; console.log((await draw(KEPT.pathname.slice(process.platform === 'win32' ? 1 : 0), here, sharp)).split('\n').filter((l) => /fail|times/.test(l)).join('\n'));
  for (const s of JSON.parse(readFileSync(KEPT, 'utf8'))) { const f = join(from, s.name + '.png'), web = join(dir, 'web', s.name + '.png'), j = join(dir, 'web', s.name + '.json'); if (!existsSync(f)) { console.log('MISSING ' + s.name); bad++; continue; } if (!(await compare(s.name, f, existsSync(j) ? JSON.parse(readFileSync(j, 'utf8')).box : [150, 900, 1030, 1900], join(here, s.name + '-without.png'), args.includes('--here') || !existsSync(web) ? join(here, s.name + '.png') : web, join(here, s.name + '.png')))) bad++; }
  console.log(bad ? `${bad} to look at: ${join(dir, 'beside-*.png')}` : 'fine'); process.exitCode = bad ? 1 : 0;
}
if (verb === 'things') {
  const base = JSON.parse(readFileSync(join(dir, 'web', 'wind-pip-0-6-age_0.json'), 'utf8')).scene, body = base.beings[0].body, at = { x: base.beings[0].x, z: base.beings[0].z }, make = (n, more) => ({ ...base, name: n, moment: { ...base.moment, name: n }, ...more });
  const scenes = [make('egg', { beings: [{ body, ...at, heading: 0.7, egg: 0.7 }] }), make('egg-ripe', { beings: [{ body, ...at, heading: 0.7, egg: 1 }] }), ...[1.9, 3.4, 5.6, 8].map((t) => make('hatch-' + t, { hatch: t, beings: [{ body, ...at, heading: 0.7, egg: 1 }] })), make('flowers', { beings: [{ body }], flowers: [-2, -1, 0, 1, 2].map((i) => [at.x + 0.68 * i * 0.34, at.z + 0.73 * i * 0.34, 0.5]) })];
  const umber = JSON.parse(readFileSync(join(dir, 'web', 'wind-umber-0-6-age_128_feels_fading.json'), 'utf8')).scene; for (const s of scenes) if (s.flowers) Object.assign(s, { ...umber, name: 'flowers', beings: [{ body: umber.beings[0].body }], flowers: [-2, -1, 0, 1, 2].map((i) => [umber.beings[0].x + 0.68 * i * 0.34, umber.beings[0].z + 0.73 * i * 0.34, 0.5]) });
  const f = join(dir, 'scenes.json'), out = join(dir, 'things'); writeFileSync(f, JSON.stringify(scenes)); console.log((await draw(f, out, sharp, BLADES, ['gifts'])).trim()); { const l = ['ThingKind_Apple', 'ThingKind_Cheese', 'ThingKind_Blanket', 'ThingKind_Brush', 'Gift_medicine', 'Gift_broth', 'Gift_dressing', 'Gift_warmth', ...['pip', 'umber', 'casement', 'late1', 'cobble', 'choir', 'late4', 'eddy'].map((n) => 'still-' + n)]; await sharp({ create: { width: 8 * 250, height: 500, channels: 3, background: '#2c5f57' } }).composite(await Promise.all(l.map(async (n, i) => ({ input: await sharp(join(out, n + '.png')).resize(240).toBuffer(), left: (i % 8) * 250 + 5, top: Math.floor(i / 8) * 250 + 5 })))).png().toFile(join(dir, 'stills.png')); } const w = 400; await sharp({ create: { width: (w + 8) * scenes.length, height: Math.round((w * H) / W), channels: 3, background: '#888' } }).composite(await Promise.all(scenes.map(async (s, i) => ({ input: await sharp(join(out, s.name + '.png')).resize(w).toBuffer(), left: i * (w + 8), top: 0 })))).png().toFile(join(dir, 'things.png'));
}
if (!['web', 'draw', 'against', 'things', 'scenes'].includes(verb)) console.log(readFileSync(new URL(import.meta.url), 'utf8').split('\n').slice(0, 16).join('\n'));
