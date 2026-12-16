# Sprint 1 • build and feasibility

The founder designated GPT-6.3 Astra on this Mac as sole integrator through MVP. Advance one sprint after each passed gate and record its scope before assignment. Human tests, permissions, spending, live services and publication still require separate approval. Current scope is A01–A10 and G01. A01 merged at `8cba3d761983c06768acb9270435d60b6d7aa810`. A04 merged at `89647ccb5ade8d8b314d424e434adc6878dd3382` after independent Tier 1 review. A05 merged at `49d86b327371c07767a4a6f782983c73fce62573`. A06 merged at `92b40128da20424ada82a8c3123af27256524cbc`. The founder approved A07 on the primary Mac and the A08 offline check on 16 December 2026. Under [D9](../docs/decisions/README.md), MVP input is user-selected image files only. Live capture is unsupported. The founder waived the live A08 request and duration for Sprint 1 only. Apple Intelligence was off. Generation remains unproven. A09 was authored remotely under [D7](../docs/decisions/README.md) and merged at `0eafb3e659a380ee9ff4b10330a021f1899d2fe9` after Mac checks and independent review. All remaining cards are macos-arm64, so OpenBot staging has no portable Sprint 1 work and only authors cards assigned under D7. A02 merged at `63994fa2e69697efc795f688dea7f2cbfa4c46d2`. A10 merged at `1afebebc9cd671b2c0257369a11de988ee16cdae` after a second independent review. A08 merged at `ca83ce590de5bcdb9dee7a25ac5debd365a25d5b` under D8. Generation remains unproven. A07 merged at `ce01cb2d8dbf9a8c7d2c50c30b331f1f50e8209e` as unsupported. G01 is assigned to GPT-6.3 Astra for review under D8 and D9. See [D8](../docs/decisions/README.md).

## Remote work

No card is dispatched by the staging setup. Assign eligible portable work on the trusted Mac using [the staging procedure](../docs/development/staging.md). A03 merged at `258b190dcd79094029a5c5a14a1b572fd1bc4a22` after fresh combined review on PR #3. OpenBot cannot self-assign from the general board.

## Balanced sequence

The Balanced estimate assumes two authors. Additional independent sessions may work on disjoint, eligible cards with separate clones and live branch claims. At first only A01, A02 and A03 are independent. Additional sessions can review incoming PRs. A02 and A03 are portable. The trusted integrator serializes merges. See [full schedule](../planning/sprints/README.md).

| Order | Cards | Constraint |
|---|---|---|
| 1 | [A01](../planning/tasks/cards/A01.md) Tier 2 and [A02](../planning/tasks/cards/A02.md) Tier 2 | Package baseline and synthetic case validator own distinct files. |
| 2 | [A03](../planning/tasks/cards/A03.md) Tier 1 and [A04](../planning/tasks/cards/A04.md) Tier 1 | Both merged and verified. A06 depends on A04. |
| Later | A05–A10 and G01 | A02 unlocks A10 and A06 unlocks A09 after verified integration. A05 precedes both probes. One interactive test session at a time. Freeze interfaces only after the local picker and model probes. |

If quota limits hit, serialize the same tasks. If a window filter cannot prove identity or the local model is unavailable, record the observed blocker and stop at G01 for a supported scope decision. Never widen permissions or switch to cloud on failure.
