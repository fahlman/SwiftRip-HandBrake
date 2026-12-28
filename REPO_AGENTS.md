# SwiftRip-HandBrake — Repository Instructions

Read the shared `AGENTS.md` first, then `REPO_AGENTS.md` on `master`, which holds
this repository's instructions for every branch:

```sh
git fetch origin master
git show origin/master:REPO_AGENTS.md
```

This file adds only what is different on `swiftrip-1.11.2`.

## Purpose

This branch is HandBrake 1.11.2 with SwiftRip's one source change. SwiftRip-Tools
pins this line, and SwiftRip bundles the HandBrakeCLI built from it.

## Toolchain

See `master`. Upstream HandBrake's `.github/workflows/mac.yml` describes the
upstream macOS toolchain and build sequence; the `swiftrip-<version>` branches do
not carry it. Its full application build is different from SwiftRip-Tools'
HandBrakeCLI-only build, which the notes on `master` describe.

## Commands

See `master`.

## Checks

See `master`. A source change needs one HandBrakeCLI build of its commit.

## Modules

- Integrate SwiftRip's source changes, and changes to this file, into
  `swiftrip-1.11.2` on `fahlman/SwiftRip-HandBrake`. Changes to the fork's
  automation go to `master`.
- SwiftRip's one source change is in
  `contrib/libdvdread/A03-macOS-hardened-runtime-dlopen.patch`. It loads
  `@executable_path/../Frameworks/libdvdcss.2.dylib` to match SwiftRip's bundle.
- These guide files do not carry over to a new version branch by themselves.

## Tools

See `master`.

## Releases

Nothing on this branch publishes. `.github/workflows/swiftrip-release.yml` on
`master` is the only path here that does; `REPO_AGENTS.md` there records what it
does, its triggers, and its switch.

## Project rules

The rules on `master` apply here, and:

- Keep published source tags immutable, and available for the binaries they
  identify. A tag can exist without a branch.
- Publishing an updated fork tag and rebuilding the consumer are separate release
  actions.
