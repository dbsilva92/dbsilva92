#!/usr/bin/env bash
# Writes aggregate public activity totals between the STATS markers in README.md.
# Needs: gh, jq, GH_TOKEN (the default workflow token is enough). Prints totals only,
# never repo names. Set STATS_JSON to a file to test offline.
set -euo pipefail

login="${GITHUB_REPOSITORY_OWNER:?}"
readme="README.md"

if [ -n "${STATS_JSON:-}" ]; then
  data="$(cat "$STATS_JSON")"
else
  data="$(gh api graphql -f login="$login" -f query='
    query($login: String!) {
      user(login: $login) {
        contributionsCollection {
          totalCommitContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalIssueContributions
          restrictedContributionsCount
        }
      }
    }')"
fi

block="$(jq -r '.data.user.contributionsCollection |
  "| Last 12 months | Count |\n|---|---|\n" +
  "| Commits | \(.totalCommitContributions) |\n" +
  "| Pull requests | \(.totalPullRequestContributions) |\n" +
  "| Code reviews | \(.totalPullRequestReviewContributions) |\n" +
  "| Issues | \(.totalIssueContributions) |\n" +
  "| Private contributions | \(.restrictedContributionsCount) |"' <<<"$data")"

# Only numbers are allowed through, as a guard against anything unexpected.
if grep -qE '[A-Za-z]{3,}' <<<"$(sed -n '3,$p' <<<"$block" | sed 's/^| [A-Za-z ]* |//')"; then
  echo "Unexpected non-numeric output, aborting" >&2; exit 1
fi

tmp="$(mktemp)"
awk -v block="$block" -v date="$(date -u +%F)" '
  /<!--STATS:START-->/ {print; print block; print ""; print "_Updated " date "_"; skip=1; next}
  /<!--STATS:END-->/   {skip=0}
  !skip {print}
' "$readme" > "$tmp"
mv "$tmp" "$readme"
