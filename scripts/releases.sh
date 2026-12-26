#!/bin/sh
# Lists the releases to serve, newest first, as "<repository> <tag>" lines:
# the last ones of each of REPOSITORIES ("busypeopleapp/cli:5
# busypeopleapp/desktop:2"), written <repository>:<how many>. Only the tags of
# a version count (v1.2.3), without the drafts. An app that has no stable
# version yet has its betas (v1.2.3-beta.1) served, then stable versions only.
set -eu

for entry in ${REPOSITORIES:-busypeopleapp/cli:5 busypeopleapp/desktop:2}; do
	repository=${entry%:*}
	keep=${entry##*:}
	releases=$(gh release list --repo "$repository" --exclude-drafts --limit 100 \
		--json tagName --jq '.[].tagName')
	stable=$(printf '%s\n' "$releases" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' || true)
	betas=$(printf '%s\n' "$releases" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+-beta\.[0-9]+$' || true)
	printf '%s\n' "${stable:-$betas}" | sed '/^$/d' | head -n "$keep" | sed "s|^|$repository |"
done
