#!/bin/sh
# Lists the releases to serve, newest first, as "<repository> <tag>" lines:
# the last KEEP ones (10) of each of REPOSITORIES (busypeopleapp/cli),
# without the drafts and the pre-releases.
set -eu

for repository in ${REPOSITORIES:-busypeopleapp/cli}; do
	gh release list --repo "$repository" --exclude-drafts --exclude-pre-releases --limit "${KEEP:-10}" \
		--json tagName --jq ".[] | \"$repository \" + .tagName"
done
