# Security policy

Oncepath is a private planning project. There is no released build, supported production version or verified public reporting channel. The [threat model](docs/security/threat-model.md) defines proposed controls and release blockers.

## Report privately

During private development, use the existing private channel through which the repository owner invited you. If you have no private contact route, keep the details offline and ask the owner for a secure channel without sharing sensitive information. Do not open a public issue, PR or discussion containing security details. Before a public beta, the maintainer must enable and test [GitHub private vulnerability reporting](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately) or publish and verify a dedicated private contact. No email address or response-time guarantee has been established.

Include the affected commit or build, macOS version, expected behavior, observed impact, permission state and smallest safe reproduction with synthetic data. Omit real screenshots, personal workflows, user documents, tokens, keys, account identifiers and raw logs. Do not test on other people's machines or data.

## Maintainer response

1. Acknowledge privately and classify impact. Treat unauthorized capture, unapproved action, credential exposure, cross-project disclosure and ineffective cancellation as release blockers. Restrict access to the report.
2. Stop distribution of affected builds where possible. Disable the implicated capability or recommend stopping use. For exposed credentials, revoke at the provider and rotate before other cleanup. Removing a local copy alone cannot revoke access.
3. Reproduce in an isolated account using synthetic fixtures. Identify affected versions, stored copies, external recipients if any, and whether another run could repeat the issue. Keep incident details outside ordinary Git history.
4. Patch through a restricted review, add a sanitized regression test, rerun related security and reliability gates and verify recovery. Review the threat model and handoff. A second reviewer should check changes to authority or data handling before release.
5. Coordinate a private reporter update and, when authorized, publish a minimal advisory with affected versions, remediation, residual risks and any user recovery steps. Never publish exploit details, private reports or identifying evidence without review. Track follow-up work to closure.
