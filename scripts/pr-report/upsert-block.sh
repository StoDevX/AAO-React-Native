#!/usr/bin/env bash
# Puts a block (a markdown file; see comment-blocks.mjs) into the pull
# request's report comment, replacing the one already there. Without a comment
# it posts one that holds only the block, which the report then fills in.
# Never fails the job.
set -uo pipefail

block_file=$1
marker=$(node -p "require('./scripts/pr-report/render.mjs').MARKER") \
	|| { echo "::warning::Could not read the report marker."; exit 0; }
comments="repos/${GITHUB_REPOSITORY}/issues/${PR_NUMBER}/comments"

# A failed search is not a missing comment: posting then could make a second.
found=$(gh api --paginate "$comments" \
	--jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | contains(\"$marker\"))) | .id") \
	|| { echo "::warning::Could not look for the PR report comment."; exit 0; }
existing=$(head -n 1 <<<"$found")

merged=$(mktemp)
if [ -z "$existing" ]; then
	{ echo "$marker"; cat "$block_file"; } > "$merged"
	gh api --method POST "$comments" -F "body=@${merged}" >/dev/null \
		|| echo "::warning::Could not post the PR report comment."
	exit 0
fi

old=$(mktemp)
gh api "repos/${GITHUB_REPOSITORY}/issues/comments/${existing}" --jq .body > "$old" \
	|| { echo "::warning::Could not read the PR report comment."; exit 0; }
node scripts/pr-report/comment-blocks.mjs splice "$old" "$block_file" > "$merged" \
	|| { echo "::warning::Could not put the block in the comment."; exit 0; }
gh api --method PATCH "repos/${GITHUB_REPOSITORY}/issues/comments/${existing}" -F "body=@${merged}" >/dev/null \
	|| echo "::warning::Could not edit the PR report comment."
