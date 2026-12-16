# Oncepath

**Private project • Sprint 1 approved • 16 December 2026**

A proposed open-source Mac assistant that learns a repeatable procedure from a verified task. Oncepath is a working title. No app has been built or released. [Current status](project-state/STATUS.md) · [Founder handoff](project-state/HANDOFF.md) · [Private GitHub repository](https://github.com/singhrishipratap62-dot/oncepath-macos)

## The launch bet

Turn project screenshots or one selected TextEdit or Preview window into a handoff. The user checks the source lines and approves one new local text file. **Save Workflow** shows exactly what can be reused. The next run uses fresh evidence and a remembered project preference, adapts to a changed layout and stops for ambiguity. No stored screenshots, remembered access grants or silent execution.

Start with English and Apple Silicon macOS 26+. Native Swift, Vision OCR and the on-device Apple model keep the first release independent of paid inference. A manual rules path handles unavailable models. Start with a private source build. Voice, arbitrary computer input, remote models, demonstrations and unattended execution are later scopes. [Why this scope](docs/decisions/README.md) · [Four demonstrations](docs/business/launch.md)

**Approved plan** — Balanced schedule, two isolated coding lanes, 7–16 active workdays to a private replay demo and 12–26 to a qualified source candidate. These are estimates contingent on existing quotas, founder time, model availability and validation hardware. A pilot observation period and public authorization come separately. No purchase is planned. A normal notarized direct download generally requires Apple Developer Program membership.

## Start here

**OpenBot on Oracle** — Use the [isolated setup](OPENBOT.md) and [agent description](OPENBOT_AGENT.txt). Staging has its own `inbox` branch. The [trusted Mac procedure](docs/development/staging.md) explains dispatch and review. Staging credentials must never include the original repository.

[Copy the reusable coding prompt](SESSION.md) and paste it unchanged. [Oracle and OpenBot setup](OPENBOT.md) · [Client instructions](docs/development/clients.md) · [PR review](docs/development/review.md). The agent identifies its current model, checks its capabilities and selects authorized work from the live board.

1. Read [AGENTS.md](AGENTS.md), [current sprint](project-state/CURRENT_SPRINT.md) and [known issues](project-state/KNOWN_ISSUES.md).
2. Run `make check` and `make next` with Git, make and Python 3.9+. These check planning artifacts and display the local board. Use `python3 scripts/route.py --live` on fresh main for remote reservations. There is no product build target yet.
3. Sprint 1 only is approved for the next coding session. The first Tier 2 cards are [A01](planning/tasks/cards/A01.md) and [A02](planning/tasks/cards/A02.md). [A03](planning/tasks/cards/A03.md) is independent and available to Tier 1. Every card contains its own prompt.

## Master index

| Area | Canonical documents |
|---|---|
| Product | [Requirements, users, priorities and roadmap](docs/product/PRD.md) · [Interaction specification](docs/design/interaction.md) · [Decision register](docs/decisions/README.md) |
| Research | [Desktop competitors](docs/research/desktop.md) · [Frameworks and benchmarks](docs/research/ecosystem.md) · [Mac stack, reuse and dependency inventory](docs/research/platform.md) |
| AI access | [OpenAI and Codex](docs/research/openai.md) · [Other providers and local models](docs/research/providers.md) · [Provider contract](docs/architecture/providers.md) |
| Architecture | [System, diagrams and execution](docs/architecture/system.md) · [Interfaces, events and schemas](docs/architecture/contracts.md) · [Learning, memory and suggestions](docs/architecture/learning.md) |
| Security | [Threats and launch controls](docs/security/threat-model.md) · [Private reporting](SECURITY.md) · [Risks and debt](project-state/KNOWN_ISSUES.md) |
| Work | [166 cards](planning/tasks/README.md) · [JSON registry](planning/tasks/registry.json) · [Dependencies](planning/dependencies/README.md) · [Edge CSV](planning/dependencies/edges.csv) |
| Capacity | [Two coding tiers](planning/model-allocation/README.md) · [Three schedules and estimates](planning/sprints/README.md) · [Machine-readable waves](planning/sprints/schedule.json) |
| Validation | [Protocol and acceptance](docs/benchmarks/protocol.md) · [Synthetic cases](benchmarks/cases.json) · [Development and CI](docs/development/operations.md) |
| Recovery | [Fresh machine](docs/development/recovery.md) · [Toolchain baseline](toolchain.lock.json) · [Nonsecret defaults](config/example.json) |
| Launch | [Distribution and recovery](docs/release/distribution.md) · [Business, community, demos and beta](docs/business/launch.md) · [License](LICENSE) · [Contributing](CONTRIBUTING.md) |
| Continuity | [Board](project-state/board.json) · [Completed](project-state/COMPLETED.md) · [Handoff template](project-state/TEMPLATE.md) · [Changelog](CHANGELOG.md) |

The root will become a Swift package in A01. `Sources/Core`, `Sources/MacPorts`, `Sources/Oncepath`, additional `Tests` targets, `apps/Oncepath` and `workflows/official` are created by their first authorized tasks. No empty app skeleton or placeholder distribution is needed for the planning baseline. Only synthetic materials belong in tests. `scripts/` contains reproducible maintenance tooling. `planning/tasks/*.psv` defines the task inputs. `project-state/` records actual execution separately.
