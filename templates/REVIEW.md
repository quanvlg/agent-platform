# REVIEW: [Task / PR]

## Summary
[What changed and why?]

## Scope check
- [ ] Matches approved task/SPEC.
- [ ] No unrelated changes.
- [ ] No unnecessary dependency/abstraction.

## Platform PR routing
- [ ] Verify the source and target branches, handoff and evidence for the risk level. Work targets `testing`.
- [ ] For `testing` → `main`, verify the full diff, component PRs, prior approval of both SHAs and assigned agent against the report. Mark N/A for work PRs.
- [ ] Check CI on the current revision. Flag changed SHAs for renewed approval. Review alone does not authorize a main PR.

## Correctness
- [ ] Acceptance criteria satisfied.
- [ ] Error paths and edge cases considered.
- [ ] Data/state transitions are safe.

## Maintainability
- [ ] Responsibilities and names are clear.
- [ ] No avoidable duplication or overengineering.
- [ ] Documentation updated where needed.

## Security and operations
- [ ] No secrets/sensitive data exposed.
- [ ] Access boundaries reviewed.
- [ ] Migration/deploy/rollback risks considered.

## Verification evidence
- Automated checks:
- Integration/manual checks:
- Not verified:

## Findings
| Severity | Finding | Evidence | Required action |
|---|---|---|---|
| [TBD] | [TBD] | [TBD] | [TBD] |

## Decision
- [ ] Approve
- [ ] Request changes
- [ ] Blocked

Reviewer:
Date:
