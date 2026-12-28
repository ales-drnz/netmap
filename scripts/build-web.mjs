// Builds the Flutter web app (app/) into app/build/web, with the version from
// package.json baked in. Everything the page needs is bundled: engine
// (--no-web-resources-cdn), fonts and icons, so it works with no internet.
//
//   npm run build:web     →   app/build/web
//
// Wasm (skwasm) where the browser supports it, JavaScript (CanvasKit) as the
// automatic fallback: both are in the build, the loader picks one.
import { spawnSync } from 'node:child_process';
import { readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const { version } = JSON.parse(readFileSync(path.join(root, 'package.json'), 'utf8'));
const flutter = process.env.FLUTTER || 'flutter';

const args = [
  'build',
  'web',
  '--release',
  '--wasm',
  '--no-web-resources-cdn',
  '--base-href=/',
  '--no-wasm-dry-run',
  `--dart-define=NETMAP_VERSION=${version}`,
  // Flutter's own version.json says the same version
  `--build-name=${version}`,
];
console.log(`${flutter} ${args.join(' ')}`);
const r = spawnSync(flutter, args, {
  cwd: path.join(root, 'app'),
  stdio: 'inherit',
  shell: process.platform === 'win32',
});
if (r.status !== 0) process.exit(r.status ?? 1);

// Flutter cuts an icon font down to the icons in use, but since 3.50 it ships
// whole the ones of a package that has no icon in use, and the page downloads
// every font of the manifest at startup: 19 MB for two styles of Material
// Symbols the app never draws. A font cut down weighs a few KB, so one still
// this large is unused: out of the manifest and of the build.
const assets = path.join(root, 'app/build/web/assets');
const manifest = path.join(assets, 'FontManifest.json');
const isUnused = ({ family, fonts }) =>
  family.startsWith('packages/material_symbols_icons/') &&
  fonts.every((f) => statSync(path.join(assets, f.asset)).size > 1e6);
const families = JSON.parse(readFileSync(manifest, 'utf8'));
const unused = families.filter(isUnused);
for (const { family, fonts } of unused) {
  for (const f of fonts) rmSync(path.join(assets, f.asset));
  console.log(`${family}: no icon in use, removed`);
}
writeFileSync(manifest, JSON.stringify(families.filter((f) => !unused.includes(f))));
