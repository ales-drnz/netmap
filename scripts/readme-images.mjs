// Makes the pictures of the README and the guide: the app draws them as PNG
// (app/test/readme → imgs/), and cwebp, from the WebP tools of the system,
// turns each one into the .webp the pages show (imgs/figures/).
//
//   npm run readme:images
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function run(command, args, cwd = root) {
  const r = spawnSync(command, args, { cwd, stdio: 'inherit', shell: process.platform === 'win32' });
  if (r.error) console.error(`${command}: ${r.error.message}`);
  if (r.status !== 0) process.exit(r.status ?? 1);
}

const test = 'test/readme/readme_images_test.dart';
run(process.env.FLUTTER || 'flutter', ['test', '--no-pub', '--update-goldens', test], path.join(root, 'app'));

const names = [...readFileSync(path.join(root, 'app', test), 'utf8').matchAll(/^ {2}picture\(\s*'(\w+)'/gm)];
for (const [, name] of names) {
  run('cwebp', ['-quiet', '-lossless', '-z', '9', `imgs/${name}.png`, '-o', `imgs/figures/${name}.webp`]);
}
console.log(`${names.length} pictures in imgs/ and imgs/figures/`);
