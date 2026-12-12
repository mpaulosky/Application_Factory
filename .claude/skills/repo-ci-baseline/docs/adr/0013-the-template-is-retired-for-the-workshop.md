# The Template is retired for the Workshop

**Status:** accepted (mpaulosky/Application_Factory#230). Decided in mpaulosky/Auth0-Management#563 and
mpaulosky/Auth0-Management#591.

## Context

The Workshop, the software factory that builds a change from an issue, moved into its own repository,
[mpaulosky/workshop](https://github.com/mpaulosky/workshop), with an `apply.sh` of its own. From v0.2.2 that `apply.sh`
also brings the CI, release and git-hook process the Workshop's repositories run: it owns `release.yml`,
`backfill-blog-posts.yml`, `codeql.yml`, the C# release scripts in `.github/scripts/` and the pre-push hook, and seeds a
`ci.yml` with one `Checks` job running `factory/checks.sh`, and `dependabot.yml`. Auth0-Management and Articles moved to
it from this Template.

A repository that both Templates Apply to has two owners of `.github/`, each overwriting the other's files at its next
Apply.

## Decision

- The Template is retired. New repositories, and any that move, use mpaulosky/workshop and its
  [ADOPTING.md](https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md).
- `apply.sh` refuses a real Apply, naming mpaulosky/workshop, and writes nothing; `reapply.sh` and the rollout, which call
  it, stop there too. `--dry-run` still reports, so a repository's Drift can be read before it moves.
- The Template's own tests set `REPO_CI_BASELINE_RETIRED_OK=1`, which lets `apply.sh` run as before. Nothing else should.
- Nothing is deleted yet. The skill stays until the repositories that still carry the Baseline have moved; deleting it
  is a later issue.

## Considered Options

- **Delete the skill now**: repositories still carry its files and may need its `--dry-run` report or its references
  while they move, and a deletion is hard to walk back.
- **Leave it as it is**: a reapply or a rollout would put the Baseline's files back over a repository that moved to the
  Workshop.
