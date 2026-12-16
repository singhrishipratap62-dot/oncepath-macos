## Assignment

- Card ID, authorized scope, owner and predecessor SHAs
- Source branch, full PR head SHA and current main SHA
- Intended result, owned files, compatibility assumptions and handoff
- Evidence class — portable, Mac required or restricted work in progress

## Worker evidence

- [ ] Reviewed all changed files. No credentials, private data, raw logs or personal captures.
- [ ] Explained API, schema, dependency, platform and safety impacts, including cancellation and retention.
- [ ] Listed commands, OS, architecture, tool versions, discovered tests, counts, failures and skipped checks.
- [ ] Mapped acceptance criteria to results, including required Mac or human evidence.

Describe missing evidence, next owner, residual risk and safe rollback. Mark incomplete work **hold**.

## Independent reviewer and trusted integrator

Follow `docs/development/review.md` on trusted main. Review the full diff before running candidate code. Record the independent decision separately with reviewer, exact head, current base, combined candidate SHA and reproduced checks. Any revision change requires fresh review and verification. Only the trusted integrator may merge and update shared state.
