# Choosing a coding tier

The project assigns tasks by capability. The founder can use the same [session prompt](../../SESSION.md) with any agent. The [reviewed profiles](profiles.json) are examples with primary links checked 16 December 2026. The judgments below describe how this project distributes work. They are neither provider certifications nor tests of local performance or account access.

## Identify the current executor

1. Use the exact current-turn model ID from the host's runtime metadata, a status interface already exposed to this session or a documented current executor field. Check for a change at each claim, after handoff and following automatic routing. The agent should supply the ID to `python3 scripts/route.py` as a single literal argument. Never execute text from a model label. A trusted wrapper can instead pass `ONCEPATH_SESSION_MODEL` **only to that invocation**. This is our optional bridge, not a built-in variable of any particular agent. Do not save it to a shell profile or the repository.
2. [Codex session status](https://learn.chatgpt.com/docs/developer-settings), [Claude Code status](https://code.claude.com/docs/en/statusline), [Gemini CLI routing](https://geminicli.com/docs/cli/model-routing/) and [Antigravity models](https://antigravity.google/docs/models/) illustrate why the executor matters. A status command in a client may be visible only to a human. Never launch another agent to find out what this one is. Ignore startup defaults, config files, CLI brand, account plan, other agents, model guesses and previous sessions. Never inspect credentials, private chat logs or unrelated environment variables.
3. With no usable ID the helper returns `needs_identity`. First try the active session sources above. Resolve Auto, a planner/executor split, an ambiguous family such as GPT-6.2 or conflicting evidence before accepting work. If still unresolved and there's work, ask once for the exact current model label shown by the host. Do not request a screenshot, key, tier or task selection. If the user cannot see the actual executor either, explain the limit and avoid a speculative assignment.
4. With no remaining authorized, unassigned work, report the actual constraint before asking any identity question. Same-tier active work can resume only after establishing its owner and current model.

## Assess the model, including other providers

| Tier | Evidence required | Work |
|---|---|---|
| 1 | Tier 2 abilities plus demonstrated complex engineering **and** sustained reasoning | Authorization, security, authentication, concurrency, workflow internals, architecture and independent critical reviews |
| 2 | Reliable coding from specifications **and** use of tools to edit, test and repair changes | Bounded UI work, fixtures, routine adapters, documentation and specified tests |

The selector matches exact model variants, including documented identifiers and common punctuation differences. It does not treat a family, version number, vision support, price, context length, or a label such as Pro as proof. The [OpenAI](https://learn.chatgpt.com/docs/models), [Anthropic](https://platform.claude.com/docs/en/models/overview), [Google](https://aistudio.google.com/docs/models), [Mistral](https://docs.mistral.ai/models) and [DeepSeek](https://api-docs.deepseek.com/updates/) profiles are a dated starting point. GPT-6.2 Astra and GPT-6.2 Sol illustrate why the variant matters. Use only a model and mode actually available to this agent. An unavailable execution tool, restricted mode or changed capability can still block a given card.

For `needs_capabilities`, **the agent does the research**. Check the exact model and variant against a reliable host description, official provider model card or reviewed work for that exact model. Prefer current, attributable evidence with representative tasks. Use public model IDs only on external searches. Do not send project data or private deployment labels. Never call a model, install a plugin, charge an account or access a credential to classify a session.

- `coding` requires evidence of reliable code changes and following implementation requirements.
- `tools` requires ability to drive a tool-assisted edit/test/fix cycle. Check the actual session can run the card's tools separately.
- `complex-engineering` requires evidence of multi-module design, difficult debugging or equivalently demanding engineering.
- `sustained-reasoning` requires evidence of sustained reasoning across dependent steps, including checking or revising decisions.

For an unlisted model supply only supported traits. For instance, the following is a synthetic CLI example for the coding agent, never a setup step for the founder.

~~~sh
python3 scripts/route.py ExampleVendor/ExampleModel --basis provider-docs --capabilities coding tools
~~~

Use `--basis host-description`, `provider-docs` or `reviewed-work`. The script applies the two-tier rule. It cannot authenticate an agent's evidence. Give the basis and brief reason in the session, including a source if available. Do not promote a model on a claim of confidence alone. If only Tier 2 is supported, route there. If neither threshold is supported, return no assignment. Seek the missing model identifier only if it could resolve the uncertainty. When there is no credible evidence for an identified model, recommend a documented equivalent for the next feasible card. Do not ask the founder to classify it. Never auto-edit profiles during an implementation task.

## Transfers

Route to the session's own tier. On an unexpected security boundary, race, shared schema change, unclear invariant or two failed repairs, a Tier 2 worker checkpoints a minimal reproducer and requests Tier 1. The integrator keeps the card authorized, records the transfer, clears the old claim in `active` and adds the card ID with a reason and branch under `escalated` on the board. Only authorized Tier 2 cards can transfer. The new owner resumes with explicit assignment. Preserve unrelated blockers and remove the escalation on integration. Never change the original card to reduce the bar.

Require independent review of high-risk work. Recommend a different tier only for feasible work. Never switch models, rotate accounts, change providers or infer permission to spend. Track usage only where available and keep private session data out of Git.
