#!/bin/sh
# Builds the site: the signed apt and rpm repositories, made by cli's
# packaging/repository.sh, a page that says how to use them, and the list of
# the releases served, which tells the next run whether there is a new one.
#
#   scripts/site.sh <cli> <releases> <packages> <site> <url>
#
#   <cli>        a checkout of busypeopleapp/cli
#   <releases>   the list written by releases.sh
#   <packages>   the folder of the packages
#   <site>       the folder to write
#   <url>        where the site is served
#
# GPG_KEY_FILE is the file cli's packaging/signing-key.sh writes.
set -eu

cli=$1
releases=$2
packages=$3
site=$4
url=${5%/}

"$cli/packaging/repository.sh" "$packages" "$site" "$url"
cp "$releases" "$site/releases.txt"

cat > "$site/index.html" <<END
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BusyPeople packages</title>
<style>
:root { color-scheme: light dark; }
body { font: 1rem/1.5 system-ui, sans-serif; max-width: 50rem; margin: 2rem auto; padding: 0 1rem; }
pre { overflow-x: auto; padding: 1rem; border: 1px solid; border-radius: .5rem; }
</style>
</head>
<body>
<main>
<h1>BusyPeople packages</h1>
<p>The apt and rpm repositories of the BusyPeople <a href="https://docs.busypeople.app/en/apps/desktop/">desktop app</a>, in beta, and of <a href="https://docs.busypeople.app/en/cli/install/">bp</a>, the command line app. Add the repository once, then install one or both: your system checks their signatures, and updates them with everything else.</p>
<h2>Debian and Ubuntu</h2>
<pre><code>sudo install -d /etc/apt/keyrings
sudo curl -fsSL -o /etc/apt/keyrings/busypeople.asc $url/busypeople.asc
sudo curl -fsSL -o /etc/apt/sources.list.d/busypeople.sources $url/deb/busypeople.sources
sudo apt update
sudo apt install busypeople   # the desktop app: Ubuntu 24.04, Debian 13, or later
sudo apt install bp           # the command line app</code></pre>
<h2>Fedora</h2>
<pre><code>sudo curl -fsSL -o /etc/yum.repos.d/busypeople.repo $url/rpm/busypeople.repo
sudo dnf install BusyPeople   # the desktop app
sudo dnf install bp           # the command line app</code></pre>
</main>
</body>
</html>
END

# GitHub Pages serves sites of 1 GB at most.
size=$(du -sm "$site" | cut -f1)
echo "The site is $size MB"
if [ "$size" -gt 950 ]; then
	echo "Too large for GitHub Pages: keep fewer releases (REPOSITORIES)" >&2
	exit 1
fi
