# SwiftRip-HandBrake — Repository Instructions

Read the shared `AGENTS.md` first. This repository is the HandBrake source fork
used to build SwiftRip's bundled HandBrakeCLI, not the SwiftRip application.

## Branches

- `master` is the default branch. It holds the fork's automation:
  `.github/workflows/swiftrip-release.yml`, `.github/dependabot.yml`, and
  `SWIFTRIP.md`, which describes the release flow. Change those here.
- SwiftRip fork source changes go into `swiftrip-1.11.2`, the line
  SwiftRip-Tools pins. That branch has its own copy of these guide files.
  `swiftrip-1.12.0` holds an unpinned candidate and has no guide files.
- The release workflow is turned off; see Publishing. When it is on, it runs
  daily and on manual dispatch. For each new upstream release it creates a
  `swiftrip-<version>` branch from the upstream tag, applies only the libdvdcss
  path change, removes the workflows, and tags the result
  `swiftrip-handbrake-<version>`. The guide files do not carry over to a new
  branch by themselves.
- Keep published source tags immutable.

## Upstream and integration boundaries

- Read `README.markdown`, `CONTRIBUTING.md`, and the upstream source documentation.
  Preserve the existing cross-platform languages, configure/build system, and
  upstream layout; general SwiftUI defaults do not authorize rewriting this fork.
- The SwiftRip-specific libdvdread patch is
  `contrib/libdvdread/A03-macOS-hardened-runtime-dlopen.patch`. On `master` it
  still has the upstream `/usr/local/lib/libdvdcss.2.dylib` path; the workflow
  changes it on each new `swiftrip-<version>` branch to
  `@executable_path/../Frameworks/libdvdcss.2.dylib` to match SwiftRip's bundle.
- Keep app-specific changes narrow and reviewable against the upstream revision.
  Retain upstream license files and notices.
- SwiftRip-Tools owns artifact construction, architecture checks, packaging,
  and the exact fork revision consumed by SwiftRip. A local source edit is not
  a published tool update; coordinate source pins and releases through that repo.
  Releases published by this fork's workflow are candidates that SwiftRip does
  not consume automatically.

## Publishing

**The release workflow is off.** Ryan had it turned off on 2026-12-21, and turning
it back on is his decision. Publishing by hand needs his approval, like any
release.

`.github/workflows/swiftrip-release.yml` is the only path in this repository that
publishes. When it is on, it creates a public GitHub release, with no approval
step, from any of these:

- its daily schedule, when upstream has a stable release this fork lacks. It
  published 1.12.0 this way on 2026-12-21, before it was turned off;
- a manual dispatch, which can also replace an existing release;
- a rerun of an earlier run, which uses the workflow file from that run.

The switch is the workflow's enabled state on GitHub, a repository setting:

- Read it: `gh api repos/fahlman/SwiftRip-HandBrake/actions/workflows/swiftrip-release.yml --jq .state`.
  Off is `disabled_manually`; on is `active`. Read it when it matters, rather
  than relying on this note.
- Turn it off: `gh workflow disable swiftrip-release.yml --repo fahlman/SwiftRip-HandBrake`.
  First check for queued and running runs. Turning it off does not stop them, and
  a run's `keepalive` job turns the workflow back on.
- Turn it on: the same command with `enable`. The next scheduled run then
  publishes the newest upstream release if this fork lacks it.

Whether GitHub refuses a manual dispatch or a rerun while the workflow is off has
not been tested, so start neither.

SwiftRip-Tools' `Upstream Updates` workflow can push source tags here, but it
publishes its releases in its own repository (fahlman/SwiftRip-Tools#22).

## Verification

- GitHub has no required status checks for this repository. The release
  workflow publishes when it builds, so dispatching it is release work, not a
  test.
- Use the affected build path for a source change. SwiftRip's bundled tool is
  Apple silicon only: Intel was retired for the SwiftRip family on 2026-09-26.
  The workflow builds only `arm64` and refuses to rebuild a release that has
  Intel downloads. Leave upstream HandBrake's own Intel configuration as it is.
  Do not invent a SwiftPM or app-project test gate for this source fork.

## Toolchain and platforms

Configuration inspected on 2026-12-21; this is an upstream C/C++/Objective-C
build with its existing support tools, not a Swift package. Swift compiler and
Swift language-mode requirements do not apply.

- Selected local tools, observed 2026-12-21: Xcode 27.3 (`27C47`), Apple Clang
  21.0.0 (`clang-2100.5.3.3`), macOS SDK 27.3. These are not upstream pins.
- Release workflow: builds on the `macos-26` GitHub runner with its default
  Xcode, 26.6 for the 1.12.0 candidate, and passes no minimum macOS. Its
  candidates therefore do not follow SwiftRip's minimum of macOS 27.0.
- SDK: the macOS project selects `macosx` without an exact SDK version.
- Deployment settings vary by build path: `macosx/HandBrake.xcodeproj/project.pbxproj`
  contains macOS 10.13 settings; `macosx/xcconfig/base/os.osx1013.xcconfig`
  specifies 10.13.4. Check the chosen target/configuration before claiming a minimum.
- SwiftRip's CLI build uses `Scripts/build-handbrakecli.zsh` in the
  SwiftRip-Tools repository with `--disable-xcode`; that script sets the macOS
  27.0 minimum explicitly (fahlman/SwiftRip-Tools#10).

Where the tools are, and how to recover them:

- Xcode: `/Applications/Xcode.app`, from the Mac App Store.
- `gh`: `/opt/local/bin/gh`, from MacPorts (`sudo port install gh`).
- HandBrake's other build tools (Autoconf, Automake, CMake, Meson, NASM, Ninja,
  pkg-config): not installed on this Mac on 2026-12-21.
  `scripts/mac-toolchain-build <folder>` downloads and builds them into that
  folder; put its `bin` on `PATH`. The release workflow does the same, and adds
  cargo-c with `cargo install cargo-c`. `configure` needs Cargo and cargo-c only
  for libdovi, which SwiftRip's builds disable.

Preserve these upstream and consumer contracts during documentation work.
Follow the shared latest-stable policy where applicable; toolchain or deployment
upgrades are separate tasks.
