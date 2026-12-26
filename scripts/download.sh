#!/bin/sh
# Downloads the deb and rpm packages of the releases listed by releases.sh,
# and checks that the publish workflow of their repository built each one,
# from the tag of the release (GitHub's build attestations). A deb is not
# signed itself: this check comes before our signature covers it.
#
#   scripts/download.sh <releases> <packages>
set -eu

releases=$1
packages=$2

mkdir -p "$packages"
while read -r repository tag; do
	dir="$packages/$repository/$tag"
	mkdir -p "$dir"
	gh release download "$tag" --repo "$repository" --pattern '*.deb' --pattern '*.rpm' --dir "$dir" < /dev/null
	for file in "$dir"/*; do
		gh attestation verify "$file" --repo "$repository" --source-ref "refs/tags/$tag" \
			--signer-workflow "$repository/.github/workflows/publish.yml" < /dev/null
		# apt's index takes a deb only when its name ends in _<architecture>.deb.
		name=$(basename "$file" | sed -E 's/-(amd64|arm64)\.deb$/_\1.deb/')
		mv "$file" "$packages/$name"
	done
done < "$releases"
