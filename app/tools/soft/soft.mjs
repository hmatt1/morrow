// The app's renderer on a PC without a Mac: the real shaders (app/Morrow/**/*.metal), compiled as C++, and the real Renderer.swift and
// CreatureRenderer.swift, compiled against a Metal that is written here (Metal.swift, raster.cpp).
//
//   node app/tools/soft/soft.mjs build                       only whether all of it compiles
//   node app/tools/soft/soft.mjs draw <scenes.json> <out>    pictures of what main.swift understands (app/tools/skin.mjs writes such files)
//
//   SWIFT    the folder with swift.exe (usr\bin of the toolchain)      SDKROOT    Windows.sdk      BEASTS    app/Beasts, if it isn't beside app/Core
//
// What it can't say: how fast anything is, whether Apple's compiler takes every line, and where exactly Apple's chips sample an edge.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url)), app = resolve(here, '../..'), dir = join(tmpdir(), 'soft-' + basename(resolve(app, '..')));
/** Where all of it is built. */
export const place = dir;
const write = (f, s) => { mkdirSync(dirname(f), { recursive: true }); if (!existsSync(f) || readFileSync(f, 'utf8') !== s) writeFileSync(f, s); }; // the same again isn't compiled again
const files = (d, end) => readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? files(join(d, e.name), end) : e.name.endsWith(end) ? [join(d, e.name)] : [])), slash = (p) => p.replaceAll('\\', '/');

// ---- From a shader's own words to what the rasterizer needs ----
/** Splits at commas that aren't within brackets. */
const split = (s) => { const out = []; let d = 0, last = 0; for (let i = 0; i < s.length; i++) { if ('([{<'.includes(s[i])) d++; else if (')]}>'.includes(s[i])) d--; else if (s[i] === ',' && !d) { out.push(s.slice(last, i)); last = i + 1; } } out.push(s.slice(last)); return out.map((x) => x.trim()).filter(Boolean); };
const bare = (s) => s.replace(/\/\/[^\n]*/g, '').replace(/\/\*[\s\S]*?\*\//g, '');
/** From the bracket at i to the one that closes it. */
const closes = (s, i) => { const a = s[i], b = { '(': ')', '{': '}' }[a]; let d = 0; for (let k = i; k < s.length; k++) { if (s[k] === a) d++; else if (s[k] === b && !--d) return k; } throw Error('no end'); };
function shaders(text, shared) {
  const all = bare(shared + '\n' + text), structs = {}, bodies = {}, list = [];
  for (const m of all.matchAll(/struct\s+(\w+)\s*\{/g)) { const i = m.index + m[0].length - 1, body = all.slice(i + 1, closes(all, i)); structs[m[1]] = body.split(';').map((s) => s.trim()).filter((s) => s && !s.includes('{')).flatMap((s) => { const t = s.match(/^([\w:<>, ]+?)\s+(.*)$/s); return t ? split(t[2]).map((f) => ({ type: t[1].trim(), name: f.match(/^\w+/)[0], says: [...f.matchAll(/\[\[(\w+)/g)].map((q) => q[1]) })) : []; }); }
  for (const m of all.matchAll(/(?:inline|vertex|fragment)\s+[\w<>]+\s+(\w+)\s*\(/g)) { const a = closes(all, m.index + m[0].length - 1), b = all.indexOf('{', a); bodies[m[1]] = (bodies[m[1]] ?? '') + all.slice(b, closes(all, b) + 1); }
  const asks = (f, seen = new Set()) => { if (seen.has(f)) return false; seen.add(f); const b = bodies[f]; return !!b && (/\b(fwidth|dfdx|dfdy|quad_any|mip_filter)\b/.test(b) || [...b.matchAll(/\b(\w+)\s*\(/g)].some((m) => m[1] !== f && asks(m[1], seen))); };
  for (const m of bare(text).matchAll(/\b(vertex|fragment)\s+(\w+)\s+(\w+)\s*\(/g)) {
    const t = bare(text), i = m.index + m[0].length - 1, [, kind, back, name] = m, args = split(t.slice(i + 1, closes(t, i))).map((a) => {
      const says = a.match(/\[\[(\w+)(?:\((\d+)\))?\]\]/), rest = a.replace(/\[\[.*?\]\]/g, '').trim(), type = rest.replace(/\b(const|constant|device)\b/g, '').replace(/[*&]?\s*\w+$/, '').trim(), n = says?.[2];
      if (!says) throw Error(`${name}: ${a}`);
      switch (says[1]) { case 'buffer': return rest.includes('*') ? `(const ${type} *)b.buffer[${n}]` : `*(const ${type} *)b.buffer[${n}]`; case 'texture': return `${type}{b.texture[${n}]}`; case 'vertex_id': return 'id'; case 'instance_id': return 'instance'; case 'stage_in': return `*(const ${type} *)in`; case 'front_facing': return 'front'; default: throw Error(`${name}: ${says[1]} isn't known here`); }
    });
    list.push({ kind, back, name, args, neighbors: asks(name), input: kind === 'fragment' ? split(t.slice(i + 1, closes(t, i))).find((a) => a.includes('stage_in'))?.trim().split(/\s+/)[0] : null });
  }
  return { structs, list };
}
function translate(file, shared) {
  const text = readFileSync(file, 'utf8'), { structs, list } = shaders(text, shared), inputs = new Set(list.map((f) => f.input).filter(Boolean)), out = [];
  for (const s of inputs) out.push(`static void between_${s}(const void *a_, const void *b_, const void *c_, float x, float y, float z, void *o_) { auto &a = *(const ${s} *)a_, &b = *(const ${s} *)b_, &c = *(const ${s} *)c_; auto &o = *(${s} *)o_; (void)o; ${structs[s].filter((f) => !f.says.includes('flat') && !f.says.includes('position')).map((f) => `soft_mix(a.${f.name}, b.${f.name}, c.${f.name}, x, y, z, o.${f.name});`).join(' ')} }`);
  for (const f of list) {
    const call = `${f.name}(${f.args.join(', ')})`, parts = f.kind === 'fragment' ? structs[f.back] : undefined, color = parts?.find((q) => q.says.includes('color'))?.name, depth = parts?.find((q) => q.says.includes('depth'))?.name;
    out.push(f.kind === 'vertex' ? `static void run_${f.name}(const SoftBind &b, uint id, uint instance, void *out) { *(${f.back} *)out = ${call}; }` : `static void run_${f.name}(const SoftBind &b, const void *in, bool front, SoftPixel &out) { auto r = ${call}; half4 c = r${color ? '.' + color : ''}; for (int i = 0; i < 4; i++) out.color[i] = float(c[i]);${depth ? ` out.depth = r.${depth};` : ''} }`);
    out.push(`static const SoftShader shader_${f.name} = {"${f.name}", ${f.kind === 'fragment'}, ${f.neighbors}, ${!!depth}, int(sizeof(${f.input ?? f.back})), ${f.kind === 'vertex' ? `run_${f.name}, nullptr, nullptr` : `nullptr, run_${f.name}, between_${f.input}`}}; static const int there_${f.name} = soft_add(&shader_${f.name});`);
  }
  // Corners are mixed by what the pixels read, so a corner's function needs that, too, where a triangle is cut at the lens: the pixel's own is taken.
  return `// Written by soft.mjs out of ${basename(file)}\n${plain(text)}\n${out.join('\n')}\n`;
}
/** What a C++ compiler doesn't know: constants that are said later, and what stands in double brackets. */
const plain = (s) => s.replace(/constant\s+bool\s+(\w+)\s*\[\[function_constant\((\d+)\)\]\]\s*;/g, '#define $1 (soft_constants[$2])').replace(/\s*\[\[[^\]]*\]\]/g, '').replace('#include <metal_stdlib>', '#include "metal.h"').replace(/#include "(?:.*\/)?(\w+\.h)"/g, '#include "$1"');

/** edits: [name of a file in one of the packages, or main.swift, from, to], for a trial: only the copy is changed. */
export function build(edits = []) {
  const beasts = [process.env.BEASTS, join(app, 'Beasts')].find((p) => p && existsSync(join(p, 'Package.swift'))); if (!beasts) throw Error('BEASTS has to say where app/Beasts is'); const swift = process.env.SWIFT; if (!swift) throw Error('SWIFT has to say where swift.exe is');
  const C = join(dir, 'Sources', 'CSoft'), code = join(app, 'Morrow'), heads = files(code, '.h'), metals = files(code, '.metal');
  const mix = '#pragma once\n#include "metal.h"\ntemplate <class T> inline void soft_mix(T a, T b, T c, float x, float y, float z, T &o) { o = T(float(a) * x + float(b) * y + float(c) * z); }\ntemplate <class T, int N> inline void soft_mix(metal::vec<T, N> a, metal::vec<T, N> b, metal::vec<T, N> c, float x, float y, float z, metal::vec<T, N> &o) { metal::vec<T, N> r; for (int i = 0; i < N; i++) r[i] = T(float(a[i]) * x + float(b[i]) * y + float(c[i]) * z); o = r; }\n';
  const wanted = new Set(); const put = (f, s) => { wanted.add(resolve(f)); write(f, s); };
  put(join(C, 'metal.h'), readFileSync(join(here, 'metal.h'), 'utf8')); put(join(C, 'mix.h'), mix); put(join(C, 'include', 'raster.h'), readFileSync(join(here, 'raster.h'), 'utf8')); put(join(C, 'raster.cpp'), readFileSync(join(here, 'raster.cpp'), 'utf8').replace('"raster.h"', '"include/raster.h"'));
  for (const h of heads) put(join(C, basename(h)), plain(readFileSync(h, 'utf8')));
  for (const m of metals) put(join(C, basename(m, '.metal') + '_metal.cpp'), '#include "mix.h"\n' + translate(m, heads.map((h) => readFileSync(h, 'utf8')).join('\n')));
  put(join(dir, 'Sources', 'Metal', 'Metal.swift'), readFileSync(join(here, 'Metal.swift'), 'utf8')); put(join(dir, 'Sources', 'CoreGraphics', 'CoreGraphics.swift'), readFileSync(join(here, 'CoreGraphics.swift'), 'utf8')); put(join(dir, 'Sources', 'QuartzCore', 'QuartzCore.swift'), '// nothing of it is used while drawing\n');
  // Everything of the app that draws and knows no screen.
  for (const f of files(code, '.swift').filter((f) => { const s = readFileSync(f, 'utf8'); return !/import (UIKit|SwiftUI|MorrowNearby)/.test(s) && (/import Metal/.test(s) || /import MorrowBeasts/.test(s)); })) put(join(dir, 'Sources', 'soft', basename(f)), readFileSync(f, 'utf8')); put(join(dir, 'Sources', 'soft', 'main.swift'), edits.filter(([n]) => n === 'main.swift').reduce((s, [, a, c]) => { if (!s.includes(a)) throw Error(`main.swift has no ${a}`); return s.replace(a, () => c); }, readFileSync(join(here, 'main.swift'), 'utf8')));
  // All packages as copies: on Windows, building leaves files in a package's own folder.
  for (const [from, to] of [[join(app, 'Core'), 'Core'], [beasts, 'Beasts'], [join(app, 'Life'), 'Life'], [join(app, 'Life/InGame'), 'Life/InGame'], [join(app, 'Friends'), 'Friends']]) { put(join(dir, to, 'Package.swift'), readFileSync(join(from, 'Package.swift'), 'utf8').replace(/\n\s*\.testTarget\(.*\),/g, '')); for (const f of files(join(from, 'Sources'), '')) { const t = join(dir, to, f.slice(from.length)); wanted.add(resolve(t)); let b = readFileSync(f); for (const [n, a, c] of edits) if (n !== 'main.swift' && !to.startsWith('Life') && basename(f) === n) { const s = b.toString('utf8'); if (!s.includes(a)) throw Error(`${n} has no ${a}`); b = Buffer.from(s.replace(a, c)); } mkdirSync(dirname(t), { recursive: true }); if (!existsSync(t) || !readFileSync(t).equals(b)) writeFileSync(t, b); } for (const f of files(join(dir, to, 'Sources'), '')) if (!wanted.has(resolve(f))) rmSync(f); }
  for (const f of ['CSoft', 'soft'].flatMap((d) => files(join(dir, 'Sources', d), ''))) if (!wanted.has(resolve(f))) rmSync(f);
  write(join(dir, 'Package.swift'), `// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "soft", dependencies: [.package(path: "Core"), .package(path: "Beasts"), .package(path: "Life/InGame"), .package(path: "Friends")], targets: [
    .target(name: "CSoft", cxxSettings: [.unsafeFlags(["-O2", "-mavx2", "-mfma", "-mf16c", "-ffp-contract=off", "-Wno-everything"])]),
    .target(name: "Metal", dependencies: ["CSoft"], swiftSettings: [.unsafeFlags(["-O"])]), .target(name: "CoreGraphics"), .target(name: "QuartzCore"),
    .executableTarget(name: "soft", dependencies: ["Metal", "CoreGraphics", "QuartzCore", .product(name: "MorrowCore", package: "Core"), .product(name: "MorrowStandIn", package: "Core"), .product(name: "MorrowBeasts", package: "Beasts"), .product(name: "Playing", package: "InGame"), .product(name: "LivingAmongFriends", package: "InGame"), .product(name: "MorrowFriends", package: "Friends"), .product(name: "MorrowStandInMind", package: "Friends")]),
], cxxLanguageStandard: .cxx20)
`);
  const env = { ...process.env, Path: `${swift};${process.env.SWIFT_RUNTIME ?? ''};${process.env.Path ?? process.env.PATH}` };
  try { execFileSync(join(swift, 'swift.exe'), ['build', '-c', 'release', '--package-path', dir, '--product', 'soft'], { env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 1 << 28 }); } catch (e) { const s = ((e.stdout ?? '') + (e.stderr ?? '')).replace(/\x1b\[[\d;]*m/g, ''); throw Error(s.split('\n').filter((l) => /error|note:|^\s+\^|\|/.test(l)).slice(0, 60).join('\n') || s.slice(-4000)); }
  return { exe: join(dir, '.build', 'release', 'soft.exe'), env };
}
/** scenes: what main.swift reads. Each picture comes out as plain BGRA, and is made a PNG here. */
export async function draw(scenes, out, sharp, edits, more = []) {
  const { exe, env } = build(edits); mkdirSync(out, { recursive: true }); const said = execFileSync(exe, [scenes, out, ...more], { env, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'inherit'] });
  for (const l of said.split('\n')) { const m = l.match(/^picture (\S+) (\d+) (\d+)/); if (m) { const f = join(out, m[1] + '.bgra'), b = readFileSync(f); for (let i = 0; i < b.length; i += 4) { const t = b[i]; b[i] = b[i + 2]; b[i + 2] = t; } await sharp(b, { raw: { width: +m[2], height: +m[3], channels: 4 } }).png().toFile(join(out, m[1] + '.png')); rmSync(f); } }
  return said;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) { const [verb, a] = process.argv.slice(2); if (verb === 'build') { try { console.log(build().exe); } catch (e) { console.log(e.message); process.exitCode = 1; } } else if (verb === 'draw' && a) console.log('use app/tools/skin.mjs'); else console.log(readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(0, 10).join('\n')); }
