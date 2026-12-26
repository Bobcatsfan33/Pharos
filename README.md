<p align="center">
  <img src="docs/media/demo.svg" alt="pnpm demo: an agent's unmandated wire is escalated citing FINRA 3110, a mandated one is allowed, and the sealed evidence bundle verifies offline" width="860">
</p>

<h1 align="center">Pharos</h1>

<p align="center"><strong>Real-time policy verdicts for AI agents, with signed, hash-chained evidence of every decision.</strong><br>
<em>Pharos decides. Pharos proves.</em></p>

<p align="center">
  <a href="https://github.com/Bobcatsfan33/Pharos/actions/workflows/ci.yml"><img src="https://github.com/Bobcatsfan33/Pharos/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://www.npmjs.com/package/@getpharos/sdk"><img src="https://img.shields.io/npm/v/@getpharos/sdk?label=%40getpharos%2Fsdk&color=cb3837" alt="npm"></a>
  <a href="https://pypi.org/project/getpharos/"><img src="https://img.shields.io/pypi/v/getpharos?label=getpharos&color=3775a9" alt="PyPI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="Apache-2.0"></a>
  <a href="docs/roadmap.md"><img src="https://img.shields.io/badge/roadmap-next%203%20things-6b7280" alt="Roadmap"></a>
</p>

---

When an agent is about to do something consequential — move money, send PHI, push to a
protected branch, delete a record — Pharos answers two questions in one call.

**Can it?** A verdict — `allow`, `block`, `modify` or `escalate` — citing the rule clause it
relied on.
**What happened?** A signed, hash-chained record binding the action to its mandate, its
verdict and its blast radius, written in the *same transaction* and verifiable by anyone,
offline, later.

One pipeline, two outputs. An action can never be governed without being recorded, or
recorded without its governing context.

## Quickstart

One command, no Node, no npm, no clone, no Docker, no cloud account, no API key.

```bash
curl --proto '=https' --tlsv1.2 -fsSL \
  https://raw.githubusercontent.com/Bobcatsfan33/Pharos/main/scripts/install.sh | sh
pharos init && pharos demo
```

The installer resolves the latest release, verifies its `SHA256SUMS` against a keyless Sigstore
bundle bound to this repository's release workflow, and installs one self-contained executable
without ever calling sudo. Four platforms are built per release: linux x86\_64 and aarch64,
darwin arm64 and x86\_64.

<p align="center">
  <img src="docs/media/pharos-demo.svg" alt="pharos init && pharos demo: three governed actions sealed and the chain verified offline, with no infrastructure" width="860">
</p>

**`init` + `demo` + `verify` in 452 ms** on `ubuntu-24.04`, measured by CI against the release it
just published — 564 ms on `ubuntu-24.04-arm`, 619 ms on `macos-15`, 1028 ms on `macos-15-intel`
(v0.3.1, job `installer-smoke`). Install time is excluded on purpose: it is a ~45 MB download
whose duration belongs to the network, not to Pharos. `installer-smoke` runs this exact
quickstart on all four platforms for every release and fails if it stops working.

Prefer a container? Same three verdicts, same verified chain:

```bash
docker run --rm ghcr.io/bobcatsfan33/pharos-api:0.3.1 demo
```

The image is signed and carries an SBOM attestation, both verifiable with `cosign verify` and
`cosign verify-attestation` against `image.yml` at the release tag. It is published for release
tags only, and is currently **linux/amd64 only** — on arm64 add `--platform linux/amd64`
([#400](https://github.com/Bobcatsfan33/Pharos/issues/400)).

Or Homebrew, which installs the same signed binary:

```bash
brew tap bobcatsfan33/pharos
brew trust bobcatsfan33/pharos   # Homebrew 7 warns on untrusted third-party taps
brew install pharos
```

Then govern the things a coding agent actually does:

```bash
pharos run -- git push --force origin main   # BLOCK    cited cas-git-force-push-protected · exit 2
pharos run -- rm -rf build                   # ESCALATE held for a human, cited cas-rm-recursive · exit 3
pharos run -- pnpm test                      # ALLOW    runs — and the record was sealed first
pharos verify evidence-bundle.json           # every hash, signature, link and time anchor; exit 0 / 1
```

That path runs the **embedded** backend: SQLite plus content-addressed record files,
tamper-evident and offline-verifiable, **not WORM** — the honest label and its consequences
are in [LIMITATIONS §10](docs/LIMITATIONS.md#10-embedded-mode-sqlite--local-files-is-an-on-ramp-not-a-retention-tier).

### The production stack, locally

Postgres (row-level security) + S3 Object Lock (COMPLIANCE-mode WORM) + Redis + KMS + RFC 3161
trusted time, selected by one variable. Both backends run the same storage conformance suite
and the same offline verifier.

```bash
git clone https://github.com/Bobcatsfan33/Pharos.git && cd Pharos
pnpm install && cp .env.example .env
pnpm infra:up              # Postgres + Redis + MinIO (S3 WORM) + KMS emulator
pnpm demo                  # the funds-transfer story above
pnpm verify:bundle evidence-bundle.json   # verify it with no Pharos running
```

Prerequisites: Node ≥ 22, pnpm 10, Docker. First run spends most of its time pulling three
images; the commands themselves take seconds. The full walkthrough — including tampering with
the bundle and watching it fail — is in [docs/demo.md](docs/demo.md).

There is a `Makefile` wrapping these if you type `make` by reflex — `make setup up test demo
verify`, and `make help` for the rest. Every target delegates to the pnpm script of the same
name, so the two cannot drift.

## Use it from your agent

<table>
<tr><th>TypeScript</th><th>Python</th></tr>
<tr><td>

```ts
import { PharosClient } from "@getpharos/sdk";

const pharos = new PharosClient({ baseUrl, apiKey });
const { verdict, record } = await pharos.submit({
  tenantId: "acme",
  action: { type: "payment.transfer",
            agentId: "treasury-bot",
            payload: { amount: 30_000 } },
  liability: {
    mandate: null, oversightMode: "autonomous",
    blastRadius: { financialAmount: 30_000,
                   currency: "USD",
                   reversibility: "irreversible" },
    modelMetadata: null,
  },
});
if (verdict.decision === "block")
  throw new Error(verdict.ruleCitations[0]?.description);
// record.seal.contentHash is permanent, signed evidence.
```

</td><td>

```python
from pharos_sdk import PharosClient

pharos = PharosClient(base_url=base_url, api_key=api_key)
result = pharos.submit(
    tenantId="acme",
    action={"type": "payment.transfer",
            "agentId": "treasury-bot",
            "payload": {"amount": 30000}},
    liability={"mandate": None,
               "oversightMode": "autonomous",
               "blastRadius": {"financialAmount": 30000,
                               "currency": "USD",
                               "reversibility": "irreversible"},
               "modelMetadata": None},
)
if result["verdict"]["decision"] == "block":
    raise RuntimeError(
        result["verdict"]["ruleCitations"][0]["description"])
```

</td></tr>
</table>

Both SDKs honour the verdict deadline, retry transient failures, and apply a **local
fail-mode** when Pharos is unreachable: reversible work fails open, irreversible work fails
closed.

**Works with**

| | |
|---|---|
| Frameworks | LangChain / LangGraph · OpenAI Agents · Anthropic SDK · CrewAI · Microsoft Agent Framework — one wrap call each, one conformance contract ([docs](docs/sdks-and-integration.md)) |
| MCP and tools | Governed MCP tool calls, credential grants and governed connector effects ([docs](docs/capability-platform.md)) |
| No code at all | An HTTP egress gateway that governs an agent importing nothing ([docs](docs/sdks-and-integration.md#zero-code-gateway)) |
| Policy | Citation-level packs (FINRA, HIPAA) as JSON, a constrained-grammar compiler, OPA and Cedar interchange, signed policy bundles ([docs](docs/regulation-packs-and-policy.md)) |
| Standards | The open [PDP specification](docs/spec/pdp-v1.md) with a conformance suite and published [JSON Schema](packages/pdp-spec/schema/pdp-v1.schema.json) |
| Execution | **Pharos Runtime** — durable, governed execution in Python: every step gets a verdict, escalation is a zero-compute pause, runs resume after a crash and replay byte-identically ([docs](docs/runtime.md)) |

## How it works

```mermaid
flowchart LR
    A["Agent<br/><i>any framework</i>"] -->|SDK or gateway| B
    subgraph decide ["DECIDE — one call"]
        direction TB
        B["Tier 1<br/>deterministic rules<br/><i>mandates, limits</i>"] --> C["Tier 2<br/>statistical risk"]
        C --> D["Tier 3<br/>judge panel<br/><i>structural + content models</i>"]
    end
    D --> E{"Verdict<br/>allow · block<br/>modify · escalate"}
    E -->|same transaction| F["Sealed ActionRecord<br/><i>hash + signature</i>"]
    subgraph prove ["PROVE — evidence that outlives the request"]
        direction TB
        F --> G[("Hash chain<br/>genesis → head")]
        G --> H[("WORM storage<br/>S3 Object Lock")]
        G --> I["RFC 3161<br/>trusted-time anchor"]
    end
    H --> J["Offline verification<br/><i>no Pharos required</i>"]
    I --> J
```

- **Decide.** A deterministic Tier 1 (mandates, limits, packs) short-circuits most actions.
  Tier 2 scores statistical risk. Tier 3 is a panel of typed judges — a model-free structural
  judge on every action, content models only for the action types their pack binds to — run
  concurrently under a hard deadline. On a deadline breach or a dependency fault, reversible
  actions fail open into async review and irreversible actions fail closed to a human.
- **Prove.** The verdict and the record come out of one database transaction. Records are
  canonicalised, hashed, signed (local Ed25519 in development; AWS KMS, Vault Transit, Azure
  Key Vault or GCP KMS through one `SigningProvider` interface), chained per tenant and
  written to WORM storage. Chain heads are anchored to an RFC 3161 timestamp authority.
- **Verify.** `pnpm verify:bundle` re-derives every hash, checks every signature against the
  published keyset, walks the chain and checks the anchor using `@pharos/core` alone — no
  database, no signer, no network.

[docs/architecture.md](docs/architecture.md) has the full map and the extension points.

## Status

Pharos is not a finished product, and says so in its own repository. What is listed as
working is covered by tests that run against real Postgres, Redis and MinIO; CI fails the
build if an integration test is skipped rather than run.

| | |
|---|---|
| **Works today, tested** | Verdict cascade · structural judge, routing and the parallel Tier-3 panel · sealing · hash chain · WORM · RFC 3161 anchoring · offline verification · TS and Python SDKs · framework middlewares · zero-code gateway · OPA/Cedar interchange · signed policy bundles · MCP and connector governance · approval policy · assurance promotion and rollback · Pharos Runtime |
| **Judges** | The content judges on the default local path are linear bag-of-words classifiers: fast, deterministic and defeated by paraphrase. Transformer judges are served and requalified on ONNX Runtime 1.30 but remain **restricted pre-production**; their [model cards](docs/model-cards/production-judges.md) list the evidence still missing. No judge is promoted. |
| **Latency** | Judge path for an action with no applicable model: 0.074 ms p99; the three-model tier runs in max, not sum. End to end with all three ONNX judges on a developer laptop: 597 ms p99 at ~8 verdicts/s, so the 1,000 verdicts/s production-topology gate is open. [Benchmarks](docs/benchmarks/latency.md). |
| **Every known gap** | [docs/LIMITATIONS.md](docs/LIMITATIONS.md) — the list is expected to shrink. |
| **What is next** | [docs/roadmap.md](docs/roadmap.md) |

## Repository

```
packages/core          ActionRecord schema, hashing, sealing, chain verify, signing-provider registry
packages/cascade       the tiered verdict engine and judge panel
packages/judge         structural judge, linear and ONNX content judges, judge-provider registry
packages/policy        rule evaluator, compiler, OPA/Cedar interop, packs/*.json
packages/evidence      claims packs, exports, TSA-provider registry (local, RFC 3161)
packages/storage       Postgres + S3 WORM + Redis — the transactional write path
packages/pdp-spec      the open PDP contract: zod schemas, JSON Schema, conformance suite
packages/sdk-ts        TypeScript SDK             sdks/python        Python SDK
packages/middleware    framework adapters         packages/connectors MCP + governed effects
services/api           Fastify ingestion API      services/gateway   zero-code egress gateway
runtime/python         Pharos Runtime (durable, governed execution)
apps/console           Next.js console
deploy/                Docker Compose and Helm — see deploy/INSTALL.md
```

## Docs

| | |
|---|---|
| [Architecture](docs/architecture.md) | How the pieces fit together, and where a new one goes |
| [Demo walkthrough](docs/demo.md) | The funds-transfer story, end to end, including tampering |
| [Decision cascade](docs/decision-cascade.md) | Tiers, the judge panel, routing, deadlines, fail-modes |
| [Evidence and sealing](docs/evidence-seal.md) | Chain, anchoring, redaction, claims packs |
| [Offline verification](docs/external-verification.md) | Verify a bundle with no Pharos infrastructure |
| [SDKs and integration](docs/sdks-and-integration.md) | SDKs, middlewares, the gateway |
| [Policy and packs](docs/regulation-packs-and-policy.md) | Packs, the compiler, lifecycle, interop |
| [Pharos Runtime](docs/runtime.md) | Durable, governed execution |
| [PDP specification](docs/spec/pdp-v1.md) | The open contract and conformance suite |
| [Schema](docs/schema-v1.md) | The `ActionRecord` event |
| [Threat model](docs/security/THREAT_MODEL.md) | STRIDE analysis and the accepted-risk register |
| [Operations](docs/operations.md) · [Install](deploy/INSTALL.md) | Running it for real |
| [Limitations](docs/LIMITATIONS.md) | Everything that does not yet work as a buyer would want |

## Contributing

Good first issues are labelled and scoped with acceptance criteria. Adding a signing or
trusted-time backend, a judge provider, a policy pack or a framework adapter is one new file
plus one registration — [CONTRIBUTING.md](CONTRIBUTING.md) says where each goes and which
registry it uses. The house rules: DCO sign-off, a changeset for publishable packages,
integration tests that run rather than skip, and docs that never claim what the code cannot
back. Apache-2.0; the [open-core boundary](docs/adr/0001-open-core-boundary.md) relicenses
nothing. Be decent — see the [Code of Conduct](CODE_OF_CONDUCT.md).

---

<p align="center"><em>Pharos decides. Pharos proves.</em></p>
