# packages

The apt and rpm repositories of the BusyPeople apps, served by GitHub Pages: today [bp](https://github.com/busypeopleapp/cli), the command line app. The site's page says how to install them.

## How it works

The [publish workflow](.github/workflows/publish.yml) looks at the releases every hour. When one is not served yet, it builds the whole site again:

1. [`releases.sh`](scripts/releases.sh) lists the last 10 releases of each app.
2. [`download.sh`](scripts/download.sh) downloads their deb and rpm packages, and checks that each was built by the publish workflow of its repository, from the tag of the release.
3. [`site.sh`](scripts/site.sh) builds the signed repositories with cli's [`packaging/repository.sh`](https://github.com/busypeopleapp/cli/blob/next/packaging/README.md), and the page.

To publish without waiting, run the workflow by hand: `gh workflow run publish.yml`. Older versions stay in the releases of each app.

## Set up

Once cli is public and has a release:

1. **Pages:** in the settings, choose "GitHub Actions" as the source, set the custom domain, then enforce HTTPS: the workflow refuses to publish without it.
2. **Environment:** `release`, limited to the branch `main`, with the secrets `GPG_SIGNING_KEY` and `GPG_PASSPHRASE`: the signing subkey of the apps, the same as in their own `release` environment.

## Add an app

Add its repository to `REPOSITORIES` in the workflow. Its releases must hold deb and rpm packages, the rpm signed with the same subkey, with [build attestations](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations) from its `publish.yml`. Look at the size: a site holds 1 GB at most, and `KEEP` says how many releases of each app stay.

## Check a change

```bash
scripts/check.sh   # needs Docker, and a checkout of cli in ../cli
```

It builds the site with a throwaway key, installs bp from it in Debian and Fedora containers, then updates it.
