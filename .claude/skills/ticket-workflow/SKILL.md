---
name: ticket-workflow
description: Work a GitHub issue end to end for the KaM Android port: pick ticket, worktree branch, implement, verify, PR, review, close. Use when starting or finishing a ticket.
---
# Ticket workflow
1. `gh issue view <n> -R stevensnoeijen/kam_remake`. Check that every `Depends on #m` is closed.
2. Work in a worktree branch `t<n>-<slug>` from `origin/master`.
3. Implement the minimal change that meets the acceptance criteria and keeps the Windows `{$IFDEF}` paths intact.
4. Verify: build it (fpc-build skill) and run what the criteria call for. Record the commands and results in the PR.
5. `gh pr create -R stevensnoeijen/kam_remake --base master` with body `Closes #<n>` and the verification output.
6. A separate `reviewer` agent reviews it. Fix the findings, merge once it builds and meets the criteria, and the issue closes.
7. If something recurs, update the relevant skill or CLAUDE.md in the same PR.
