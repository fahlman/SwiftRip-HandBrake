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
  daily and on manual dispatch, and releases an upstream version from the source
  tag `swiftrip-handbrake-<version>`:
  - If that tag is missing, it creates a `swiftrip-<version>` branch from the
    upstream tag, applies only the libdvdcss path change, removes the workflows,
    and tags the result. The guide files do not carry over to a new branch by
    themselves.
  - If the tag already exists, as when SwiftRip-Tools pushed it, it builds from
    that tag and creates or patches no branch.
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
- a manual dispatch, which can also replace the files of an existing release in
  place;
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

Dependabot version updates are off for this repository, as GitHub leaves them in a
fork, so nothing reports that an action is merely outdated. Ryan decided on
2026-12-21 to leave them off. Before the next release, check by hand: compare each
action the workflow uses with its newest release, for example
`gh api repos/actions/checkout/releases/latest --jq .tag_name`.

Dependabot alerts and security updates are separate settings, and both are on. So
Dependabot can still open a pull request for an action with a known vulnerability,
with the label that `.github/dependabot.yml` sets. The rest of that file is for
version updates.

SwiftRip-Tools' `Upstream Updates` workflow can push source tags here, but it
publishes its releases in its own repository (fahlman/SwiftRip-Tools#22).

## Checks

GitHub runs no checks on pull requests here and requires none. The release
workflow is the only workflow, and it publishes when it builds, so dispatching it
is release work, not a test. Do not invent a SwiftPM or app-project test gate for
this fork. It has one test of its own, which publishes nothing. It checks the syntax
of every script in that workflow, and runs the five that make decisions against
local stand-ins:

```sh
swift -swift-version 6 scripts/test-release-workflow.swift
```

The **whitespace check** below is `git diff --check <base>...<head>` over the pull
request's committed range. Without a range it compares only uncommitted edits, so
on a clean checkout it checks nothing. Record the range with the result.

| Change | Checks |
| --- | --- |
| Guide files, `SWIFTRIP.md` | The whitespace check. Compare each changed fact with the file, setting, or run it describes. |
| `.github/dependabot.yml` | The same. Only its label is in use while version updates are off; see Publishing. |
| `.github/workflows/swiftrip-release.yml` | The whitespace check, parse the file as YAML, and run the test above, with a case added for new behavior. None of this proves a whole run, so say on the pull request what stays unproven. |
| `scripts/test-release-workflow.swift` | The whitespace check and the test itself. |
| An action's version in that workflow | Read the action's release notes for changes to the inputs used here and to the runner it needs. |
| Source on a `swiftrip-<version>` branch, including the libdvdcss patch | One HandBrakeCLI build of that commit; see below for what SwiftRip-Tools can build. Its build checks the libdvdcss path in the source first, and its verifier checks that path and the linked libraries in the finished tool. |
| A new upstream version | Compare the fork's tag with the upstream tag: only the libdvdcss patch, the removed workflows, and any guide files may differ. Then one `Prepare Tool Update` build of that version, as below. |

SwiftRip-Tools builds HandBrakeCLI with its `swiftrip-tools` command, which replaced
its HandBrake build script on 2026-12-23. Run these from that repository, after
reading its `REPO_AGENTS.md`. They are as its `main` had them on 2026-12-28
(`d5edb9b75`):

- **The pinned commit:** `swift run --package-path Scripts swiftrip-tools build`. It
  builds HandBrakeCLI and libdvdcss from the commits in `Manifest/sources.json`, then
  verifies both. This Mac lacks the build tools for it; see "Where the tools are" below.
- **A version with a source tag here, pinned or not:**
  `gh workflow run prepare-tool-update.yml --ref main -f handbrake_version=<version>`.
  On GitHub's runner, it builds the commit that `swiftrip-handbrake-<version>` names,
  verifies and packages it, and publishes nothing.
- **A commit that no source tag names,** such as a new one on a `swiftrip-<version>`
  branch: neither command can build it. The old script had settings for this, and the
  command has none. Published source tags do not move, so agree with SwiftRip-Tools on
  a way to build the commit before changing the source.

SwiftRip's bundled tool is Apple silicon only: Intel was retired for the SwiftRip
family on 2026-09-26. The release workflow builds only `arm64` and refuses to
rebuild a release that has Intel downloads. Leave upstream HandBrake's own Intel
configuration as it is.

## Toolchain and platforms

Configuration inspected on 2026-12-21; this is an upstream C/C++/Objective-C
build with its existing support tools, not a Swift package. Swift compiler and
Swift language-mode requirements do not apply to it. The fork's one Swift file,
`scripts/test-release-workflow.swift`, runs with the selected Xcode's compiler
(Apple Swift 6.4.4 on 2026-12-21) in the Swift 6 language mode.

- Selected local tools, observed 2026-12-21: Xcode 27.3 (`27C47`), Apple Clang
  21.0.0 (`clang-2100.5.3.3`), macOS SDK 27.3. These are not upstream pins.
- Release workflow: builds on GitHub's `xcode-27` runner with Xcode 27.3
  (`27C47`) and a macOS 27.0 minimum. All three are set in the workflow file,
  which stops if that Xcode is missing or the built tool has another minimum.
  This setup has not run yet. The published 1.12.0 candidate came before it: it
  was built with Xcode 26.6 and no set minimum, so it does not follow SwiftRip's
  minimum of macOS 27.0.
- SDK: the macOS project selects `macosx` without an exact SDK version.
- Deployment settings vary by build path: `macosx/HandBrake.xcodeproj/project.pbxproj`
  contains macOS 10.13 settings; `macosx/xcconfig/base/os.osx1013.xcconfig`
  specifies 10.13.4. Check the chosen target/configuration before claiming a minimum.
- SwiftRip's CLI build is SwiftRip-Tools' `swiftrip-tools build`, which uses
  `--disable-xcode` and sets the macOS 27.0 minimum explicitly. That minimum is
  `minimumMacOS` in its `Scripts/Sources/ToolScripts/Settings.swift`.

Where the tools are, and how to recover them:

- Xcode: `/Applications/Xcode.app`, from the Mac App Store. The build also needs
  Apple's Metal toolchain, a separate download that macOS stores: check it with
  `xcrun metal --version`, restore it with
  `xcodebuild -downloadComponent MetalToolchain`.
- Python 3: `/usr/bin/python3`, which runs the copy inside the selected Xcode
  (3.9.6 on 2026-12-21). `configure` and `scripts/mac-toolchain-build` need it.
  Check it with `python3 --version`. If that fails, restore Xcode and select it
  with `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer`.
- setuptools: `scripts/mac-toolchain-build` installs Meson with Python's
  setuptools. Xcode's Python includes it (58.0.4). Check it with
  `python3 -c 'import setuptools'`, and add it to a Python that lacks it with
  `python3 -m pip install setuptools`.
- HandBrake's other build tools (Autoconf, Automake, CMake, Meson, NASM, Ninja,
  pkg-config): not installed on this Mac on 2026-12-21. With Python 3 and
  setuptools working, `scripts/mac-toolchain-build <folder>` downloads and builds
  them into that folder; put its `bin` on `PATH`. That has not been tried on this
  Mac. SwiftRip-Tools' HandBrake build does not use such a folder: it looks only in
  Homebrew's, MacPorts' and the system's own folders. Build on GitHub's runner
  instead, which installs the tools with Homebrew.
- Cargo and cargo-c: not installed. `configure` needs them only for libdovi,
  which SwiftRip's builds disable.
- `gh`: `/opt/local/bin/gh`, from MacPorts (`sudo port install gh`).
- The release workflow uses GitHub's runner instead of this Mac's tools. It
  selects Python 3.13.7, and when its saved toolchain is missing it installs
  setuptools and runs `scripts/mac-toolchain-build`.

Preserve these upstream and consumer contracts during documentation work.
Follow the shared latest-stable policy where applicable; toolchain or deployment
upgrades are separate tasks.
