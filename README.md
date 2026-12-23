# asdf-format Tap

Homebrew formulae for the [ASDF](https://www.asdf-format.org/) project.

## Formulae

| Formula | Description |
| ------- | ----------- |
| [`libasdf`](Formula/libasdf.rb) | C implementation of the ASDF file format ([docs](https://libasdf.readthedocs.io/), [source](https://github.com/asdf-format/libasdf)) |
| [`libasdf-gwcs`](Formula/libasdf-gwcs.rb) | GWCS plugin for libasdf ([docs](https://libasdf-gwcs.readthedocs.io/), [source](https://github.com/asdf-format/libasdf-gwcs)) |
| [`sourcextractor-asdf`](Formula/sourcextractor-asdf.rb) | [SourceXtractor++](https://github.com/astrorama/SourceXtractorPlusPlus) with ASDF support (preview; [source](https://github.com/embray/SourceXtractorPlusPlus/tree/asdf)) |
| [`ds9-asdf`](Formula/ds9-asdf.rb) | [SAOImageDS9](https://github.com/SAOImageDS9/SAOImageDS9) experimental fork with ASDF support ([source](https://github.com/embray/SAOImageDS9/tree/libasdf-support)) |

## Installation

```sh
brew install asdf-format/tap/<formula>
```

Or tap first, then install by short name:

```sh
brew tap asdf-format/tap
brew install <formula>
```

Or, in a `brew bundle` `Brewfile`:

```ruby
tap "asdf-format/tap"
brew "<formula>"
```

### A note on `libasdf` and the `asdf` command

`libasdf` installs an `asdf` command-line tool, which collides with the
[asdf version manager](https://asdf-vm.com/) formula in homebrew-core. The
formula therefore declares `conflicts_with "asdf"`; the two cannot be linked at
the same time.

### A note on `sourcextractor-asdf`

`sourcextractor-asdf` is a temporary preview of SourceXtractor++ built from
a fork that adds ASDF support. It will be removed from this tap once ASDF
support lands in upstream SourceXtractor++.

### Platform support

Bottles (pre-built binaries) are published for Apple Silicon macOS and x86-64
Linux. Intel macOS is **not** bottled: Homebrew [discontinued Intel macOS
bottle CI in August 2026](https://github.com/orgs/Homebrew/discussions/7044)
and moved that configuration to [Tier
3](https://docs.brew.sh/Support-Tiers#tier-3) -- "not supported", with no CI
coverage. Installing on an Intel Mac still works, but Homebrew will build
`libasdf` and any unbottled dependencies from source, which is slow but
otherwise unremarkable.

## Maintainer guide

The canonical reference is
[How to Create and Maintain a Tap](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap).
What follows is the short version, plus the parts that are easy to get wrong.

### The one thing to know

**Never merge a formula pull request with GitHub's merge button.**

A formula's `bottle do` block contains SHA-256 checksums of binaries that only
exist *after* CI has built them. So the formula on `main` cannot be correct
until merge time, and GitHub's merge button cannot rewrite a commit to add
them. Homebrew replaces the merge button with `brew pr-pull`, which does all of
this in one operation:

1. fetch the pull request's commits
2. download the `bottles_*` artifacts that CI uploaded for that PR
3. upload those bottles to their hosting (see below)
4. rewrite the formula commit to insert the `bottle do` block
5. cherry-pick the rewritten commits onto `main`

Note that it stops there -- **it does not push, and it does not "merge" the PR**
in GitHub's sense. There is no merge commit; the PR's commits are replayed onto
`main`, and GitHub marks the PR merged once those commits are pushed.

### Bumping a formula to a new upstream release

```sh
brew bump-formula-pr --version=<new-version> asdf-format/tap/<formula>
```

This forks the tap if needed, updates `url` and `sha256`, pushes a branch, and
opens the PR. Do not hand-edit the version: it is derived from the URL, and
`bump-formula-pr` rewrites those stanzas automatically--any attempt to do it
by hand is overwritten anyways.

Then check CI:

```sh
gh pr checks <number> --watch
```

### Landing a pull request (and publishing bottles)

Once the PR is reviewed and its checks have passed, run the **brew pr-pull**
workflow (`.github/workflows/publish.yml`) by hand:

1. open the repository's **Actions** tab and choose **brew pr-pull**
2. select **Run workflow**, leaving the branch set to `main`
3. enter the PR number and the full SHA of the commit you reviewed
4. select **Run workflow** again to start it

Or, equivalently, from the command line:

```sh
gh workflow run publish.yml --repo asdf-format/homebrew-tap \
  -f pull_request=<number> -f head_sha=<reviewed-commit-sha>
```

The workflow runs `brew pr-pull` and pushes the result to `main`. The SHA is
optional but recommended: if anything has been pushed to the PR since you
reviewed it, publishing fails rather than releasing bottles for a different
commit. To look up the PR's current head commit:

```sh
gh pr view <number> --repo asdf-format/homebrew-tap --json headRefOid --jq .headRefOid
```

The workflow does not delete the PR's branch, so do that yourself afterwards.

To do it by hand instead -- which is also the recovery path when the workflow
misbehaves:

```sh
cd "$(brew --repository asdf-format/tap)"
brew pr-pull --tap=asdf-format/tap --head-sha=<reviewed-commit-sha> <number>
git push origin main
```

The `git push` is not optional; it is what closes the PR.

### Where bottles are hosted

GitHub Releases on this repository, one release per formula version, tagged
`<formula>-<version>` (e.g. `libasdf-0.1.0`). `brew pr-pull` creates the
release and attaches the bottles automatically. This is Homebrew's default for
third-party taps; no extra credentials or configuration are required.

### Continuous integration

- `.github/workflows/tests.yml` -- runs `brew test-bot` on every PR: syntax,
  audit, build, `brew test`, and bottle creation. Bottles are uploaded as
  `bottles_<os>` artifacts.
- `.github/workflows/publish.yml` -- publishes a PR's bottles with
  `brew pr-pull` when run manually.

Beware a sharp edge in `brew test-bot`: if any dependency lacks a bottle for
the runner's platform, it **skips** the formula and still reports success. Watch
for `SKIPPED` in the log, or check the `skipped_or_failed_formulae-*.txt` file
it writes, since a green check does not by itself prove the formula was built.

This may have only come up due to homebrew-core's very recent as of writing
sunsetting of macos-intel support, so it shouldn't come up too often anymore
for now.

### Testing a formula locally

```sh
brew install --build-from-source asdf-format/tap/<formula>
brew test asdf-format/tap/<formula>
brew audit --strict --online --formula asdf-format/tap/<formula>
brew style asdf-format/tap/<formula>
```

`brew style --fix` autocorrects most formatting complaints.

## Documentation

`brew help`, `man brew`, or [Homebrew's documentation](https://docs.brew.sh).
