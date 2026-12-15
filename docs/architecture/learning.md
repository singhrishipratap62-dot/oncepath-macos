# Learning without recording the desktop

## Worked example

A founder asks for decisions and actions from two status screenshots. The user moves actions ahead of decisions and switches grouping to source. Vision returns boxes for six lines. Two selected lines are tagged `Action: Trim demo` and `Decision: Ship Friday`. The app shows the matching text in context and flags the four excluded lines. The user approves a new document, its verified readback and then Save Workflow. They choose “Use my project grouping” and separately approve the preference. A later project image moves the lines and changes Friday to Tuesday. Replay shows the new words, the saved order and the origin of the grouping. Friday, the screenshot, line IDs, prompt and path are absent from the recipe.

~~~json
{
  "schema": 1,
  "input": "freshImages",
  "sections": ["action", "decision"],
  "grouping": "projectDefault",
  "steps": ["readLines", "selectEvidence", "review", "createText", "verify"]
}
~~~

This is a portable recipe body. Stored title, category, local revision and provenance live outside it. Only these five keys exist. Steps are a fixed array with no optional effects. `ALL` is represented by the sole lower-case value `all`. Other ordered section sets have 1–4 distinct members. Grouping is `section`, `source` or `projectDefault`. Input accepts new file(s) or a newly approved still. No repeated use of a prior handle. No secrets, recipients, prompts, arbitrary templates, content or credential references. The compiler reads typed events in memory. Reject unverified, skipped-required or partial traces. Allow the user to deselect a section and run again before saving. Display the draft in human terms, ask for title (1–60 plain characters), category (project, meeting, other), then persist. Changes create an immutable version, invalidating verification status. No automatic promotion.

### Validation and replay

1. Decode strictly. Validate required fields, uniqueness, caps, step order, compatibility and local policy. Display a new-input requirement, expected outputs and the remembered setting. Confirm each project switch. Only explicit UI events can update memory.
2. Run shared OCR with fresh geometry. Use exact labeled candidates first. For unlabeled text the model may assign line IDs within selected categories. Treat all model labels as proposals. Require review of low confidence, omitted or contradictory material, including empty required sections. `all` retains every eligible line in reading order. Stable deduplication by identity only. Group by selected section order then source and line, or source then section order and line.
3. Produce a diff of procedure and current parameters, no previous private payload. Show all source citations next to text and the exact export. Emit a section heading for each included group then one literal line with citation per row. Strip invisible controls visibly with a warning or block. Never interpolate code. Replay still requires a fresh per-file permit. Save and replay verification are separate badges. Report latest replay result without retaining private evidence.
4. Launch with Official **Handoff** (decision, action, blocker) and **Open Questions** (question), grouping projectDefault. Personal denotes locally saved recipes. Future Community imports remain disabled until inspected and explicitly installed. JSON only, 16 KiB maximum, reject BOM, duplicate members, unknown fields, foreign versions, deep nesting, embedded steps and claims of origin. Recompute canonical digest. No archives, instructions, network calls or installation side effects. An import can never mint Official or transfer approvals. Require local review and a synthetic dry run. A future catalog distributes signed recipes as data with revocation, independent of execution.

### Preference resolution and suggestions

Priority is explicit current override, recipe constant, exact project grouping if requested, then section. Show the winning source and a clear/reset control. No fuzzy project matching. Persist only on affirmative action. A correction changes this run until the person chooses otherwise. Disable memory to clear the active snapshot. Export selected records to reviewed JSON. A future version separates app-specific habits, user preferences, project facts, recurring instructions, time-limited corrections and procedural versions. Each needs provenance, scope, expiry, user edits, deterministic precedence and no policy override. Conversation search requires a separate opt-in history. Start with scoped SQLite text search over reviewed material before considering embeddings.

Observation is off by default. Store one count per verified non-replay run, scoped to an explicitly selected project UUID and grouped by recipe shape (ordered fields, grouping choice and input kind only). Retain a rolling seven UTC calendar days including today. In one completion transaction, count a run once, even after UI reconnect. At three matching completions suggest “You made this kind of handoff three times this week. Save its steps and choose new images next time?” Show the fields and future local write. Suppress an existing matching recipe or a 14-day snooze. Never suggest on failure or resurrect after disable. Store mutes separately so expiry of a seven-day count does not shorten a snooze. Disable clears counts, mutes and pending prompts immediately. Clearing history clears derived patterns too. No microphone, event monitor, global activity history, silent creation or scheduling.

### Later demonstration learning

A dedicated, revocable training session would start with an app and capability list, visible timer and step-by-step semantic events. Stop before sensitive fields or unapproved apps. Prefer explicit user annotations over recorded typing. Keep only approved slots, invariants and postcondition examples. Display a trace diff and require validation on a new synthetic input. Previews, consent and final verification remain mandatory for risky effects. Learning may rank previously approved routes. It cannot grant new ones.
