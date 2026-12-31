---
name: ticket-workflow
description: Work a GitHub issue end to end for the KaM Android port: pick ticket, worktree branch, implement, verify, PR, review, close. Use when starting or finishing a ticket.
---
# Ticket workflow
1. `gh issue view <n> -R stevensnoeijen/kam_remake`. Check that every `Depends on #m` is closed.
2. Work in a worktree branch `t<n>-<slug>` from `origin/android`.
3. Implement the minimal change that meets the acceptance criteria and keeps the Windows `{$IFDEF}` paths intact.
4. Verify: build it (fpc-build skill) and run what the criteria call for. Record the commands and results in the PR.
5. `gh pr create -R stevensnoeijen/kam_remake --base android` with body `Closes #<n>` and the verification output.
6. Merge only when the PR checks (`Build`, `Tests`, `Lint`, see "PR gate") pass. A separate `reviewer` agent reviews it. Fix the findings, merge once it builds and meets the criteria, and the issue closes.
7. If something recurs, update the relevant skill or CLAUDE.md in the same PR.

## PR gate
`.github/workflows/pr.yml` runs on every PR (stacked ones too) and on pushes to `android` and `linux`. Run the same locally before pushing:
- **Build**: full Linux build, warning count at most `tools/ci/warnings-baseline.txt`, and `tools/ci/smoke.sh` (needs `xvfb` and `xdotool`; the game must stop at the missing `unit.dat`). Warnings: `lazbuild -B KaM_Remake.lpi > build.log 2>&1 && tools/ci/check-warnings.sh build.log`. Fix new warnings instead of raising the baseline; lower it when you remove some.
- **Tests**: `tools/ci/run-tests.sh` (fpcunit runner for `Utils/UnitTests`). Add new test units to both `UnitTestsFPC.lpr` and `UnitTests.dpr`; tests needing game data stay out of the FPC runner.
- **Lint**: `git diff -z --name-only --diff-filter=d origin/android...HEAD | xargs -0 tools/ci/check-ifdefs.py` and `tools/ci/check-assets.sh origin/android` (no commit, merges included, may add `*.rx`/`*.rxx`/`*.bbm`/`*.lbm`, anything in `data/sfx/` or `Music/`, `Sounds/**/*.wav`, or a `.dat`/`.wav` under `data/`; the Remake's own `data/defines/interp.dat` and `mapelem.dat` are allowed).

## Rules
- **Max 2 tickets in progress** at a time (2 workers; reviewers don't count).
- Each ticket carries `verify:auto` or `verify:user`.
  - `verify:auto` (refactors, build fixes, tooling, anything fully covered by build/tests/reviewer): auto-merge once the build passes and the reviewer approves.
  - `verify:user` (rendering/visual output, touch feel, on-device behaviour, GOG login, UX): leave the PR open, add a "How to verify" section, and notify the user.
- Don't stall on `verify:user` PRs. Build dependent work as **stacked PRs**: branch off the unmerged branch, base the PR on it, and note the stack in the body. Rebase the stack when lower PRs change or merge.
- Keep going until no tickets are left. Stop only for things only the user can do (sudo installs, a device, accounts, spending), and keep working on unblocked tickets meanwhile.
