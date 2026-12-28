# Building from source

## Try it with demo data

You do not need a ZeroTier network. A fake ZTNET and a fake ZeroTier service start with invented devices. You need [Flutter](https://docs.flutter.dev/get-started) 3.50.4 or newer and Node.js 22 or newer:

```bash
git clone https://github.com/ales-drnz/netmap.git
cd netmap
npm install
npm run build:web
npm run dev
```

Open `http://localhost:8082`. `npx tsx mock/dev.ts 50` adds fifty more devices.

## Commands

```bash
npm run dev          # demo network and server on :8082 (serves app/build/web)
npm run dev:web      # the app with hot reload on :8083, API proxied to :8082
npm test             # server: unit and end-to-end tests
npm run test:app     # app: unit, widget, accessibility and golden tests
npm run check        # types (server) and flutter analyze (app)
npm run lint         # server, mock and scripts
npm run gen:l10n     # the translations in Dart, from the .arb files
npm run build        # dist/server.mjs + dist/web
```

The translations in Dart are not in git. The commands above make them when they need them. Run `npm run gen:l10n` after a change to the `.arb` files, or before you call `flutter analyze` or `flutter test` yourself.

The web build is `flutter build web --wasm --no-web-resources-cdn`, in `scripts/build-web.mjs`. The browser gets WebAssembly where it can and JavaScript elsewhere, and nothing is loaded from a CDN. `npm run build:server` puts it in `dist/web`, with a Brotli and a gzip copy of each file that shrinks.

## Run without Docker

`node dist/server.mjs` runs the build anywhere with Node.js 22 or newer. The server is a single file, with no `node_modules`. It takes the same [settings](guide.md#settings), and two more for development:

| Variable | Default | Meaning |
| :--- | :--- | :--- |
| `WEB_DIR` | `web` beside `server.mjs` | The folder of the web app. When the server runs from its sources, the default is `app/build/web` |
| `WHOAMI_TEST_IP` | none | The ZeroTier address Netmap takes every visitor for, to see the page as that member |

## Layout of the code

```text
server/src   TypeScript server: sources/ (ZTNET, ZeroTier), history/, snapshot.ts, http.ts
app/         Flutter web app (Material 3 Expressive), English and Italian
  lib/app      the toolbar, the menu, the routes and the settings of the browser
  lib/data     the API contract in Dart (mirrors shared/api.ts), live updates, the logic
  lib/map      the map: the hub, a lane for each state, their layout
  lib/pages    map, devices, activity, network
  lib/theme    colours, type, shapes, motion and sizes
  lib/widgets  the parts that more than one page uses
  lib/l10n     translations and the glossary (GLOSSARY.md)
shared/      the API contract (TypeScript), the server's source of truth
mock/        fake ZTNET and ZeroTier service for development and tests
```

The page gets its data from `/api/stream`, over Server-Sent Events. If the stream never opens, it asks `/api/nodes` at the pace of the poll.

## Screenshots

The app draws its own screenshots, in `app/test/readme`. After a visual change, this makes them again and turns them into the WebP files that the README and the guide show. It needs `cwebp`, from the WebP tools:

```bash
npm run readme:images
```

The golden tests have pictures of their own:

```bash
cd app && flutter test --update-goldens test/goldens
```

They are made on Linux, like those of the CI.

## Continuous integration

Every push to `main` and every pull request is checked, analysed and tested. A push to `main` also publishes the image for `amd64` and `arm64` as `:latest`.

## Releases

Releases follow [Semantic Versioning](https://semver.org) and are listed in the [changelog](../CHANGELOG.md). To publish one:

1. Set the version in `package.json` with `npm version X.Y.Z --no-git-tag-version`.
2. Add its section at the top of the changelog, and commit.
3. Push a `vX.Y.Z` tag. The images `X.Y.Z` and `X.Y` are built from it.

The menu of the app shows the version that is running.
