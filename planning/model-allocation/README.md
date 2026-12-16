# Two coding tiers • 16 December 2026

| Tier | Examples to select if already available | Default assignment |
|---|---|---|
| 1 | GPT-6.3 Astra, Claude Opus 5.5, Gemini 4 Carbon | Authority, consent, auth, cryptography, crash recovery, concurrency, storage isolation, learning, architecture and release reviews |
| 2 | GPT-6.2 Sol, Claude Sonnet 5.5, Gemini 4 Hydrogen | Specified view, deterministic mapper, test data, scoring, documentation and routine checks |

[OpenAI models in Codex](https://learn.chatgpt.com/docs/models), [Anthropic catalog](https://platform.claude.com/docs/en/models/overview) and [Google catalog](https://aistudio.google.com/docs/models) support these options at research time. They do not establish this founder's access. Check the authorized tool's model picker before assignment. Use the least capable sufficient listed tier or an equivalent in the same tier. Product runtime model selection is independent. No model calls or purchases are made by the planning scripts.

Start with the card's tier. A Tier 2 agent stops and records a small reproducer on a schema change, new authority, unexpected IO, unclear invariant, concurrency bug, failed security test or two unsuccessful repairs. The integrator reassigns the same task under Tier 1 on the same branch after handoff. Tier 1 requests an independent check for critical boundaries and founder decisions for risk, spending or scope. If no appropriate quota is available, wait or run another eligible card. Never silently reduce review quality or rotate accounts to avoid limits.

## Session routing

Use [the session procedure](../../SESSION.md) and `python3 scripts/route.py "MODEL NAME"`. Each session uses its own tier, even when a flagship could perform routine work. The helper matches the listed model names with common punctuation variants. Claude Fable 5.2 is also a Tier 1 option. For an unlisted equivalent, establish capabilities first. An unrecognized label alone never establishes Tier 1 eligibility.

For a transfer, keep the card authorized. Record an explicit release in its handoff, clear its active claim and add `"escalated": {"ID": "reason and branch"}` to the board, preserving other entries. Only authorized Tier 2 cards can be transferred this way. The router now offers the card to Tier 1. Retain pending non-model blockers until resolved. Clear the escalation when integration completes. The original registry remains unchanged.

Use a compact read set, avoid pasting the registry into a session, capture actual input/output usage where exposed by the coding tool and record ranges when unavailable. Reforecast after A01–A09. No optional tier, discount multiplier or token-to-plan conversion is assumed.
