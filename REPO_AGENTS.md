# SwiftRip-HandBrake — Repository Instructions

Read the shared `AGENTS.md` first.

## Purpose

- This repository is the HandBrake source fork used to build SwiftRip's bundled
  HandBrakeCLI, not the SwiftRip application. Ryan owns it.
- SwiftRip's bundled tool is Apple silicon only and needs macOS 27.0 or later.
  Intel was retired for the SwiftRip family on 2026-09-26. HandBrake's own support
  for other platforms stays as upstream has it.
- `SWIFTRIP.md` describes how a HandBrake version becomes a candidate, and how
  SwiftRip adopts one. Read `README.markdown`, `CONTRIBUTING.md`, and the upstream
  source documentation for HandBrake itself.

## Toolchain

Configuration inspected on 2026-12-21. HandBrake is an upstream C/C++/Objective-C
build with its existing support tools, not a Swift package. Swift compiler and
Swift language-mode requirements do not apply to it.

- Selected local tools, observed 2026-12-21: Xcode 27.3 (`27C47`), Apple Clang
  21.0.0 (`clang-2100.5.3.3`), macOS SDK 27.3. These are not upstream pins.
- SDK: the macOS project selects `macosx` without an exact SDK version.
- Deployment settings vary by build path: `macosx/HandBrake.xcodeproj/project.pbxproj`
  contains macOS 10.13 settings; `macosx/xcconfig/base/os.osx1013.xcconfig`
  specifies 10.13.4. Check the chosen target/configuration before claiming a minimum.
- SwiftRip's CLI build uses SwiftRip-Tools' script with `--disable-xcode`; that
  script sets the macOS 27.0 minimum explicitly (fahlman/SwiftRip-Tools#10).
- Release workflow: builds on GitHub's `xcode-27` runner with Xcode 27.3
  (`27C47`) and a macOS 27.0 minimum. All three are set in the workflow file,
  which stops if that Xcode is missing or the built tool has another minimum.
  This setup has not run yet. The published 1.12.0 candidate came before it: it
  was built with Xcode 26.6 and no set minimum, so it does not follow SwiftRip's
  minimum of macOS 27.0.
- The fork's one Swift file, `scripts/test-release-workflow.swift`, runs with the
  selected Xcode's compiler (Apple Swift 6.4.4 on 2026-12-21) in the Swift 6
  language mode.

## Commands

- **Build:** SwiftRip-Tools' `Scripts/build-handbrakecli.zsh`, run from that
  repository. It builds the commit SwiftRip-Tools pins.
- **Test:** `swift -swift-version 6 scripts/test-release-workflow.swift`. It
  publishes nothing. It checks the syntax of every script in the release workflow,
  and runs the five that make decisions against local stand-ins.
- **Launch:** None. This repository builds a command-line tool for SwiftRip.
- **Release:** None to run by hand; see Releases.

To build a commit SwiftRip-Tools does not pin, set these for its script:

- `SWIFTRIP_HANDBRAKE_SWIFTRIP_TAG`: the pushed branch or tag that holds the
  commit. The script clones this name, so a commit alone would leave the pinned
  tag selected. A branch is enough; do not make a tag for a check.
- `SWIFTRIP_HANDBRAKE_SWIFTRIP_COMMIT`: that branch's or tag's exact full commit.
  The script stops if the clone is at any other commit.
- `SWIFTRIP_HANDBRAKE_VERSION`: only for a HandBrake version other than the pinned
  one.
- `SWIFTRIP_BUILD_TOOL_PATH`: only for build tools in a folder of their own; see
  Tools.

## Checks

GitHub runs no checks on pull requests here and requires none. The release
workflow is the only workflow, and it publishes when it builds, so dispatching it
is release work, not a test. Do not invent a SwiftPM or app-project test gate for
this fork.

The **whitespace check** below is `git diff --check <base>...<head>` over the pull
request's committed range. Without a range it compares only uncommitted edits, so
on a clean checkout it checks nothing. Record the range with the result.

| Change | Checks |
| --- | --- |
| Guide files, `SWIFTRIP.md` | The whitespace check. Compare each changed fact with the file, setting, or run it describes. |
| `.github/dependabot.yml` | The same. Only its label is in use while version updates are off; see Project rules. |
| `.github/workflows/swiftrip-release.yml` | The whitespace check, parse the file as YAML, and run the test under Commands, with a case added for new behavior. None of this proves a whole run, so say on the pull request what stays unproven. |
| `scripts/test-release-workflow.swift` | The whitespace check and the test itself. |
| An action's version in that workflow | Read the action's release notes for changes to the inputs used here and to the runner it needs. |
| Source on a `swiftrip-<version>` branch, including the libdvdcss patch | One HandBrakeCLI build of that commit with SwiftRip-Tools' script, set up as under Commands. The script itself checks the libdvdcss path and the linked libraries. |
| A new upstream version | Compare the fork's tag with the upstream tag: only the libdvdcss patch, the removed workflows, and any guide files may differ. Then the same one build. |

## Modules

- `master` is the default branch. It holds the fork's automation:
  `.github/workflows/swiftrip-release.yml` and its test, `.github/dependabot.yml`,
  and `SWIFTRIP.md`. Change those here.
- SwiftRip fork source changes go into `swiftrip-1.11.2`, the line
  SwiftRip-Tools pins. The `REPO_AGENTS.md` on that branch points to this one and
  adds only what differs there. `swiftrip-1.12.0` holds an unpinned candidate and
  has no guide files. The guide files do not carry over to a new branch by
  themselves.
- The SwiftRip-specific libdvdread patch is
  `contrib/libdvdread/A03-macOS-hardened-runtime-dlopen.patch`. On `master` it
  still has the upstream `/usr/local/lib/libdvdcss.2.dylib` path; the workflow
  changes it on each new `swiftrip-<version>` branch to
  `@executable_path/../Frameworks/libdvdcss.2.dylib` to match SwiftRip's bundle.
- SwiftRip-Tools owns artifact construction, architecture checks, packaging,
  and the exact fork revision consumed by SwiftRip. A local source edit is not
  a published tool update; coordinate source pins and releases through that repo.

## Tools

Where each tool is, and how to recover it:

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
  them into that folder; put its `bin` on `PATH`. SwiftRip-Tools' build script
  sets its own `PATH`, so give it the folder as
  `SWIFTRIP_BUILD_TOOL_PATH=<folder>/bin:/usr/bin:/bin:/usr/sbin:/sbin`, which
  replaces the script's whole search path. None of this has been tried on this
  Mac.
- Cargo and cargo-c: not installed. `configure` needs them only for libdovi,
  which SwiftRip's builds disable.
- `gh`: `/opt/local/bin/gh`, from MacPorts (`sudo port install gh`).
- The release workflow uses GitHub's runner instead of this Mac's tools. It
  selects Python 3.13.7, and when its saved toolchain is missing it installs
  setuptools and runs `scripts/mac-toolchain-build`.

## Releases

**The release workflow is off, and no release process is approved.** Ryan had it
turned off on 2026-12-21, and turning it back on is his decision. Publishing by
hand needs his approval, like any release.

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

- Source tags are `swiftrip-handbrake-<version>`, and a release uses its source
  tag. The workflow makes a missing one on a new `swiftrip-<version>` branch. If the
  tag already exists, as when SwiftRip-Tools pushed it, the workflow builds from
  that tag and creates or patches no branch.
- The workflow builds only `arm64` and refuses to rebuild a release that has Intel
  downloads.
- Releases published here are candidates that SwiftRip does not consume
  automatically.
- SwiftRip-Tools' `Upstream Updates` workflow can push source tags here, but it
  publishes its releases in its own repository (fahlman/SwiftRip-Tools#22).

## Project rules

- Keep published source tags immutable.
- Preserve HandBrake's existing cross-platform languages, configure/build system,
  and upstream layout; general SwiftUI defaults do not authorize rewriting this
  fork. Leave its own Intel configuration as it is.
- Keep app-specific changes narrow and reviewable against the upstream revision.
  Retain upstream license files and notices.
- Preserve these upstream and consumer contracts during documentation work.
  Follow the shared latest-stable policy where applicable; toolchain or deployment
  upgrades are separate tasks.
- Dependabot version updates are off for this repository, as GitHub leaves them in a
  fork, so nothing reports that an action is merely outdated. Ryan decided on
  2026-12-21 to leave them off. Before the next release, check by hand: compare each
  action the workflow uses with its newest release, for example
  `gh api repos/actions/checkout/releases/latest --jq .tag_name`.
- Dependabot alerts and security updates are separate settings, and both are on. So
  Dependabot can still open a pull request for an action with a known vulnerability,
  with the label that `.github/dependabot.yml` sets. The rest of that file is for
  version updates.
