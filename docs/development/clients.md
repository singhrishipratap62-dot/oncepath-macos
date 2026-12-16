# Coding clients

Open the project root or attach the verified private repository. Use the same [session prompt](../../SESSION.md) in every client. If automatic instructions are missing, read [AGENTS.md](../../AGENTS.md) and [SESSION.md](../../SESSION.md) explicitly. Keep shared rules in those files.

## What loads

| Client | Instruction discovery and model selection |
|---|---|
| [Codex](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | Reads instructions from the project root toward the working directory. A directory's AGENTS.override.md takes precedence over AGENTS.md. Verify the active selection if the host exposes it. |
| [Claude Code](https://code.claude.com/docs/en/memory) | [CLAUDE.md](../../CLAUDE.md) imports AGENTS.md for sessions where direct discovery is unavailable. The [status line](https://code.claude.com/docs/en/statusline) can expose the current model ID. [Startup settings](https://code.claude.com/docs/en/env-vars) can be overridden. |
| [Gemini CLI](https://geminicli.com/docs/cli/gemini-md/) | [GEMINI.md](../../GEMINI.md) uses a [relative import](https://geminicli.com/docs/reference/memport/). Check the executing model after [routing or fallback](https://geminicli.com/docs/cli/model-routing/). |
| [Google Antigravity](https://antigravity.google/docs/rules/) | Recognizes workspace AGENTS.md and GEMINI.md. [Orchestrator](https://antigravity.google/docs/models/) can pair a planner with a different executor. Identify the model doing the work. |
| [Hermes](https://hermesagent.com/docs/user-guide/features/context-files) | Project context can come from .hermes.md or AGENTS.override.md ahead of AGENTS.md. Verify the working directory and follow the shared guide explicitly if needed. |
| OpenBot and OpenBoard | Start at [Oracle worker instructions](../../OPENBOT.md) in the repository root. Verify the actual host and current coding executor. |
| Other clients | Open the two shared files directly. Use the current session's available tools. A shell, GitHub CLI and host model status may each be unavailable. |

## Safe fallback

Use only trustworthy current-session evidence for the executor. A provider name, an installed CLI, a list of available models or an automatic routing label cannot establish which model is running. If identity remains uncertain, ask for the active model label only. Never request a full status dump, inspect credentials, read private session logs, install hooks or call a provider to identify the model. Follow [model allocation](../../planning/model-allocation/README.md) for capability assessment.

OpenBot workers use [staging-only access](../../OPENBOT.md) and open private proposals targeting `inbox`. Other workers use private pull requests on assigned branches. Leave main, shared project state and integration to the integrator. If a client lacks access or a required Mac test environment, report the missing evidence and preserve any authorized progress. A client opening this folder never authorizes a task.

Discovery guidance checked against the linked documentation on 16 December 2026. Individual clients and account settings have not been tested here.
