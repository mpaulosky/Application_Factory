---
name: repo-ci-baseline
description: RETIRED in favour of mpaulosky/workshop, whose apply.sh brings the same CI, release and git-hook process; this apply.sh refuses to Apply. The CI, release and git-hook Baseline mpaulosky's .NET repos used to carry. Use only when a repo that still carries the Baseline misbehaves, or to read its Drift (apply.sh --dry-run) before it moves to the Workshop; for a new repo or standardizing one, use mpaulosky/workshop's ADOPTING.md.
---

# Repo CI baseline

> **Retired** ([ADR 0013](docs/adr/0013-the-template-is-retired-for-the-workshop.md)). Use
> [mpaulosky/workshop](https://github.com/mpaulosky/workshop) instead: its `apply.sh` brings the same CI, release and
> git-hook process with the Workshop, and its [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md) says how. This `apply.sh` refuses a real Apply and `reapply.sh` a
> re-Apply, so a rollout stops there too; `apply.sh --dry-run` still reports. Don't change the Template except to retire it.

Every repo carries one Baseline.
Its single source of truth is `template/`: `apply.sh` copies it into a repo, and the repo's own work happens afterwards.
The vocabulary (Baseline, Template, Owned, Seed, Apply, Adapt, Standardize, Drift, Leftover) is in [CONTEXT.md](CONTEXT.md).
Why it works this way is in [ADR 0001](docs/adr/0001-standardize-by-copying-a-template.md).

- **Owned files** (`template/owned/`) are overwritten on every Apply, mode included, except a `.sandcastle/check.sh` the repo uses as its sandbox gate, which Apply keeps and reports as a conflict.
  They carry no per-repo values.
- **Retired Owned files** (`retired.txt`) are Owned files the Template no longer ships. Apply deletes the repo's copy when it is a regular file identical to a version the
  Template shipped, and keeps and reports any other ([references/apply.md](references/apply.md#retired-owned-files)).
- **Seed files** (`template/seed/`) are written only where the repo has none, with `{{OWNER}}`, `{{REPO}}`, `{{SOLUTION}}` and `{{YEAR}}` (the year of the Apply) filled
  in. `LICENSE` is a Seed file for that reason: a new project gets its creation year and an existing one keeps its own.
  Per-repo CI setup goes in the Seed `.github/ci/prepare.sh`, which `ci.yml` calls; per-repo gate checks go in the Seed `.github/ci/gate-checks.sh`, which `scripts/gate.sh` calls.
  The gate itself refuses a `gh` command in a repo's own scripts and skills that isn't told its repository (`check_gh_repo.py --repo`),
  which parses the scripts with shfmt: every Application needs shfmt v3.14 or a later v3 installed ([ADR 0011](docs/adr/0011-the-gh-repo-check-parses-shell-with-shfmt.md)).
  The Owned `.editorconfig` also carries the shell style shfmt reads (`-i 2 -ci -bn -sr`), which the Owned scripts follow; an Application's gate checks the format of the `*.sh` files
  and git hooks a branch changes (its Shell format step), so its own scripts take the style as they are touched ([references/adapt.md](references/adapt.md)).
  Its Python lint step runs ruff 0.17's bug-finding rules (F and B, no config read) on the Python files a branch changes: an Application needs ruff 0.17 or uv
  installed for a push that changes one ([the Factory's ADR 0011](../../../docs/adr/0011-markdown-and-yaml-are-linted-as-they-are-written.md), Update: Python).
  The gate needs bash 4.4 or later first on `PATH` (it reads its file lists with `mapfile -d ''`) and says so on an older one; macOS's `/bin/bash` is 3.2, so
  `brew install bash` there.

**Template first.**
A fix to an Owned file is made in `template/`, then Applied to the repo that needed it.
A fix made only in a repo is reverted by its next Apply.

## The parts

| Part | What it guarantees | Reference |
| --- | --- | --- |
| Git hooks, branch names and worktrees | One branch-name standard, checked by the hook and by CI; every change is committed in a worktree under `../<Repo>-worktrees/`, made by `work-issue.sh` and cleaned up by `cleanup.sh`; pushes are gated on the pushed commit | [git-hooks.md](references/git-hooks.md) |
| Staged-content pre-commit | Commits are linted as they'll be committed | [pre-commit.md](references/pre-commit.md) |
| Auto-merge after review | A PR merges on its own only once checks pass, Copilot (or Claude, its `review:claude` backup) reviewed its head and every thread is resolved, until three dirty review rounds in a row exhaust the loop (then one comment lists what is open and the PR merges, unless a person's thread is open); Claude reviews only where Copilot can't, so `review:claude` is ignored while Copilot can review; never while handed back with `sandcastle:needs-human` | [automerge.md](references/automerge.md) |
| Serialized releases | Versions follow merge order, a missed release is retried, one blog PR per run | [release-pipeline.md](references/release-pipeline.md) |
| PR process | One written process (`docs/PROCESS.md`), a PR template, and PR titles in the commit format, checked by **PR title** | [pr-process.md](references/pr-process.md) |
| Docs-only CI skip | Docs PRs skip the build and tests while required checks still pass | [docs-only-ci.md](references/docs-only-ci.md) |
| Per-project test matrix | Each test project runs in its own job on Microsoft Testing Platform | [test-matrix.md](references/test-matrix.md) |
| Central package pins | Under transitive pinning, every central NuGet pin is referenced by a project or kept with a `Transitive pin:` reason, so a Dependabot bump can't fail restore with NU1109; checked by the gate and `Build Solution` ([ADR 0012](docs/adr/0012-an-unreferenced-central-pin-fails-the-gate-and-build-solution.md)) | [central-pins.md](references/central-pins.md) |
| Release labels | `semver:minor` and `semver:major` exist, because `release.yml` reads them | [release-pipeline.md](references/release-pipeline.md) |
| Review before the push | In a repo with Sandcastle, `/pre-push-review` reviews the branch's whole diff locally, grades each finding, fixes the real ones and records a ledger; `scripts/gate.sh` refuses a push without a clean one, so GitHub's reviewers are a backstop; `/hardening-review` repeats it as full passes, with each reviewer's example input run, a mutation check on every batch of fixes and a stop when a pass finds nothing new, for a large or risky branch | [pre-push-review.md](references/pre-push-review.md) |
| Copilot review instructions | A repo with a code-review skill generates `.github/copilot-instructions.md` from it, and the gate and CI fail when it drifts; a repo without the skill passes | [copilot-review-sync.md](references/copilot-review-sync.md) |
| Sandcastle | Repos that run Sandcastle share its code, prompts, workflow, guardrails and the session guidance for handing a PR off (Owned) and start from the same per-repo values (Seed); Apply adds them only to a repo with a `.sandcastle/` folder or no commits | [sandcastle.md](references/sandcastle.md) |
| PR watcher | `scripts/watch-pr.sh <pr>` polls one PR read-only and exits with the reason the session that opened it must act (merged, conflict, a failed check, a thread, a person's words), skipping what the session and Sandcastle post by their markers (counted only under the repository's owner) and never printing a person's text unless the owner wrote it; a bot's text is shown, as data | [watch-pr.md](references/watch-pr.md) |
| GitHub settings | One standard for merge settings, the `main-rules` ruleset and required checks, labels, Actions and security, checked and applied by `github-settings.sh` | [github-settings.md](references/github-settings.md) |

Read a part's reference before changing it: each holds the design, the review findings behind it, and its live check.
Lessons that cut across parts are in [gotchas.md](references/gotchas.md).
Which token each workflow call uses, and the allowance they share, is in [tokens.md](references/tokens.md).
Claude Code settings (`.claude/settings.json`) are not part of the Template: permissions are set per user, so don't add the file back.
The one rule worth adding to it, denying Claude Code the local review's ledgers and credential files, is in [pre-push-review.md](references/pre-push-review.md#adapting).
The hooks worth adding by hand are `scripts/check-git-hooks.sh` ([git-hooks.md](references/git-hooks.md#session-start-check))
and `scripts/lint-edited-file.sh`, which lints a Markdown, YAML, shell or Python file as Claude writes it ([git-hooks.md](references/git-hooks.md#edit-time-lint)).
The Owned `.claude/rules/markdown-and-yaml-edits.md` goes into every repo, with or without the hook: it tells every session to write those files with Write and Edit, which the hook sees.
So does `.claude/rules/script-edits.md`, which loads when a session works on a script: the same for shell and Python scripts, and the checks reviewers keep raising on
shell and Python scripts.
Where `.claude/settings.json` has no `PostToolUse` entry for the hook, both rules tell the session to run the linters for each kind of file itself.
A repo that got a `.claude/settings.json` from an earlier Apply deletes it by hand: `apply.sh` deletes only the retired Owned files `retired.txt` names, and it isn't one.
The Factory has a `.claude/settings.json` of its own for the edit-time lint hook
([the Factory's ADR 0011](../../../docs/adr/0011-markdown-and-yaml-are-linted-as-they-are-written.md)); an Application does not receive it.

## Standardize a repo

> **Retired:** `apply.sh` and `reapply.sh` refuse this now. Use mpaulosky/workshop's [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md).

One repo, one PR, following the repo's branch, worktree and commit rules.
With squad still installed (`.squad/` or `squad-*` workflows), run the `remove-squad` skill first.

1. **Survey.** Run `apply.sh --dry-run <repo>` from any branch, and read the report as [apply.md](references/apply.md) explains.
   Done when every line of the report has a planned action.
2. **Apply.** In a fresh worktree on `chore/standardize-baseline`, run `apply.sh <worktree>` and commit its output alone, as `chore: apply repo-ci-baseline Template`.
   Done when that commit is exactly the script's output.
3. **Adapt**, in further commits, working through [adapt.md](references/adapt.md).
   Done when every item there is resolved and the repo's local gate (`scripts/gate.sh`) passes.
4. **Land.** Push once and open the PR **as a draft**: the repo's old auto-merge workflow would otherwise merge it the moment its checks pass.
   While it's a draft, run the docs-only probe from [docs-only-ci.md](references/docs-only-ci.md#verify-live) and `github-settings.sh --fix` on the repo
   ([github-settings.md](references/github-settings.md#when-to-run-it)), which makes the `baseline:apply` label.
   Then give the PR that label, which `owned-files.yml`'s Owned files check needs to exempt it: `gh pr edit <n> --repo <repo> --add-label baseline:apply`.
   Then land it by hand as [automerge.md](references/automerge.md#adapting) describes, while nothing else is in flight: the merge is the new `release.yml`'s first live run.
   Run `github-settings.sh --fix` again right after the merge.
   Done when the PR *and* its release-blog PR have merged.
5. **Verify live**, each part as its reference describes.
   A part counts only once its live check passes on the repo.
6. **Record.** A lesson goes into the matching reference; a fix to an Owned file goes into `template/` (Template first).
   Done when the next Standardize wouldn't hit the same surprise.

Order across repos: `github/repos.txt`'s, the one list of the repos (retiring one is deleting its line), with TicketManager first as the live check of each Template change.

## Change the Baseline

> **Retired:** `apply.sh` and `reapply.sh` refuse a real Apply and a re-Apply, so a change reaches no repository. Change mpaulosky/workshop instead; see its [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md).

1. Edit `template/` (and the part's reference) in a Factory worktree.
2. Run `test.sh`: the hook suites, the auto-merge script tests, the Owned `.github/scripts` tests (release scripts, Claude Review, the gh check
   and the Owned files check), the hardening review script tests, the renderer oracle, the GitHub scripts' pytest
   (rollout), the parity suites (status, land, settings, check_gh_repo, the release scripts, draft_release and post_claude_review as `.py` and `.cs`,
   detect_changes, discover_tests, load_test_env, check_central_pins and rollout) and their runners' tests,
   the Claude Review benchmark's `--rescore` parity suite, the C# scripts' xUnit tests (`tests/Scripts.Tests`: the landing decision, status, land, settings,
   what they share, the two checkers in `tests/`, the benchmark and the Template's scripts in `Template/`, post_claude_review's in its own namespace), actionlint, zizmor,
   yamllint, shellcheck, markdownlint, the no-placeholders-in-Owned check, the check that the Owned scripts' `gh` commands are told their repository,
   the Sandcastle copy and Seed checks, and the `apply.sh` and `reapply.sh` tests. It needs those tools, the .NET SDK the Factory's `global.json` names
   (for the C# scripts and their tests), and shfmt v3.14 or a later v3 for the gh check's tests and its parity suite (ADR 0011); the Factory's CI runs the same script.
   Done when it passes.
3. After the Factory PR merges, re-Apply to each repo in its own PR; the overwritten Owned files are the change.
   Open it ready, not as a draft: the repo's own auto-merge lands it ([automerge.md](references/automerge.md#landing)).
   - **Roll out:** `rollout.sh --brings '#<n>,#<n>'` runs `reapply.sh` on TicketManager and holds the rest until its re-Apply PR has merged,
     or goes on to them in the same run when TicketManager already matches the Template (its re-Apply worktree has no commit `main` lacks), as `--auto` does.
     Land that PR, fix any finding Template first, then run `rollout.sh` again: once it has merged,
     it re-Applies the other repos in order, one pre-push gate at a time, reports a repo that fails and goes on.
     A merged PR while that worktree has commits `main` lacks is an earlier round's (GitHub's list can lag a push), so it holds; run it again.
     Start with `--dry-run`, which reapplies nothing, so it can't tell that TicketManager already matches and holds the rest where the real run may go on.
     It ends with the `land.sh` command for the PRs it left open. A reapply stopped at the gate's review (its exit 3) or on findings that
     wait for you (exit 4) says what to run before you run `rollout.sh` again.
   - **Roll out unattended:** `rollout.sh --auto --brings '#<n>,#<n>'` does all of that in one run (the Factory's [ADR 0016](../../../docs/adr/0016-a-rollout-runs-each-applications-review-headless-and-sandboxed-in-its-worktree.md)).
     It runs on Linux only, and checks the tools (bubblewrap and socat for the sandbox among them, and that bubblewrap can make one), ruff 0.17 or uv,
     and the SDKs the Template's `global.json` and the Factory's (which `land.sh` runs on) name first (`--dry-run` stops there and prints the plan).
     It refuses to start with `claude` signed out (as it is with no settings file read; a cloud's sign-in, which `claude auth status` doesn't report, isn't asked),
     or with a Claude Code or cloud sign-in secret in the environment (`ANTHROPIC_API_KEY`, say): sign Claude Code in with `claude /login` instead.
     It refuses too when its endpoint, cloud or proxy variable (`ANTHROPIC_BASE_URL`, `HTTPS_PROXY`) holds a URL with a sign-in, which the session is never given
     (a proxy variable counts with no scheme too, as `user:pass@proxy:3128`): set one with no sign-in in it for the round.
     When the gate asks for a review it runs the pre-push review headless in the repo's re-Apply worktree, review-only: one round that stages each finding open, or dismissed when
     it isn't a security one, and edits, fixes and commits nothing. It runs in Claude Code's sandbox: its shell reads none of your credentials, and of the rest of the disk only the worktree, the
     clone's git folder, `.security`, its own folder, the system's folders and node's and git's own files, as listed when it starts (what appears later is named once
     it ends; a clone whose git folder holds a token isn't reviewed; Linux only), writes only a
     folder of its own, and reaches no host; it has no GitHub sign-in, loads no settings file but its own
     (a 0600 file beside the log it can't read), and takes the skill and its agent from the Template. Once it ends, the round
     records what it staged with the worktree's `scripts/review.sh prepare` and `record`, so the ledgers and `.security` are written only by the record's own code. Each
     runs for at most ten minutes; an interrupt stops `prepare` and waits for `record`. Until it is recorded, what the session staged is kept beside the log, and a
     failed record, a group left behind or an interrupt prints the command that records it. The round stops, recording and keeping nothing, when a session broke a rule
     it checks after, such as a changed worktree
     (any file's bytes, mode or link, an ignored one such as `node_modules` included), a changed git config or hook in the clone, a ledger or `.security` file changed,
     or a finding staged fixed or accepted, and when it staged nothing at all.
     Then it reapplies: a Critical or Warning finding stops the round for you to fix or accept. An open Advisory finding doesn't: the round prints the ones the review left
     open (`scripts/review.sh advisory`) before the push and files no issue, so file the follow-up yourself. It lands TicketManager's PR before the rest start
     (at once when TicketManager already matches the Template, with nothing to push), and the rest's PRs together.
     Its lock keeps a second `--auto` run out, not a person: don't run `reapply.sh` or the review by hand in a re-Apply worktree while it runs. It stops only where a person decides
     (findings that wait for one, a PR that doesn't land or can't be read, a failed reapply or review session), printing the command that decides it and the one that resumes.
     Fix a finding in an Owned file Template first, then add that PR to `--brings` and resume. `github/AutoRolloutRound.cs`'s header has the details.
   - **One repo:** `reapply.sh --brings '#<n>,#<n>' <repo>` (what `rollout.sh` runs, and the way to retry a repo that failed)
     prepares the `chore/reapply-baseline` worktree, merges the remote branch and `main`, commits `apply.sh`'s output alone,
     pushes through the gate (which asks for a review when Apply writes the coverage threshold,
     a rules file that loads in every session (the hand-off or the Markdown and YAML edit rules) or the script edit rules, an issue template, the reviewer agent,
     a Sandcastle prompt (intake, critique, plan, review or a role's), the local gate's check.sh, global.json, the edit-time lint hook,
     or another file the ledger reviews on a re-Apply; [pre-push-review.md](references/pre-push-review.md) has the full list),
     opens the re-Apply PR ready (or adds the commit to the open one) with the `baseline:apply` label, which `owned-files.yml`'s Owned files check needs to exempt it, and requests Copilot;
     it records Copilot's ask on the PR when the request doesn't register, so Claude Review runs (a first re-Apply PR has the old PR Auto-Merge).
     Its header comment has the details; name the head it prints in thread replies.
   - **Land:** `land.sh <owner/repo#n>...` watches the PRs and acts on the landing decision until each PR and its release-blog PR land
     ([automerge.md](references/automerge.md#landing-a-round)); start with `land.sh --once --dry-run`.
   - **Check:** `status.sh` prints one line per open PR across `github/repos.txt` with its next landing action, for a status update
     at any point ([automerge.md](references/automerge.md#status-and-the-landing-decision)).
   A change to `github/` (a new required check or label) is applied with `github-settings.sh --fix` once the repo reports the check.

## Start a new repo

> **Retired:** `apply.sh` and `reapply.sh` refuse this now. Use mpaulosky/workshop's [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md).

Follow `Support For New Projects/Instructions.md`: `git init`, then `apply.sh` on the empty repo, whose output is the first commit on `main`,
then `github-settings.sh --fix` once it's pushed.
