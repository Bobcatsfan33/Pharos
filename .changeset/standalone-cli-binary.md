---
"@getpharos/cli": minor
---

Ship `pharos` as a self-contained executable. `packages/cli/build-standalone.mjs` compiles the
existing bundle with `bun build --compile` and embeds the policy packs and judge models, so the
CLI runs with no Node, no npm and no network. Four platforms are built per `v*` tag and attached
to the GitHub Release under a cosign-signed `SHA256SUMS` with build provenance;
`scripts/install.sh` verifies before installing and never uses sudo.

The embedded assets are located through a `PHAROS_STANDALONE_ASSETS_DIR` override that is
honoured **only** when the module URL is inside Bun's embedded filesystem, so the variable
cannot redirect packs or models in a normal install.

This is the embedded on-ramp. The Postgres, S3 and KMS backend and the ONNX judges remain on the
container and Helm paths.
