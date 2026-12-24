#!/usr/bin/env bash
# Checks the site with a throwaway key: serves it over HTTP with one release
# of bp, installs it in Debian and Fedora containers with the commands of the
# page, serves a second release beside it, then updates bp. The packages are
# built from a checkout of busypeopleapp/cli, whose dist/ is emptied.
#
#   scripts/check.sh [<cli>]   (../cli by default)
#
# Needs Docker, Go, and what `make snapshot` needs in cli.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cli="$(cd "${1:-${root}/../cli}" && pwd)"
tmp="$(mktemp -d)"
name="bp-packages-$$"
trap 'docker rm --force "${name}" "${name}-debian" "${name}-fedora" >/dev/null 2>&1 || true
	docker network rm "${name}" >/dev/null 2>&1 || true
	rm -rf "${tmp}"' EXIT

# quietly NAME COMMAND...: shows the output of a command only when it fails.
quietly() {
	local log="${tmp}/$1.log"
	shift
	"$@" >"${log}" 2>&1 || { cat "${log}"; exit 1; }
}

docker build --quiet --tag bp-packages-tools - >/dev/null <<'END'
FROM ubuntu:24.04
RUN apt-get update && apt-get install --yes --no-install-recommends apt-utils createrepo-c gpg gpg-agent gpgconf rpm
END
in_tools() {
	docker run --rm --user "$(id -u):$(id -g)" --env HOME=/tmp --env GPG_KEY_FILE=/work/signing.asc \
		--volume "${root}:/src:ro" --volume "${cli}:/cli:ro" --volume "${tmp}:/work" --workdir /src \
		bp-packages-tools "$@"
}

echo ">> Making a throwaway key"
# shellcheck disable=SC2016 # expanded by that bash
quietly key in_tools bash -euc '
	export GNUPGHOME="$(mktemp -d)"
	gpg() { command gpg --batch --quiet --pinentry-mode loopback --passphrase "a passphrase" "$@"; }
	gpg --quick-gen-key "bp check <check@example.com>" ed25519 cert never
	gpg --quick-add-key "$(gpg --list-keys --with-colons | awk -F: "/^fpr/ { print \$10; exit }")" ed25519 sign never
	GPG_SIGNING_KEY="$(gpg --armor --export-secret-subkeys)" GPG_PASSPHRASE="a passphrase" \
		/cli/packaging/signing-key.sh /work/signing.asc'

# release TAG: builds the packages of a release, a snapshot of the next patch
# version, and the site with those built so far.
mkdir -p "${tmp}/packages" "${tmp}/site"
release() {
	echo ">> Building the site with $1"
	quietly snapshot env GPG_KEY_FILE="${tmp}/signing.asc" GORELEASER_CURRENT_TAG="$1" make -C "${cli}" snapshot
	cp "${cli}"/dist/*.deb "${cli}"/dist/*.rpm "${tmp}/packages/"
	echo "busypeopleapp/cli $1" >>"${tmp}/releases.txt"
	# Built again from nothing, as the workflow does, in the folder served.
	find "${tmp}/site" -mindepth 1 -delete
	quietly site in_tools scripts/site.sh /cli /work/releases.txt /work/packages /work/site "http://${name}"
}

release v1.0.0
docker network create "${name}" >/dev/null
docker run --detach --name "${name}" --network "${name}" --volume "${tmp}/site:/site:ro" \
	busybox httpd -f -p 80 -h /site >/dev/null

# in_system SYSTEM SCRIPT: runs a script in the container of a system.
in_system() {
	if docker exec "${name}-$1" bash -euc "$2" >"${tmp}/$1.log" 2>&1; then
		echo "ok      $1: $(tail -n 1 "${tmp}/$1.log")"
	else
		echo "FAILED  $1"
		cat "${tmp}/$1.log"
		return 1
	fi
}
# both DEBIAN FEDORA: runs a script in each system, at the same time.
both() {
	local failed=0
	in_system debian "$1" &
	local debian=$!
	in_system fedora "$2" &
	wait "${debian}" || failed=1
	wait $! || failed=1
	return "${failed}"
}

docker run --detach --name "${name}-debian" --network "${name}" debian:stable-slim sleep 600 >/dev/null
docker run --detach --name "${name}-fedora" --network "${name}" fedora:latest sleep 600 >/dev/null
# curl is not in Debian's image: it is downloaded before Debian's own
# repositories are taken away.
quietly curl docker exec "${name}-debian" bash -euc '
	apt-get update && apt-get install --yes --no-install-recommends curl && rm -rf /etc/apt/sources.list.d/*'

echo ">> Installing the first release"
both "
	install -d /etc/apt/keyrings
	curl -fsSL -o /etc/apt/keyrings/busypeople.asc http://${name}/busypeople.asc
	curl -fsSL -o /etc/apt/sources.list.d/busypeople.sources http://${name}/deb/busypeople.sources
	apt-get -o APT::Update::Error-Mode=any update
	apt-get install --yes bp
	bp version | grep -F v1.0.1-next" "
	curl -fsSL -o /etc/yum.repos.d/busypeople.repo http://${name}/rpm/busypeople.repo
	dnf --repo=busypeople install --assumeyes bp
	bp version | grep -F v1.0.1-next"

release v1.1.0
echo ">> Updating to the second release"
both "
	apt-get -o APT::Update::Error-Mode=any update
	apt-get upgrade --yes
	bp version | grep -F v1.1.1-next" "
	dnf --repo=busypeople upgrade --refresh --assumeyes
	bp version | grep -F v1.1.1-next"
