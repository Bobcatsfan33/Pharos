# Limitations — the honest list

Pharos sells trust, so this file is part of the product, not an apology. It is the single
place that lists every component still operating as a **stand-in** or awaiting production
promotion evidence, what exists today, and the gate that retires the limitation.

Nothing here is hidden in a code comment and contradicted in the README. If you find a
Pharos claim — in the README, the docs, a PR description, or a demo — that this file or the
code does not back, that is a **P1 bug**; please file it.

What is **not** on this list is genuinely implemented and tested: the single-transaction
verdict-and-seal invariant, hash-chained evidence with genesis-to-head verification,
offline third-party verification from the published keyset, WORM (S3 Object Lock) storage,
Postgres RLS multi-tenant isolation under a `NOBYPASSRLS` app role, the engineered
fail-open / fail-closed deadline behavior, and the CI gate that fails the build if
integration tests skip. Those claims stand.

Task IDs below reference [`docs/internal/prototype-roadmap.md`](internal/prototype-roadmap.md) and the enterprise engineering
roadmap.

---

## 1. Transformer judges are wired for production but not yet approved production models

> **Tracking issue:** [#36](https://github.com/Bobcatsfan33/Pharos/issues/36)

**Today:** Pharos has two explicit serving postures. Local development defaults to the
bag-of-words logistic baseline in
[`packages/judge/src/model.ts`](../packages/judge/src/model.ts). Production configuration
requires `PHAROS_JUDGE_PROVIDER=onnx`; API startup fetches or reads all three transformer
artifacts, verifies their committed SHA-256 identities, constructs every CPU inference
session, and refuses to listen if any model is missing, corrupt, or misidentified. The
cascade and policy dry-run route both use the async polymorphic registry, so there is no
linear fallback hidden behind the production configuration.

**Measured (honest baseline):** the eval harness (S5) quantifies exactly how weak the linear baseline is —
see **[docs/benchmarks/judge-evals.md](benchmarks/judge-evals.md)**. PR-AUC 68–77%; clean recall
58–99%; but **every base64/rot13-obfuscated positive is missed (adversarial recall 0%)**, and on
two concerns the judge over-flags compliant near-misses (hard-negative FPR up to 83%). Operational
precision is far below the balanced-eval figure once base rates are applied (e.g. ~0.4% adjusted
precision at 0.1% prevalence). These are real numbers with 95% intervals and negative-control
floors — the baseline the transformer judges must beat at the frozen operating points.

The ONNX system evaluation proves serving/parity and exposes a serious known limit:
encoded/OOD input is conservatively over-flagged at the current threshold. One live
encoding evaluation is not a production efficacy approval.

Dynamic-int8 output is not cross-architecture deterministic: the same FINRA artifact produced
`0.7469` on macOS ARM and approximately `0.2287` on Linux x64 for one Spanish parity case. Pharos
therefore refuses production outside the explicitly qualified `onnxruntime-node@1.20.1/linux-x64`
target and seals `judgeRuntime` with every Tier-3 verdict. A weekly/path-triggered CI job proves
same-host Python/Node parity at `1e-4`. Cross-architecture promotion requires a separate model
qualification; it is not inferred from the content hash.

**Remaining production promotion:** independent representative and adversarial evaluation
for all three concerns, approved prevalence-adjusted operating points, OOD calibration,
independent approval of the restricted-preproduction model cards and version-pinned reference
distributions, a completed drift alert/rollback exercise, and a sustained customer-topology
latency/load run. The runtime already exports privacy-safe bounded score/drift metrics and
production fails closed when an exact active model lacks an approved profile; no reference
distribution is fabricated from the unrelated linear baseline. Until the external promotion
evidence passes, the transformer release remains pre-release and the enterprise deployment
decision remains not approved.

Related: [decision-cascade.md](decision-cascade.md), [benchmarks/latency.md](benchmarks/latency.md).

## 2. The ONNX latency benchmark has not passed the production throughput gate

> **Tracking issue:** [#37](https://github.com/Bobcatsfan33/Pharos/issues/37)

**Today:** the benchmark loads all three hash-verified ONNX judges by default, and the old p99
3.7ms / approximately 5,400 verdicts/sec linear-model headline has been retired. The committed
Apple-M2 engineering reference stayed within 800ms p99 at concurrency 2 but produced only about
8 verdicts/sec. A saturation diagnostic at concurrency 16 exceeded the deadline and exercised the
fail-mode path. This is honest per-host capacity evidence, not a production topology claim.

**Production:** select and load-test the real Linux CPU/memory/replica topology, including cold and
warm behavior, back-pressure, a sustained aggregate 1,000 verdicts/sec run, and an observed
deadline/rollback exercise — roadmap task **S7-T1**. The required horizontal capacity must be
measured rather than extrapolated from a developer laptop.

## 3. KMS: production requires AWS KMS; local KMS remains a development default

> **Tracking issue:** [#34](https://github.com/Bobcatsfan33/Pharos/issues/34)

**Today:** an **AWS KMS `SigningProvider` is implemented** (S3-T1,
[`packages/core/src/signing/awsKms.ts`](../packages/core/src/signing/awsKms.ts)) —
`ECC_NIST_P256` / `ECDSA_SHA_256` (AWS KMS has no Ed25519), producing `ecdsa-p256` published
keys that offline verification handles alongside Ed25519. Set `PHAROS_KMS_PROVIDER=aws-kms`
plus `PHAROS_KMS_AWS_REGION` (credentials from the standard AWS chain), and pre-provision one
customer-managed CMK per tenant at the derived alias documented in
[`deploy/INSTALL.md`](../deploy/INSTALL.md) ("Provisioning signing keys"). Key binding is
explicit: an absent key fails closed naming the alias to provision, rather than silently minting
a CMK under the AWS default key policy. The provider passes
the shared `SigningProvider` conformance suite and `pnpm demo:durability --verify` runs
end-to-end under it; the "refuses to boot" placeholder is gone.

The **local-development default remains `local-kms`** (Ed25519 in a passphrase-encrypted on-disk
keystore, [`keystore.ts`](../packages/core/src/signing/keystore.ts)) — appropriate for dev and
self-hosted evaluation, but not an HSM boundary. Entries use AES-256-GCM with a per-entry scrypt
salt, the key identity is authenticated, directory/file modes are enforced as `0700`/`0600`, and
the default lives outside the checkout. The passphrase is still a workstation secret: source it
from an OS keychain or local secret manager and back it up separately from the encrypted files.
`PHAROS_ENV=prod`, the Helm production chart, and the production Compose deployment fail closed
unless `aws-kms` is selected without an endpoint override. KMS-unreachable signing is fail closed
behind a bounded circuit breaker; the operational rotation and outage procedures are documented
in the KMS runbook.

**Portability surface:** `RemoteKms` now implements the same signing contract through an injected,
namespace-bound transport for Vault Transit, Azure Key Vault, and GCP KMS. It preserves the
private-key boundary and supports ensure, rotate, sign, verify, and public-key publication.
The adapter is tested with a hermetic transport, but cloud-specific authentication, availability,
private networking, and provider conformance remain deployment responsibilities. The packaged API
startup configuration and Helm production profile still select AWS KMS; they do not yet instantiate
those remote transports automatically. Therefore this expands the BYOK/HYOK integration seam but
does not claim three additional qualified production deployments.

## 4. Trusted-time anchoring: real RFC 3161 supported; `local` is the default for hermetic dev

> **Tracking issue:** [#35](https://github.com/Bobcatsfan33/Pharos/issues/35)

**Today (S4-T1 landed):** anchoring supports a **real RFC 3161 TSA**
([`packages/evidence/src/rfc3161.ts`](../packages/evidence/src/rfc3161.ts)) selected via
`PHAROS_TSA_PROVIDER=rfc3161` + `PHAROS_TSA_URL`. Pharos builds the `TimeStampReq` (DER/ASN.1
via `pkijs`/`asn1js`, not hand-rolled), stores the full DER `TimeStampToken`, and verifies it
fully offline. Production also requires `PHAROS_TSA_CERT_SHA256`, obtained independently from
the contracted TSA, so an embedded certificate is not allowed to establish its own trust. The
default provider remains **`local`** only for hermetic local development.

Production configuration and manifests fail closed without RFC 3161, HTTPS, an approved
certificate pin, and a nonzero anchoring interval. Scheduled per-tenant anchoring and
missing/stale-anchor warnings are implemented. **Remaining:** contracted TSA onboarding,
pin-rotation approval, and legal validation are deployment-specific human gates.

## 5. The policy compiler is a constrained-grammar compiler (v1), not a natural-language compiler

> **Tracking issue:** [#39](https://github.com/Bobcatsfan33/Pharos/issues/39)

**Today:** [`packages/policy/src/compiler.ts`](../packages/policy/src/compiler.ts) is a
**constrained-grammar compiler**: a line-oriented grammar of roughly five plain-English
patterns (block/escalate promissory or PHI language; block/escalate/modify a subject over an
amount; require human review for a subject; block/escalate a subject when a field contains a
phrase). Anything outside those patterns is returned as `unparsed` for a human to encode.
It never auto-activates — output is candidate rules requiring approval and a dry-run.

Pharos also imports explicit portable OPA evaluated-JSON and Cedar JSON interchange profiles into
the canonical policy IR, preserves citations/source digests, and signs promotion bundles. This is
standards interoperability without pretending to parse arbitrary Rego source or the complete Cedar
language.

**Production:** broader authoring, complete upstream-language semantic coverage, and continuous
compatibility testing against OPA/Cedar releases remain future work. This is a labeling and scope
correction, not a defect: the lifecycle (compile → dry-run → shadow → active → rollback), portable
interchange, signing, and impact analysis are genuinely implemented and tested.

## 6. Generic HTTP delivery is exactly-once only when the upstream honors idempotency

> **Tracking issue:** [#38](https://github.com/Bobcatsfan33/Pharos/issues/38)

**Today:** S8-T1 is implemented. `PostgresHeldRequestStore` encrypts the complete held
request with AES-256-GCM under an HKDF-derived tenant key, binds its tenant and escalation
id as authenticated data, enforces a 1 MiB cap, applies Postgres RLS, and leases delivery so
two gateway replicas cannot race. The production server refuses to start without Postgres
and the externally supplied master key. The integration test parks a request, replaces the
gateway process, verifies the database holds no plaintext, proves a different tenant cannot
acquire it, and resumes from a fresh instance.

**Duplicate resume is rejected** ([`integration.gateway-duplicate-resume.test.ts`](../test/integration.gateway-duplicate-resume.test.ts)),
across all three shapes: a sequential re-resume of a delivered continuation (`404`, the
successful delivery removed the row), a second resume issued at a *different* replica
(proving the guard is in Postgres, not process memory), two replicas racing recovery
(exactly one `200`, the loser refused), and an overlapping retry arriving mid-delivery
(`409`, distinct from `404` — the continuation exists, delivery is in progress). Exactly-once
rests on two independent gates and both are pinned: the held-request lease, and the
server-side `claimResume` (`resumed_at IS NULL`), which refuses a second authorization even
to a caller that bypasses the lease entirely.

Durable runtimes may supply a stable `claimId`. Pharos then lets that same identity reclaim
ownership after a crash while refusing every different identity. Pharos Runtime combines
this with its serialized run lease and effect ledger, closing the approval-to-execution loss
window for runtime-managed steps. Reusing one identity concurrently without a runtime lease is outside the
claim protocol and can still duplicate work.

**Protocol limit:** the Pharos claim is an atomic **at-most-once authorization**, not a
distributed transaction with an arbitrary HTTP target. A crash after the target commits but
before the gateway records completion creates an ambiguous outcome. Recovery sends the
stable `Idempotency-Key: pharos-escalation-{id}` header, so an upstream that persists and
honors idempotency keys executes exactly once. An upstream that ignores the header can still
duplicate on that narrow failure boundary; claiming otherwise would be false.

**Conformance gate:** the production gateway now refuses to start unless
`GATEWAY_IDEMPOTENCY_PROBE_PATH` is configured and passes
`pharos-idempotency-conformance-v1`. Pharos sends the same unique key and body twice; the
endpoint must report one execution and one stable result, and mark only the second response
with `X-Idempotency-Replayed: true`. The endpoint must use the same durable idempotency
implementation as the governed side-effect routes. This proves the configured endpoint's
observable contract; it cannot prove that a connector owner has wired a different route to
the same store.

**Remaining:** header/body fidelity and multi-target routing remain **S8-T2, S8-T3**.
Held-request encryption now uses a versioned key ring and an online,
tenant-scoped re-encryption job. Rotation is not automatic: operators must run and verify
the expand → activate → re-encrypt → contract runbook for every tenant before removing an
old key. A delivering row is intentionally skipped until its lease completes or expires.

## 7. Pharos does not terminate TLS — the host owns the front door

> **Tracking issue:** [#76](https://github.com/Bobcatsfan33/Pharos/issues/76)

**Today:** the API container listens on plain HTTP and does not implement TLS or mTLS
in-process. That is deliberate, not an omission: terminating TLS in the app would put
certificate lifecycle, cipher policy, renewal, and client-certificate verification inside
the process whose job is deciding and sealing verdicts, and would duplicate infrastructure
every serious deployment already runs.

**What Pharos owns.** The Helm chart refuses to render a production deployment unless a
terminator is *declared*. Either `ingress.enabled=true` renders the reference Ingress —
forced SSL redirect, `ssl-protocols` floor of TLS 1.3, HSTS with `includeSubDomains`, and
optional mTLS that verifies client certificates before any request reaches Pharos — or
`ingress.externalTerminator` names the component that terminates instead (mesh, cloud LB,
external gateway). TLS 1.2 is permitted only with an annotation naming who accepted it.
CI asserts the rendered manifest carries this posture and that an undeclared terminator
fails the render. The application independently requires `PHAROS_TLS_TERMINATOR` in production
and warns at boot when any other environment binds a non-loopback listener without it.

**What the host owns, and what that means.** Certificate issuance and rotation, the private
key for the serving certificate, the client CA for mTLS, and the correctness of the network
path between the terminator and the pod. **Pharos cannot verify at runtime that the declared
terminator is actually in front of it** — a cluster that deletes the Ingress after install,
or routes around it, will serve cleartext and the application will not know. The chart makes
the requirement explicit and unskippable at deploy time; it cannot make it self-enforcing at
runtime. Treat the terminator as part of your trust boundary and monitor it as such.

**Consequence for the SDKs:** `http://localhost:4000` defaults are development-only. Point
production clients at the terminator's HTTPS endpoint; both SDKs use standard
`fetch`/`urllib` with certificate verification enabled by default.

## 8. The structural judge abstains unless the host supplies the facts; routing decides which models run

**Today:** Workstream D1 added a deterministic structural judge to Tier 3
([`packages/judge/src/structural.ts`](../packages/judge/src/structural.ts)) and routes the
content models by action type ([decision-cascade.md](decision-cascade.md#the-judge-panel-d1-routing-structural-checks-concurrency)).
Two of its four checks depend on facts Pharos does not yet collect on its own: the
payload-schema check needs a registered JSON-schema subset for the action type, and the
plan-conformance check needs the allowed next steps of the current plan. Both arrive through
the cascade's `contextFor` hook; **the served API does not yet populate it**, so over
`POST /v1/actions` those two checks abstain on every action today. The mandate-scope check
fires when a mandate declares `limits.actionTypes` or — since #300 — when a verified
MandateToken is present, in which case the token's effective scope governs (it is the narrower,
and therefore the enforced, authority); the blast-radius check fires only when
the payload carries an amount or currency; it does not second-guess the declared
reversibility, which is a statement about the world rather than about the payload. An abstention leaves no citation and no signal in the sealed record — only the
`3/structural` timing key shows the judge ran — so the absence of a structural citation is
not evidence that the payload matched a schema or the plan.

The "allowed plan derived from the causal evidence graph" the handoff describes is not
derived yet; D1 ships the check and the contract, not the derivation.

**Routing is a coverage change.** Under the default `PHAROS_JUDGE_ROUTING=strict` the FINRA
promissory and PHI models score communications and disclosures, and the funds model scores
funds movement. Promissory language inside a `crm.update` note is therefore not scored by the
FINRA model. That is the intended Workstream D1 behaviour, and it is what makes the no-model
path fast, but a tenant whose risk lives in action types outside the default bindings must
bind packs to those types or run `PHAROS_JUDGE_ROUTING=all`.

**Gate:** the served API populates tenant context (registered action schemas, a plan source)
and an integration test exercises both checks end to end; the plan derivation from the
evidence graph lands with the later judgement-family workstreams. Nothing in this entry
promotes a judge or changes entry 1 or 2.

---

## 9. MandateToken: offline verifiers cannot see revocation; local allow is optimistic; resources are carried, not enforced

**Today:** Workstream A added portable, attenuable mandates
([`packages/core/src/mandate-token/`](../packages/core/src/mandate-token/), ADR 0007). Three
things an honest reader should know.

- **Revocation is server-side only.** `verifyMandateToken` proves signatures, chain position,
  narrowing, and expiry from the published key alone. It cannot know that the stored mandate
  was revoked after the token was minted. The server checks that at submit time and seals
  `mandate-revoked`; an SDK or gateway holding only the keyset will still consider such a token
  valid until it expires. Keep token lifetimes short where revocation latency matters.
- **`localAllow` is an optimistic decision, off by default.** When a tenant turns it on, the SDK
  allows a reversible, zero-amount, in-scope action locally from the token and submits the same
  request behind it. The sealed server verdict is authoritative and Tier 2/3 may disagree; the
  SDK reports divergence (`local-verdict-diverged`) but the side effect may already have run.
  That is the trade the handoff describes, and it is the tenant's to make.
- **Resources narrow but are not yet bound to the payload.** A token's `scope.resources` is
  verified to only narrow and is sealed in `effective`, but no Tier-1 rule and no structural
  check maps an action's payload to a resource identifier yet, so an in-scope action type
  against an out-of-scope resource is not blocked by the token. Action types **are** enforced,
  at Tier 1 (`mandate-token-scope`, which blocks and short-circuits) and, since #300, in the
  structural judge's `structural.mandate-scope` check, which reads the token's effective scope
  rather than abstaining. The two agree by construction; Tier 1 is reached first, so the
  structural check is the one that appears in the sealed record for actions Tier 1 admits.

**Also true:** the structural judge does not read tokens (its mandate-scope check sees the
token-derived binding's `limits`, which carry no action types by design); the follow-up for
Workstream D3 is filed. Throughput in
[latency.md](benchmarks/latency.md#tier-1-mandate-token-path-workstream-a) is Tier-1-only on one
process and says nothing about the judges.

**Gate:** a resource-binding rule with a documented payload convention; a revocation
distribution the offline verifier can consult (a signed revocation list in the keyset, or
short-lived tokens as policy); D3 deciding how judges consume `effective`.

---

## 10. Embedded mode (SQLite + local files) is an on-ramp, not a retention tier

> **Tracking issue:** none — this is a design posture, not a gap to close. It is listed so the
> zero-infrastructure path can never be mistaken for the production one.

**Today:** `PHAROS_STORAGE_BACKEND=embedded` runs the whole control plane with nothing but
Node ≥ 22.13: operational state and chain heads in one SQLite file (`node:sqlite`, no native
build), every sealed record also written as a content-addressed file under
`PHAROS_DATA_DIR/evidence/`, and rate-limit counters in process memory
([`packages/storage/src/embedded/`](../packages/storage/src/embedded/)). The verdict-and-seal
invariant holds exactly as on Postgres: the record file is written and fsynced, the row
inserted, the head advanced, and the idempotency key claimed in **one SQLite transaction**;
a file-write failure rolls the append back and no verdict is returned. The same storage
conformance suite runs against both backends, and the chain verifies offline with the
published keyset in the same way.

**What it guarantees:** durability across restarts; tamper-**evidence** (an edited record file
fails verify-on-read; a deleted one is reported as missing evidence by `reconcileEvidence`;
the hash chain and seals expose any change to the operational copy); offline third-party
verification from an exported bundle.

**What it does NOT guarantee, and must never be described as providing:**

- **WORM / retention.** Anyone with write access to the data directory can delete or replace
  files and rows. Nothing enforces write-once semantics independently of Pharos. Retention
  guarantees require the Postgres + **S3 Object Lock (COMPLIANCE mode)** path, whose bucket is
  asserted at boot to have Object Lock enabled.
- **Database-level tenant isolation.** SQLite has no roles or row-level security; the
  application-layer tenant filters are the only control. Postgres adds RLS under a
  `NOBYPASSRLS` role as a backstop.
- **Multi-instance rate limits.** Counters are per process. Redis is the production counter
  store.
- **Key custody.** With no `PHAROS_KMS_KEYSTORE_PASSPHRASE` set, embedded mode generates a
  random passphrase into `PHAROS_DATA_DIR/keystore.passphrase` (mode 0600) so the on-ramp needs
  zero configuration. The passphrase then lives beside the keystore it protects — a
  development posture. Set the variable from a keychain or secret manager to opt out; use AWS
  KMS for production.

`PHAROS_ENV=prod` refuses the embedded backend outright, and every surface that reports the
backend (`/healthz`, the startup log, the CLI) reads these facts from the backend's own
`EvidencePosture` rather than restating them.

## 11. The Claude Code hook governs tool calls before they run — within what a hook can see

> **Tracking issue:** none — a scoping statement for `pharos hook claude-code`.

**Today:** `pharos init --claude-code` installs a `PreToolUse` hook for `Bash`, `Write`,
`Edit`, `MultiEdit`, `NotebookEdit`, `Read`, and every `mcp__*` tool. Each call is mapped to
an action (`shell.exec`, `file.write`, `file.read`, `mcp.<server>.<tool>`), evaluated against
the project's packs, and **sealed to the local embedded chain before Claude Code learns the
answer** — a denied call is evidence too. `block` → `deny` (which Claude Code honours even
under `--dangerously-skip-permissions`), `escalate` → `ask` with the cited rule, `allow` →
no decision by default so Claude Code's own permission rules still apply.

**What it does not guarantee:**

- **Coverage is the hook's, not Pharos's.** A user can edit `.claude/settings.json`, run
  Claude Code outside the project, or use a tool the matcher does not name. Pharos records
  what it was asked about; it cannot prove it was asked about everything.
- **It sees the call, not the effect.** `PreToolUse` carries the command string or file path;
  Pharos does not observe the tool's output or what the command did once allowed. A
  `PostToolUse` record is future work.
- **String rules.** The `coding-agent-safety` pack matches command text and paths with
  `contains`/`startsWith`; obfuscated or aliased commands (`$(echo rm) -rf /`) are not
  understood. It is a safety net with cited reasons, not a sandbox.
- **Fail closed, visibly.** Malformed hook input, no `pharos.yaml` in scope, or a failed seal
  exit 2 — the call is blocked and Claude is told why — rather than silently allowing.
- **Latency and the `npx` form.** The installed command is `npx -y @getpharos/cli hook
  claude-code`; the first call downloads the package, later calls take a few hundred
  milliseconds (platform open + seal) each. The transcript under `examples/claude-code/`
  used the locally built bundle for the same reason.
- Embedded storage posture applies (§8): tamper-evident, offline-verifiable, not WORM.

## 12. There is no registry install path: npm and PyPI are not distribution channels here

**What is true as of 2026-12-15.** This is a deliberate posture, not a backlog item, so it is
recorded as a limitation rather than a gap. Distribution is GitHub Releases, GHCR images and
OCI Helm charts. Every registry publish is opt-in and switched off.

- **The CLI ships as a signed binary, and that path works today.** `curl | sh` through
  [`scripts/install.sh`](../scripts/install.sh) resolves the latest release, verifies
  `SHA256SUMS` against its keyless Sigstore bundle, and installs without sudo. Four platforms
  are built per `v*` tag and smoke-tested by `installer-smoke` on four runners, which also
  publishes the measured init+demo+verify time. Homebrew installs the same binary.
- **`npm install @getpharos/cli` does not work and is not meant to.** The package has never
  been published, the README no longer offers an `npx` path, and the published npm tarball is
  a release asset for people who want to vendor it, not a registry artifact.
- **The one stale registry artifact is `@getpharos/sdk@0.2.0`.** It is real, installs clean,
  and predates the single-schema-source change, so it has no `@getpharos/pdp-spec` dependency.
  Anyone who runs `npm install @getpharos/sdk` today gets that older version rather than
  0.3.x. The current SDK is on the release as a tarball. Publishing 0.3.x would need
  `@getpharos/pdp-spec` published first, and the first publish of a new npm name cannot come
  from CI under the no-tokens posture, because npm attaches a trusted publisher to a package
  that already exists ([npm/cli#8544](https://github.com/npm/cli/issues/8544)).
- **The Python runtime installs from git, not PyPI.** `pharos-runtime` is not a name we own
  there, and `keel` on PyPI belongs to an unrelated project, so both the runtime README and the
  Quickstart install by git subdirectory. `getpharos` on PyPI is ours and current.
- **Air-gapped users take the release assets.** Both wheels, both sdists and all four npm
  tarballs are attached to each release under one cosign-signed manifest, so
  `pip install ./pharos_runtime-*.whl` works from an internal mirror with no registry at all.

One defect to know about: **`getpharos-cli-0.3.0.tgz` on the v0.3.0 release is empty** — 7 KB of
`package.json`, `README.md` and `LICENSE` with no code, because the CLI was packed before it was
built ([#404](https://github.com/Bobcatsfan33/Pharos/issues/404)). v0.3.1 supersedes it, and
both release surfaces now re-download what they published and fail if any tarball carries no
compiled output. The v0.3.0 binaries, images and other tarballs are unaffected and verified.

Tracked as [#344](https://github.com/Bobcatsfan33/Pharos/issues/344). Delete this section if
registry publishing ever becomes the distribution plan again.

---

*Maintenance: when a roadmap task above lands, delete its entry here (and the corresponding
caveat in the README/docs) in the same PR — an honest list is only honest if it shrinks as
the code catches up.*
