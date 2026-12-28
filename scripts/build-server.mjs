// Builds dist/: the server as a single file (dist/server.mjs, no node_modules
// needed) next to the compiled web UI in dist/web, with a Brotli and a gzip copy
// of every file that shrinks (the server picks one, see server/src/static.ts).
//
//   npm run build     →   node dist/server.mjs
import { cpSync, existsSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { brotliCompress, constants, gzip } from 'node:zlib';
import { build } from 'esbuild';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const dist = path.join(root, 'dist');

rmSync(dist, { recursive: true, force: true });
mkdirSync(dist, { recursive: true });

await build({
  entryPoints: [path.join(root, 'server/src/index.ts')],
  outfile: path.join(dist, 'server.mjs'),
  bundle: true,
  platform: 'node',
  format: 'esm',
  target: 'node22',
  sourcemap: false,
  legalComments: 'none',
  // inside the bundle the app folder is the bundle's own folder (see config.ts)
  define: { __NETMAP_BUNDLE__: 'true' },
  // some CommonJS dependencies call require(), which ESM lacks: recreate it
  banner: {
    js: "import { createRequire as __netmapCreateRequire } from 'node:module';\nconst require = __netmapCreateRequire(import.meta.url);",
  },
  logLevel: 'info',
});

// Never requested: debug symbols and source maps, and two renderers the Flutter
// loader takes only when web/flutter_bootstrap.js asks for them (it does not).
const UNUSED = /\.(symbols|map)$|^\.last_build_id$|^canvaskit[\\/](wimp\.|webparagraph)/;

/** Writes `<file>.br` and `<file>.gz` where they save at least a tenth; returns the total bytes of each kind. */
async function compressAll(dir) {
  const totals = [0, 0, 0];
  const files = readdirSync(dir, { recursive: true, withFileTypes: true }).filter((f) => f.isFile());
  await Promise.all(
    files.map(async (f) => {
      const file = path.join(f.parentPath, f.name);
      const bytes = await readFile(file);
      totals[0] += bytes.length;
      const params = { [constants.BROTLI_PARAM_SIZE_HINT]: bytes.length };
      const packed = await Promise.all([
        promisify(brotliCompress)(bytes, { params }),
        promisify(gzip)(bytes, { level: 9 }),
      ]);
      for (const [i, suffix] of ['.br', '.gz'].entries()) {
        if (packed[i].length > bytes.length * 0.9) continue;
        await writeFile(file + suffix, packed[i]);
        totals[i + 1] += packed[i].length;
      }
    }),
  );
  return totals;
}

const web = path.join(root, 'app/build/web');
if (existsSync(web)) {
  const out = path.join(dist, 'web');
  cpSync(web, out, { recursive: true, filter: (src) => !UNUSED.test(path.relative(web, src)) });
  const [plain, br, gz] = await compressAll(out);
  const mb = (n) => `${(n / 1e6).toFixed(1)} MB`;
  console.log(`app/build/web/ → dist/web/ (${mb(plain)}, plus ${mb(br)} Brotli and ${mb(gz)} gzip)`);
} else {
  console.log('app/build/web/ missing: run `npm run build:web` first (the UI will answer 404)');
}
