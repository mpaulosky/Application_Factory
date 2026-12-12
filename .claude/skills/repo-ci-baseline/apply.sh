#!/usr/bin/env bash
# Apply the repo-ci-baseline Template to a repo: the first step of Standardize.
#
#   apply.sh [--dry-run] <target-repo>
#
# Retired: the Template is retired for mpaulosky/workshop (the skill's docs/adr/0013). A real Apply is refused unless
# REPO_CI_BASELINE_RETIRED_OK=1, which only the Template's own tests set; --dry-run still reports.
#
# Owned files (template/owned) overwrite the repo's copy, mode included, except a repo's own sandbox gate named
# .sandcastle/check.sh, which is kept and reported as a conflict. Seed files
# (template/seed) are written only where the repo has none, with {{OWNER}},
# {{REPO}}, {{SOLUTION}} and {{YEAR}} (this year) filled in. Then core.hooksPath is pointed at
# .github/hooks. The one thing Apply deletes is a retired Owned file (retired.txt beside this script: the SHA-256 of
# every version the Template shipped, then the path), and only when the repo's copy is a regular file byte-identical
# to one of those versions; a changed copy, a symlink or a folder there is kept and reported. A retired path still in
# the Template, or one that is absolute, names `.`, `..` or `.git`, or has an empty part, stops Apply before it writes
# anything. Sandcastle's files (.sandcastle/, its
# workflow and the Seed skills list the workflow reads, the hand-off rules
# .claude/rules/sandcastle-hand-off.md, and the package.json and
# pnpm-workspace.yaml it runs with) go only into a repo with a .sandcastle/
# folder or no commits yet (docs/adr/0006).
#
# The report lists what Adapt has to look at: Owned files whose local copy
# differed (drift to drop, or a local fix to move into the Template first),
# Seed files left alone, leftovers the Template doesn't cover, and known
# conflicts.
#
# --dry-run prints the same report and changes nothing, on any branch.
# A real run needs a clean worktree on a branch other than main, preview or
# dev, or a repo with no commits yet.
set -euo pipefail

usage() {
  echo "usage: apply.sh [--dry-run] <target-repo>" >&2
  echo "  retired: a real Apply needs REPO_CI_BASELINE_RETIRED_OK=1 (the Template's tests only); use mpaulosky/workshop" >&2
  exit 2
}

dry_run=false
target=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    -h | --help) usage ;;
    -*)
      echo "apply.sh: unknown option '$arg'" >&2
      usage
      ;;
    *)
      [[ -z "$target" ]] || usage
      target="$arg"
      ;;
  esac
done
[[ -n "$target" ]] || usage

# ── Retired (the skill's ADR 0013) ──────────────────────────────────────────
# The Workshop (mpaulosky/workshop) now carries this CI, release and hook process. A real Apply is refused so a repo
# doesn't get two owners of .github/; --dry-run still reports. The Template's own tests set REPO_CI_BASELINE_RETIRED_OK=1.
if [[ "$dry_run" == false && "${REPO_CI_BASELINE_RETIRED_OK:-}" != 1 ]]; then
  cat >&2 << 'MSG'
apply.sh: the repo-ci-baseline Template is retired
(.claude/skills/repo-ci-baseline/docs/adr/0013-the-template-is-retired-for-the-workshop.md).
Use mpaulosky/workshop instead: its apply.sh brings the same CI, release and git-hook process with the Workshop.
See https://github.com/mpaulosky/workshop/blob/main/ADOPTING.md
MSG
  exit 1
fi

skill_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
owned_dir="$skill_dir/template/owned"
seed_dir="$skill_dir/template/seed"
retired_file="$skill_dir/retired.txt"

# ── Retired Owned files ─────────────────────────────────────────────────────
# retired.txt holds `<sha256>  <path>` lines, as sha256sum prints them, one for each version of a retired Owned file the
# Template shipped; `#` lines and blank lines are skipped. A path that is still in the Template, or one that could reach
# outside the repo or into .git, is refused here, before anything is written.
declare -A retired_hashes=()
retired_paths=()
if [[ -f "$retired_file" ]]; then
  line_no=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    line_no=$((line_no + 1))
    line="${line%$'\r'}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    if [[ ! "$line" =~ ^([0-9a-f]{64})\ \ (.+)$ ]]; then
      echo "apply.sh: retired.txt line $line_no isn't '<sha256>  <path>'" >&2
      exit 1
    fi
    hash="${BASH_REMATCH[1]}"
    rel="${BASH_REMATCH[2]}"
    case "/$rel/" in
      //* | *//* | */./* | */../* | */.git/*)
        echo "apply.sh: retired.txt line $line_no: '$rel' must be a path inside the repo, relative, with no empty, '.', '..' or '.git' part" >&2
        exit 1
        ;;
    esac
    if [[ -e "$owned_dir/$rel" || -L "$owned_dir/$rel" || -e "$seed_dir/$rel" || -L "$seed_dir/$rel" ]]; then
      echo "apply.sh: retired.txt line $line_no: '$rel' is retired but still in the Template; remove one or the other" >&2
      exit 1
    fi
    [[ -n "${retired_hashes[$rel]+x}" ]] || retired_paths+=("$rel")
    retired_hashes["$rel"]+=" $hash "
  done < "$retired_file"
fi

if ! git -C "$target" rev-parse --is-inside-work-tree &> /dev/null; then
  echo "apply.sh: '$target' is not a git work tree" >&2
  exit 1
fi
target="$(git -C "$target" rev-parse --show-toplevel)"

# ── Guards ──────────────────────────────────────────────────────────────────
if ! $dry_run; then
  if git -C "$target" rev-parse --verify --quiet HEAD > /dev/null; then
    branch="$(git -C "$target" symbolic-ref --quiet --short HEAD || true)"
    case "$branch" in
      "")
        echo "apply.sh: HEAD is detached; check out a work branch first" >&2
        exit 1
        ;;
      main | preview | dev)
        echo "apply.sh: refusing to apply on '$branch'; create a branch such as chore/standardize-baseline" >&2
        exit 1
        ;;
    esac
    if [[ -n "$(git -C "$target" status --porcelain)" ]]; then
      echo "apply.sh: the worktree has uncommitted or untracked changes; commit or stash them first" >&2
      exit 1
    fi
  fi
fi

# Sandcastle's files (.sandcastle/, its workflow and the skills list that workflow reads, the hand-off rules file, and the package.json and
# pnpm-workspace.yaml it runs with; sandcastle_path() is the list of record) go only into a repo that runs Sandcastle, or a new one (ADR 0006): a repo starts using it by creating .sandcastle/ and Applying again.
with_sandcastle=false
if [[ -d "$target/.sandcastle" ]] || ! git -C "$target" rev-parse --verify --quiet HEAD > /dev/null; then with_sandcastle=true; fi
# The local review's skills (pre-push-review and its hardening-review loop), agent and script too: its ledger is .sandcastle/lib/review-ledger.mts.
sandcastle_path() {
  [[ "$1" == .sandcastle/* || "$1" == package.json || "$1" == pnpm-workspace.yaml || "$1" == scripts/review.sh ||
    "$1" == .github/workflows/sandcastle.yml || "$1" == .github/ci/sandcastle-skills.txt ||
    "$1" == .claude/agents/pre-push-reviewer.md || "$1" == .claude/skills/pre-push-review/* ||
    "$1" == .claude/skills/hardening-review/* ||
    "$1" == .claude/rules/sandcastle-hand-off.md ]]
}

# The ledger imports REPO_SLUG and NOT_OWNED_BASELINE_PATHS from the repo's
# .sandcastle/lib/repo-config.mts, a Seed file Apply never rewrites, and Sandcastle's
# build.mts and host-review.mts import the ledger. A repo whose own copy lacks them
# would fail to load Sandcastle (every push, its re-Apply's too), so Apply stops before
# it writes anything until both are on its main, each as a one-line
# `export const NAME` or `export let NAME`. With no repo-config.mts yet, the Seed brings them.
if $with_sandcastle && [[ -f "$target/.sandcastle/lib/repo-config.mts" ]] \
  && ! { grep -qE '^export[[:space:]]+(const|let)[[:space:]]+REPO_SLUG\b' "$target/.sandcastle/lib/repo-config.mts" \
    && grep -qE '^export[[:space:]]+(const|let)[[:space:]]+NOT_OWNED_BASELINE_PATHS\b' "$target/.sandcastle/lib/repo-config.mts"; }; then
  echo "apply.sh: the repo's .sandcastle/lib/repo-config.mts lacks REPO_SLUG or NOT_OWNED_BASELINE_PATHS as a one-line export const. Add both on main in a PR of its own (references/pre-push-review.md, Adapting step 1), then Apply again" >&2
  exit 1
fi

# .sandcastle/check.sh is Owned, but a repo whose GATE_COMMAND or GATE_SCRIPT names it uses it as its sandbox gate (IssueManager,
# IssueTracker and TicketManager did). The Owned script only type-checks and tests .sandcastle/, so replacing the gate with it would
# pass the sandbox without the repo's lints, build and tests: Apply keeps that copy until the repo renames it. This reads no TypeScript
# (a parser written in sed was wrong in a new way every round): it keeps the copy when check.sh, as a name or at the end of any path,
# appears on a line that mentions GATE_COMMAND or GATE_SCRIPT or in the ten lines after one, in repo-config.mts or the older
# config.mts. A formatter's wrapped value, a string or a glob can't hide it, but a value that starts more than ten lines after the name
# can. A line whose first text is a comment marker (`//`, `/*`, `*`) is skipped, apart from whatever follows its first `*/`, unless it names
# GATE_COMMAND or GATE_SCRIPT itself: the previous Seed's comments gave `.sandcastle/check.sh` as an example, and a repo that kept them
# has no such gate. A trailing comment on a value line, or another constant in the window, is a false match, which only adds a conflict
# to report (put the text on a comment line of its own, or out of the window). A value built from another constant is not followed.
# grep runs with -a so a stray non-UTF-8 byte can't turn a line into a "binary file matches" notice, awk runs under LC_ALL=C so its
# regexes see bytes, and a config the scan can't read stops Apply before it writes anything.
gate_window_lines=10
gate_check_kept=false
if $with_sandcastle && [[ -f "$target/.sandcastle/check.sh" ]]; then
  for gate_config in "$target/.sandcastle/lib/repo-config.mts" "$target/.sandcastle/lib/config.mts"; do
    [[ -f "$gate_config" ]] || continue
    gate_status=0
    gate_window="$(grep -a -h -A"$gate_window_lines" -E 'GATE_(COMMAND|SCRIPT)' "$gate_config")" || gate_status=$?
    if ((gate_status == 0)); then
      # A line that starts with a comment marker counts only for the text after its first `*/` (a `/* note */ ".sandcastle/check.sh", /* x */`
      # element still does), and only when it names no gate itself; a `//` line is skipped whole.
      printf '%s\n' "$gate_window" | LC_ALL=C awk '
        /^[ \t]*\/\// && !/GATE_(COMMAND|SCRIPT)/ { next }
        /^[ \t]*(\/\*|\*)/ && !/GATE_(COMMAND|SCRIPT)/ { i = index($0, "*/"); if (!i) next; $0 = substr($0, i + 2) }
        /(^|[^A-Za-z0-9_.-])check\.sh([^A-Za-z0-9_.-]|$)/ { found = 1 }
        END { exit found ? 0 : 1 }' || gate_status=$?
      if ((gate_status == 0)); then gate_check_kept=true; fi
    fi
    if ((gate_status > 1)); then
      echo "apply.sh: can't read $gate_config, so it can't tell whether the config names .sandcastle/check.sh as the sandbox gate; fix it and Apply again" >&2
      exit 1
    fi
  done
fi

# ── Placeholder values ──────────────────────────────────────────────────────
owner=""
repo=""
remote_url="$(git -C "$target" remote get-url origin 2> /dev/null || true)"
if [[ "$remote_url" =~ github\.com[:/]([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)$ ]]; then
  owner="${BASH_REMATCH[1]}"
  repo="${BASH_REMATCH[2]%.git}"
fi
solution=""
mapfile -t slnx < <(find "$target" -maxdepth 1 -name '*.slnx' -printf '%f\n')
if [[ ${#slnx[@]} -eq 1 && "${slnx[0]}" =~ ^([A-Za-z0-9_.-]+)\.slnx$ ]]; then
  solution="${BASH_REMATCH[1]}"
fi

# {{YEAR}} is the year Apply writes the file: the LICENSE of a repo that has none, so a new project gets its creation year and
# an existing one keeps the year it has (a Seed file is never overwritten). APPLY_YEAR is for tests.
year="${APPLY_YEAR:-$(date +%Y)}"
[[ "$year" =~ ^[0-9]{4}$ ]] || {
  echo "APPLY_YEAR must be a four-digit year, not '$year'" >&2
  exit 1
}

fill_placeholders() {
  local file="$1"
  sed -i "s/{{YEAR}}/$year/g" "$file"
  [[ -n "$owner" ]] && sed -i "s/{{OWNER}}/$owner/g" "$file"
  [[ -n "$repo" ]] && sed -i "s/{{REPO}}/$repo/g" "$file"
  [[ -n "$solution" ]] && sed -i "s/{{SOLUTION}}/$solution/g" "$file"
  return 0
}

# Template files, minus caches a local test run may have left behind.
list_files() {
  (cd "$1" && find . -type f \
    -not -path '*/__pycache__/*' -not -path '*/.pytest_cache/*' -not -name '*.pyc' \
    -printf '%P\n' | LC_ALL=C sort)
}

# Content alone isn't enough: a hook that lost its execute bit never runs.
same_exec_bit() {
  if [[ -x "$1" ]]; then [[ -x "$2" ]]; else [[ ! -x "$2" ]]; fi
}

owned_added=()
owned_changed=()
owned_same=0
seed_written=()
seed_skipped=()
unfilled=()
sandcastle_left=()

# ── Owned ───────────────────────────────────────────────────────────────────
while IFS= read -r rel; do
  if ! $with_sandcastle && sandcastle_path "$rel"; then
    sandcastle_left+=("$rel")
    continue
  fi
  if $gate_check_kept && [[ "$rel" == .sandcastle/check.sh ]]; then continue; fi
  src="$owned_dir/$rel"
  dst="$target/$rel"
  if [[ ! -e "$dst" ]]; then
    owned_added+=("$rel")
  elif cmp -s "$src" "$dst" && same_exec_bit "$src" "$dst"; then
    owned_same=$((owned_same + 1))
    continue
  else
    owned_changed+=("$rel")
  fi
  if ! $dry_run; then
    mkdir -p "$(dirname "$dst")"
    command cp -f --preserve=mode "$src" "$dst"
  fi
done < <(list_files "$owned_dir")

# ── Seed ────────────────────────────────────────────────────────────────────
while IFS= read -r rel; do
  if ! $with_sandcastle && sandcastle_path "$rel"; then
    sandcastle_left+=("$rel")
    continue
  fi
  src="$seed_dir/$rel"
  dst="$target/$rel"
  if [[ -e "$dst" ]]; then
    seed_skipped+=("$rel")
    continue
  fi
  seed_written+=("$rel")
  if ! $dry_run; then
    mkdir -p "$(dirname "$dst")"
    command cp -f --preserve=mode "$src" "$dst"
    fill_placeholders "$dst"
    # Only Apply's own three: Sandcastle fills its prompts' {{NAME}}s when it runs them.
    grep -qE '\{\{(OWNER|REPO|SOLUTION)\}\}' "$dst" && unfilled+=("$rel")
  elif { [[ -z "$owner" ]] && grep -q '{{OWNER}}' "$src"; } \
    || { [[ -z "$repo" ]] && grep -q '{{REPO}}' "$src"; } \
    || { [[ -z "$solution" ]] && grep -q '{{SOLUTION}}' "$src"; }; then
    unfilled+=("$rel")
  fi
done < <(list_files "$seed_dir")

# ── Retired: removed when identical to a shipped version, otherwise kept ────
# Only a regular file whose folder resolves inside the repo is compared: a symlink (to anywhere), a folder, or a file
# reached through a symlinked folder is kept and reported, never followed. A path already gone is not mentioned.
retired_removed=()
retired_kept=()
target_real="$(cd "$target" && pwd -P)"
for rel in "${retired_paths[@]}"; do
  dst="$target/$rel"
  [[ -e "$dst" || -L "$dst" ]] || continue
  parent=""
  [[ -d "$(dirname "$dst")" ]] && parent="$(cd "$(dirname "$dst")" && pwd -P)"
  if [[ -L "$dst" || ! -f "$dst" || -z "$parent" || ("$parent" != "$target_real" && "$parent" != "$target_real"/*) ]]; then
    retired_kept+=("$rel (not a regular file in the repo)")
    continue
  fi
  sum="$(sha256sum < "$dst")" || {
    echo "apply.sh: can't read $rel to compare it with the retired versions" >&2
    exit 1
  }
  sum="${sum%% *}"
  if [[ "${retired_hashes[$rel]}" == *" $sum "* ]]; then
    retired_removed+=("$rel")
    $dry_run || command rm -f -- "$dst"
  else
    retired_kept+=("$rel")
  fi
done

if ! $dry_run; then
  git -C "$target" config core.hooksPath .github/hooks
fi

# ── Leftovers: files in the Template's directories that it doesn't carry ────
declare -A in_template=()
while IFS= read -r rel; do in_template["$rel"]=1; done < <(
  list_files "$owned_dir"
  list_files "$seed_dir"
)
leftovers=()
for dir in .github/workflows .github/hooks .github/scripts; do
  [[ -d "$target/$dir" ]] || continue
  while IFS= read -r rel; do
    # A retired file is reported once, in its own section.
    [[ -n "${in_template[$rel]:-}" || -n "${retired_hashes[$rel]+x}" ]] || leftovers+=("$rel")
  done < <(list_files "$target/$dir" | sed "s|^|$dir/|")
done

# ── Known conflicts ─────────────────────────────────────────────────────────
conflicts=()
for f in .markdownlint.json .markdownlint.jsonc .markdownlint.yaml .markdownlint.yml .markdownlintrc; do
  [[ -e "$target/$f" ]] && conflicts+=("$f overrides the rules in .markdownlint-cli2.jsonc; delete it, then run markdownlint-cli2 --fix")
done
# A second copy of the commit rules drifts from the Owned one (IssueManager's and
# Articles' weren't even conventional commits); CLAUDE.md links docs/PROCESS.md instead.
for f in .copilot-commit-message-instructions.md .claude/rules/git-commit.md; do
  [[ -e "$target/$f" ]] && conflicts+=("$f duplicates .github/instructions/git-commit-instructions.md; delete it, and point CLAUDE.md at docs/PROCESS.md")
done
$gate_check_kept && conflicts+=(".sandcastle/check.sh is Owned, but this repo's GATE_COMMAND or GATE_SCRIPT runs it as its sandbox gate, so Apply kept the copy; rename it (e.g. to .sandcastle/sandbox-gate.sh), point both at the new name, and Apply again; if nothing runs it as a gate, put the text that names check.sh (a trailing comment, another constant) on a comment line of its own that names neither GATE_COMMAND nor GATE_SCRIPT, or more than ten lines after them")
if [[ -d "$target/.squad" ]] || compgen -G "$target/.github/workflows/squad-*" > /dev/null; then
  conflicts+=("squad is still installed (.squad/ or squad-* workflows); run the remove-squad skill before Applying")
fi

# ── Report ──────────────────────────────────────────────────────────────────
section() {
  local title="$1"
  shift
  echo
  echo "$title ($#)"
  local item
  for item in "$@"; do echo "  $item"; done
}

if $dry_run; then
  echo "Dry run: nothing was changed in $target"
  verb="would be"
else
  echo "Applied the Template to $target"
  verb="were"
fi
echo "Placeholders: OWNER=${owner:-?} REPO=${repo:-?} SOLUTION=${solution:-?}"
section "Owned files that $verb added" "${owned_added[@]}"
section "Owned files that $verb overwritten (drift: drop it, or move a local fix into the Template first)" "${owned_changed[@]}"
echo
echo "Owned files already identical: $owned_same"
echo "Sandcastle files left out (the repo has no .sandcastle/; create it and Apply again to add them): ${#sandcastle_left[@]}"
section "Retired Owned files that $verb removed" "${retired_removed[@]}"
section "Retired Owned files kept because they differ from every version the Template shipped (delete, or keep as repo-specific)" "${retired_kept[@]}"
section "Seed files that $verb written" "${seed_written[@]}"
section "Seed files skipped because the repo has its own (review against the Template in Adapt)" "${seed_skipped[@]}"
section "Seed files with unfilled placeholders" "${unfilled[@]}"
section "Leftovers the Template doesn't carry (delete, keep as repo-specific, or move into the Template)" "${leftovers[@]}"
section "Conflicts" "${conflicts[@]}"
