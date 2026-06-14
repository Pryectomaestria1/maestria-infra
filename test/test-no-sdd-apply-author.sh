#!/usr/bin/env bash
# test/test-no-sdd-apply-author.sh
#
# Asserts that the branch's commit log has no commits authored
# by 'SDD-Apply <apply@local>'. The previous fix agent used that
# identity, which leaked into the branch log as AI attribution
# (the user's commit convention forbids "Co-Authored-By" or AI
# attribution).
#
# The W1 fix rewrites the affected commits with the human's
# identity using:
#   GIT_SEQUENCE_EDITOR="sed -i -e 's/^pick /edit /'" \
#     git rebase -i --exec 'git commit --amend --reset-author --no-edit' <parent>
#
# Exits 0 when no SDD-Apply or apply@local entries remain in the
# branch's author list; non-zero otherwise. Run via:
#   bash test/test-no-sdd-apply-author.sh
# from the repo root. The branch under test is the current HEAD
# (run from the feature branch). Override the base branch with
# BASE_BRANCH env var if needed.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BRANCH=$(git rev-parse --abbrev-ref HEAD)
BASE_BRANCH=${BASE_BRANCH:-main}

cd "$REPO_ROOT" || { echo "FAIL: could not cd to $REPO_ROOT"; exit 1; }

# Use --format='%an <%ae>' to catch BOTH the display name and the
# email — the old commits had 'SDD-Apply <apply@local>' together.
AUTHORS=$(git log --format='%an <%ae>' "$BASE_BRANCH..$BRANCH" | sort -u)

if [ -z "$AUTHORS" ]; then
  echo "FAIL: no commits found on $BRANCH (ahead of $BASE_BRANCH). Nothing to verify."
  exit 1
fi

failed=0
if echo "$AUTHORS" | grep -q 'SDD-Apply'; then
  echo "FAIL: branch $BRANCH has commits authored by 'SDD-Apply':"
  echo "$AUTHORS" | grep 'SDD-Apply' | sed 's/^/  /'
  failed=1
fi

if echo "$AUTHORS" | grep -q 'apply@local'; then
  echo "FAIL: branch $BRANCH has commits with email 'apply@local':"
  echo "$AUTHORS" | grep 'apply@local' | sed 's/^/  /'
  failed=1
fi

if [ "$failed" -ne 0 ]; then
  echo ""
  echo "All authors on $BRANCH:"
  echo "$AUTHORS" | sed 's/^/  /'
  exit 1
fi

echo "PASS: branch $BRANCH has no 'SDD-Apply' or 'apply@local' authors"
echo ""
echo "All authors on $BRANCH (ahead of $BASE_BRANCH):"
echo "$AUTHORS" | sed 's/^/  /'
