#!/usr/bin/env bash
#
# Builds the "directory" branch: the plugin as Anthropic's plugin directory accepts it.
#
# The directory refuses every image in a plugin except its icon, text that names an image file,
# and scripts. The main branch has all three, for the page on GitHub. So the directory tracks
# the "directory" branch, which this script makes from what is committed on main:
#
#   - assets/, scripts/ and .github/ are left out
#   - the README loses its HTML blocks (banner, link row, figures) and gains a plain title
#   - the README loses its install steps: the directory refuses commands and names of settings
#     folders in a plugin's text, and a listing installs the plugin itself
#
# A workflow runs it on each push to main, with --new-version-only: the branch then moves only
# when the version in .claude-plugin/plugin.json is new, so the directory sees releases and
# not every push. To do the same by hand, or to force it for the same version:
#
#   scripts/directory-branch/procedure.sh
#   git push origin directory
#
# It changes no file in the working folder and does not switch branches.

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

source_branch="main"
target_branch="directory"
source_commit="$(git rev-parse --short "$source_branch")"
version="$(git show "$source_branch:.claude-plugin/plugin.json" | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p')"

export GIT_INDEX_FILE
GIT_INDEX_FILE="$(mktemp)"
trap 'rm -f "$GIT_INDEX_FILE"' EXIT

git read-tree "$source_branch"
git rm --cached -r -q --ignore-unmatch assets scripts .github

readme="$(
	printf '# Production Expectations\n\n'
	printf 'A skill for coding agents that build software to monitor and repair itself, under expectations a person sets.\n\n'
	git show "$source_branch:README.md" | perl -0pe '
		s/<p align="center">.*?<\/p>\n*//gs;
		s/^> \[!NOTE\]\n//m;
		s/ The figures on this page come from it\.//;
		s/In Claude Code, install it as a plugin:.*?(?=The first time in a project)//s;
		s/\n{3,}/\n\n/g;
	'
)"
blob="$(printf '%s\n' "$readme" | git hash-object -w --stdin)"
git update-index --cacheinfo "100644,$blob,README.md"

if printf '%s\n' "$readme" | grep -nE '/plugin |\.claude/|[Ii]nstall'; then
	echo "Install steps would be in the README on $target_branch (lines above)." >&2
	exit 1
fi

# Nothing but the icon may be an image, and no text may name an image file.
images="$(git ls-files | grep -iE '\.(png|jpe?g|gif|webp|svg|ico|bmp|tiff?|woff2?|ttf|otf)$' | grep -vx '.claude-plugin/icon.png' || true)"
if [ -n "$images" ]; then
	echo "Images or fonts other than the icon would be on $target_branch:" >&2
	echo "$images" >&2
	exit 1
fi
named="$(git ls-files | grep -vx -e '.claude-plugin/icon.png' -e '.claude-plugin/plugin.json' | while read -r file; do
	git show ":$file" | grep -inE '\.(png|jpe?g|gif|webp|svg|ico)\b' | sed "s|^|$file:|" || true
done)"
if [ -n "$named" ]; then
	echo "Text that names an image file would be on $target_branch:" >&2
	echo "$named" >&2
	exit 1
fi
if git ls-files | grep -qiE '\.(html?|sh|js|ts|py)$'; then
	echo "A script or program would be on $target_branch:" >&2
	git ls-files | grep -iE '\.(html?|sh|js|ts|py)$' >&2
	exit 1
fi

tree="$(git write-tree)"
parent="$(git rev-parse -q --verify "refs/heads/$target_branch" || true)"
if [ -n "$parent" ] && [ "${1:-}" = "--new-version-only" ]; then
	listed="$(git show "$parent:.claude-plugin/plugin.json" | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p')"
	if [ "$listed" = "$version" ]; then
		echo "$target_branch already holds version $version. Raise the version on $source_branch to release."
		exit 0
	fi
fi
if [ -n "$parent" ] && [ "$(git rev-parse "$parent^{tree}")" = "$tree" ]; then
	echo "$target_branch already holds $source_branch at $source_commit. Nothing to do."
	exit 0
fi

commit="$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "Version $version, from $source_branch at $source_commit")"
git update-ref "refs/heads/$target_branch" "$commit"

echo "$target_branch is now $(git rev-parse --short "$commit"): version $version, from $source_branch at $source_commit."
echo "Publish it with: git push origin $target_branch"
