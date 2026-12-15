# @getpharos/cli

## 0.3.1

### Patch Changes

- Ship the compiled CLI in the published tarball. `build:publishable` did not build
  `@getpharos/cli`, so `files: ["dist"]` matched nothing and the v0.3.0 release asset was 7 KB of
  `package.json`, `README.md` and `LICENSE` with no code in it. The build command now covers the
  CLI, the release rehearsal calls that one command instead of building the CLI separately, and
  the release fails if any published tarball carries no `package/dist/` entries.

## 0.3.0

From this release the CLI's version tracks the Pharos release tag rather than its own semver
line. `pharos --version` is the first thing a user runs after `curl | sh`, and the number it
prints has to match the release they downloaded and the `SHA256SUMS` they can verify against.
The Homebrew formula asserts that equality in its `test do` block, so a divergence is a build
failure rather than a cosmetic inconsistency.

0.2.0 was versioned by changesets and never released; its entry below is the content of this
release.

## 0.2.0

### Minor Changes

- 99c7a0e: Ship `pharos` as a self-contained executable. `packages/cli/build-standalone.mjs` compiles the
  existing bundle with `bun build --compile` and embeds the policy packs and judge models, so the
  CLI runs with no Node, no npm and no network. Four platforms are built per `v*` tag and attached
  to the GitHub Release under a cosign-signed `SHA256SUMS` with build provenance;
  `scripts/install.sh` verifies before installing and never uses sudo.
  
  The embedded assets are located through a `PHAROS_STANDALONE_ASSETS_DIR` override that is
  honoured **only** when the module URL is inside Bun's embedded filesystem, so the variable
  cannot redirect packs or models in a normal install.
  
  This is the embedded on-ramp. The Postgres, S3 and KMS backend and the ONNX judges remain on the
  container and Helm paths.

## 0.1.0

### Minor Changes

- 87840b9: `pharos run -- <command>` governs a shell command (verdict, record sealed before anything
  executes, then run / block with exit 2 / hold with exit 3) and `pharos serve` starts the Pharos
  API over embedded storage with an API key for the project tenant. Projects select their policy
  packs in `pharos.yaml`; `init` defaults to the new `coding-agent-safety` pack.
- 1a804ca: Introduce `@getpharos/cli` (bin `pharos`): `init`, `demo`, `log`, `verify`, `export` over the
  embedded backend — a sealed, verified chain with nothing installed but Node ≥ 22.13. The CLI is
  a single esbuild bundle of the workspace packages; the Postgres, Redis, S3 and KMS SDKs are
  now imported lazily by their own modules so the embedded path never loads them (behaviour on
  the Postgres path is unchanged; `createPool` is now async).
- 5d47b64: `pharos hook claude-code` — a Claude Code PreToolUse hook that governs every Bash, Write/Edit,
  Read and MCP tool call (block → deny, escalate → ask, allow → Claude Code's own rules), sealing
  each decision to the project's embedded chain before answering. `pharos init --claude-code`
  installs it into `.claude/settings.json`.

### Patch Changes

- 781eb1e: Qualify `onnxruntime-node@1.31.1` on linux-x64 and darwin-arm64 in the judge model manifest
  the CLI bundles. Measured, not assumed: all 28 records of the committed parity corpus return
  bit-identical probabilities to 1.30.0, with zero decision flips at the frozen 0.5 threshold
  (`docs/benchmarks/ort-1.31-requalification.md`). Without this the pinned runtime is one a
  production API refuses to start on.
