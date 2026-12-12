# The Template is retired for the Workshop

**Status:** accepted (mpaulosky/Application_Factory#230). Decided in mpaulosky/Auth0-Management#563 and
mpaulosky/Auth0-Management#591. Implemented in `reapply.sh` and `apply.sh` (their `REPO_CI_BASELINE_RETIRED_OK`
refusals), `tests/reapply.test.sh` and `tests/apply.test.sh` (which pin the refusals and set the variable for the rest
of the Template's tests), and `SKILL.md`'s description and banner.

## Context

The Workshop, the software factory that builds a change from an issue, moved into its own repository,
[mpaulosky/workshop](https://github.com/mpaulosky/workshop), with an `apply.sh` of its own. From v0.2.2 that `apply.sh`
also brings the CI, release and git-hook process the Workshop's repositories run: it owns `release.yml`,
`backfill-blog-posts.yml`, `codeql.yml`, the C# release scripts in `.github/scripts/` and the pre-push hook, and seeds a
`ci.yml` with one `Checks` job running `factory/checks.sh`, and `dependabot.yml`. That process was built in
Auth0-Management, which never carried this Template; Articles moved to it from this Template.

A repository that both Templates Apply to has two owners of `.github/`, each overwriting the other's files at its next
Apply.

## Considered options

- **Delete the skill now (rejected):** repositories still carry its files and may need its `--dry-run` report or its
  references while they move, and a deletion is hard to walk back.
- **Leave it as it is (rejected):** a reapply or a rollout would put the Baseline's files back over a repository that
  moved to the Workshop.
- **Refuse only in `apply.sh` (rejected):** `reapply.sh` would still fetch, make its worktree and branch, and reset the
  `baseline:apply` label on GitHub before reaching it.
- **Refuse in `reapply.sh` first and in `apply.sh` as the backstop, unless `REPO_CI_BASELINE_RETIRED_OK=1`, and keep the
  skill (chosen):** nothing reaches a repository or GitHub, the tests still run, and `--dry-run` still reads Drift.

## Decisions

- The Template is retired. New repositories, and any that move, use mpaulosky/workshop and its
  [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md).
- `reapply.sh` refuses first, before it fetches, makes a worktree or calls `gh`, so a refused re-Apply touches neither
  the repository nor GitHub. A rollout that runs it per repository stops at that refusal and reports the repository as
  failed, changing nothing in it. `apply.sh` refuses a real Apply too, as the backstop, and writes nothing. Both name
  mpaulosky/workshop.
- `apply.sh --dry-run` still reports, so a repository's Drift can be read before it moves.
- Only exactly `REPO_CI_BASELINE_RETIRED_OK=1` lets them run as before. The Template's own tests set it; nothing else
  should.
- Nothing is deleted yet. The skill stays until the repositories that still carry the Baseline have moved.

## Consequences

- A repository still on the Baseline keeps its files and its CI, but can't be re-Applied: its next change to `.github/`
  comes from moving to the Workshop.
- `test.sh` and the Factory's CI keep running the Template's tests, which set the variable, until the skill is deleted.
- Deleting the skill, `github/repos.txt` and the rollout is a later issue, once `repos.txt`'s repositories have moved.
