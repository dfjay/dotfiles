---
description: Review changes against dev with the reviewer subagent
argument-hint: "[focus]"
---
Delegate this review to `reviewer` with the `subagent` tool (`agentScope: "user"`). Pass the instructions below and the repository to review, not conclusions from this conversation. If the subagent is unavailable, report the blocker; do not review in the main session or invoke another reviewer.

Review instructions for the reviewer:

- Use the locally available `origin/dev`, falling back to local `dev`. Report which ref you used. If neither exists or there is no merge base with `HEAD`, explain the blocker and stop. Do not fetch, switch branches, or change files.
- Compare the merge base with the current working tree to cover committed, staged, and unstaged changes together. Also check relevant untracked files that are not ignored. Read surrounding code and tests as needed; do not run builds or tests.
- Look for concrete bugs, regressions, and missing tests for risky changes. Report findings most severe first, with `file:line` and the scenario that would trigger each issue. Skip style nits. If there are no actionable findings, say so and note any limits of the review.
- Additional focus: ${@:-none}

Relay the reviewer's findings concisely. Do not apply fixes.
