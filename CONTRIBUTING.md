# Contributing

## Setup

```bash
pnpm install
pnpm build        # all packages
pnpm test         # all packages
pnpm typecheck
```

Node 22+ and pnpm 10 (`corepack enable` picks the version from package.json).

## Building the extension from source

Until holt is in the Chrome Web Store, and for working on it, load your own
build:

1. Build it: `pnpm install`, then `pnpm --filter @holt/extension build`
   (writes `packages/extension/dist` and checks the manifest).
2. Open `chrome://extensions` and turn on **Developer mode** (top right).
3. Click **Load unpacked** and pick `packages/extension/dist`.
4. Pin the holt icon to the toolbar (puzzle-piece menu → pin). Clicking it
   opens holt's menu, and it is the recording indicator.

After a rebuild, click the reload arrow on holt's card in
`chrome://extensions`; the side panel reloads with it. The welcome tab
opens only when holt is first installed in a profile, not when you reload.

An unpacked build gets its own extension ID (not the store's), which
matters if you pin `allowedExtensionIds` in a server config (see
[the server README](packages/server/README.md#configuration)). To update
it, pull, rebuild and reload. The extension README has the
[build commands and outputs](packages/extension/README.md#building-from-source).

## Day-to-day

Two terminals:

```bash
pnpm --filter @holt/extension dev     # rebuilds dist/ on change
pnpm --filter @holt/example-vite-app dev
```

Load `packages/extension/dist` once as an unpacked extension (see
[above](#building-the-extension-from-source)). After a rebuild, hit the
reload icon on the extension card; the side panel reloads with it.

Nothing to configure for the example app: the plugin mounts the API on the
Vite origin and the extension auto-detects it on that page.

Every other page falls back to the standalone server on port 4848. To run
that one from this repo against some project:

```bash
pnpm start:server ../some-project        # builds, then runs the CLI in that dir
pnpm start:server ../some-project --port 4949
```

The server writes sessions into the directory it runs from, which is why the
script takes a project directory. Note that `pnpm dev:server` does *not*
start a server; it is `tsup --watch` and only rebuilds `packages/server/dist`
while you edit server code (pair it with `start:server`, or restart the
latter, to pick up changes). In a project that has the package installed,
`npx holt` is the equivalent of `start:server`; without an install use
`npx @velvet-thunder/holt` (plain `npx holt` would fetch the unrelated `holt`
package from the registry).

## Checks that run in CI

CI ([ci.yml](.github/workflows/ci.yml)) runs typecheck, build and unit tests
on Linux (Node 22 and 24), the server's tests on Windows and macOS, the
Vite compatibility matrix, the extension smoke test, and the end-to-end
test. [docs/TESTING.md](docs/TESTING.md#what-ci-runs) has the full table.
The server package must keep **zero runtime dependencies** (`check-pack`
enforces it).

Run `pnpm --filter @holt/extension e2e` locally before pushing changes to
the extension's worker, offscreen document or the protocol: it is the only
test of the real capture flows, and a local failure is quicker to debug.

## Releasing

Two things are released, independently: the server, `packages/server`
(`@velvet-thunder/holt`), to npm, described here; and the extension to the
Chrome Web Store, described in the next section. Server releases are
published by [the Release workflow](.github/workflows/release.yml), never
from a laptop: the package sets `publishConfig.provenance`, which needs the
OIDC identity of a CI run, so a local `npm publish` fails.

To release, bump `version` in `packages/server/package.json` (and nothing
else; the server reads its version from there), move the `Unreleased`
notes in [CHANGELOG.md](CHANGELOG.md) under a heading for that version, and
merge to `main`. On
every push to `main`, the workflow checks whether npm already has that
version. If not, it runs `pnpm typecheck`, `pnpm build`, `pnpm test` and
`check-pack`, publishes with provenance, and tags the commit `v<version>`.
A prerelease version (`0.2.0-beta.1`) is published under the `next`
dist-tag instead of `latest`. The workflow can also be started by hand from
the Actions tab (`workflow_dispatch`).

The workflow authenticates with npm trusted publishing: on npmjs.com, the
package's Settings → Trusted Publisher names GitHub Actions, `eric435/holt`,
workflow `release.yml`. No npm token is stored in the repository.

The very first publish of a new package can't use trusted publishing yet,
so for that one the workflow uses an `NPM_TOKEN` repository secret if it
exists: a **granular** npm token with read and write permission for the
`@velvet-thunder` scope only, "Bypass 2FA" ticked, and a short expiry. Once
the package exists, set up the trusted publisher, delete the secret, revoke
the token, and set the package's Publishing access to "Require two-factor
authentication and disallow tokens".

## Releasing the extension

The extension is uploaded to the Chrome Web Store by hand; CI builds and
checks the zip. The first submission (listing text, privacy answers,
screenshots) is walked through in
[docs/chrome-web-store.md](docs/chrome-web-store.md). For every release:

1. **Bump the version** in `packages/extension/package.json`, the only
   place it lives (`build.mjs` writes it into `dist/manifest.json`). Chrome
   versions are dot-separated integers only, and each upload must be higher
   than the one in the store. Note the change in
   [CHANGELOG.md](CHANGELOG.md) and merge to `main`.
2. **Build the zip:** run
   [Extension release](.github/workflows/extension-release.yml) from the
   Actions tab on `main`. It tests, packages, smoke-tests, uploads the zip
   as an artifact and tags the commit `extension-v<version>` (tick
   `dry_run` to try it without tagging). Locally, `pnpm package:extension`
   writes the same reproducible zip to `packages/extension/release/`.
3. **Download** the `download-holt-extension-<version>` artifact from the
   run's page and unzip it once to get `holt-extension-<version>.zip`
   (Safari may do this for you). Upload that zip as it is, without
   unpacking or re-compressing it: the Web Store needs `manifest.json` at
   the zip's root. Upload it in the
   [developer dashboard](https://chrome.google.com/webstore/devconsole)
   under Package → Upload new package, then Submit for review.

If a review is rejected, fix it, bump the version again (the rejected one
already has its tag) and rerun the workflow. Automating uploads through the
Web Store API is sketched in a commented-out step at the end of
`extension-release.yml`.

**Extension and server versions are independent.** The protocol between
them has its own `PROTOCOL_VERSION` in `packages/shared`: bump it only for
breaking changes (see docs/ARCHITECTURE.md), prefer additive changes, and
release the server first when both change.

## Where things go

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). The short version: the
wire format lives in `packages/shared` and nowhere else; the server never
trusts a client-supplied path; the extension's worker registers every
listener synchronously at the top level.
