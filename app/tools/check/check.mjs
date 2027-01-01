// Reads all of app/Morrow and app/Widget with the real compiler on a PC without a Mac, against stand-ins for Apple's modules (Apple.swift, SwiftUI.swift,
// MorrowNearby.swift in this folder): once as it is built for a phone, once as for the simulator, and once the widget. Before that everything that draws is
// really built (app/tools/soft). Run it before every hand-over: it takes a minute, and a build on a Mac half an hour.
//
//   node app/tools/check/check.mjs             everything; ends with 1 if anything is wrong
//   node app/tools/check/check.mjs --quick     without building what draws, if only screens have changed since
//
//   SWIFT, SDKROOT, SWIFT_RUNTIME    as for app/tools/soft/soft.mjs
//
// What it can't say: whether a stand-in is declared as Apple's is, and what Xcode thinks of project.yml.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, place } from '../soft/soft.mjs';

const here = dirname(fileURLToPath(import.meta.url)), app = resolve(here, '../..'), dir = join(tmpdir(), 'check-' + basename(resolve(app, '..')));
const files = (d) => readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? files(join(d, e.name)) : e.name.endsWith('.swift') ? [join(d, e.name)] : []));
const end = (s) => { console.log(s); process.exit(1); };

const swift = process.env.SWIFT; if (!swift) end('SWIFT has to say where swiftc.exe is');
if (!process.argv.includes('--quick')) try { build(); } catch (e) { end(e.message); }
const products = join(place, '.build', 'out', 'Products'), mods = existsSync(products) && readdirSync(products).filter((d) => d.startsWith('Release')).map((d) => join(products, d))[0]; if (!mods) end('What draws has to be built first: without --quick');
rmSync(dir, { recursive: true, force: true }); mkdirSync(join(dir, 'soft'), { recursive: true });
writeFileSync(join(dir, 'soft', 'module.modulemap'), 'module CSoft { header "raster.h" export * }\n'); writeFileSync(join(dir, 'soft', 'raster.h'), readFileSync(join(app, 'tools', 'soft', 'raster.h')));

/** What the compiler has to say about our own files; each thing once. */
function compile(args) {
  const env = { ...process.env, Path: `${swift};${process.env.SWIFT_RUNTIME ?? ''};${process.env.Path ?? process.env.PATH}` };
  let said = '', good = true; try { execFileSync(join(swift, 'swiftc.exe'), ['-parse-as-library', '-I', '.', '-I', mods, '-I', 'soft', ...args], { cwd: dir, env, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'pipe'] }); } catch (e) { good = false; said = (e.stdout ?? '') + (e.stderr ?? ''); }
  const lines = said.replace(/\x1b\[[\d;]*m/g, '').split(/\r?\n/), ours = [...new Set(lines.filter((l) => /\.swift:\d+:\d+: error|^<unknown>.*error|^error/.test(l)).map((l) => l.replace(/^.*[\\/](?=[\w+]+\.swift:)/, '')))];
  return { good, says: ours.length ? ours.slice(0, 40) : lines.slice(-20) };
}
let bad = 0; const told = (what, r) => { console.log(`${what}: ${r.good ? 'fine' : 'no'}`); if (!r.good) { bad++; for (const l of r.says) console.log('  ' + l.slice(0, 300)); } return r.good; };
for (const [m, version] of [['Apple', '5'], ['SwiftUI', '5'], ['MorrowNearby', '6']]) { const r = compile(['-emit-module', '-module-name', m, '-swift-version', version, join(here, m + '.swift')]); if (!r.good) { told('the stand-in ' + m, r); process.exit(1); } }

/** One app as one module. What the stand-ins can't do is taken out of a copy; lines stay where they are. */
function check(what, module, list, simulator) {
  const src = join(dir, 'src'); rmSync(src, { recursive: true, force: true }); mkdirSync(src);
  for (const f of list) {
    let t = readFileSync(f, 'utf8').replace(/import (AVFoundation|QuartzCore|UIKit|UserNotifications|WidgetKit|BackgroundTasks|ImageIO|Metal|CoreGraphics)\b/g, 'import Apple').replaceAll('@objc ', '').replace(/#selector\((\w+)\)/g, 'Selector("$1")').replaceAll('@unknown default: .tooHot', '').replace(/canImport\((ImageIO|MorrowStandIn|MorrowStandInMind)\)/g, 'false');
    if (simulator) t = t.replaceAll('targetEnvironment(simulator)', 'true'); writeFileSync(join(src, basename(f)), t);
  }
  // It writes pictures for the workflow with ImageIO, which the copy doesn't have.
  if (module === 'Beasts') writeFileSync(join(src, 'zz.swift'), 'extension CreatureMoments { static func take() async {} }');
  told(what, compile(['-typecheck', '-swift-version', '6', '-module-name', module, ...files(src)]));
}
const all = ['Morrow', 'Shared', 'Core/Sources/MorrowStandIn', 'Friends/Sources/MorrowStandInMind'].flatMap((d) => files(join(app, d))), not = readFileSync(join(app, 'App.xcconfig'), 'utf8').match(/^EXCLUDED_SOURCE_FILE_NAMES.*?\]\s*=\s*(.*)$/m)[1].trim().split(/\s+/);
check(`on a phone, without ${not.join(', ')}`, 'Beasts', all.filter((f) => !not.includes(basename(f))), false); check('in the simulator', 'Beasts', all, true);
if (existsSync(join(app, 'Widget'))) check('the widget', 'BeastsWidget', ['Widget', 'Shared'].flatMap((d) => files(join(app, d))), false);
process.exitCode = bad ? 1 : 0;
