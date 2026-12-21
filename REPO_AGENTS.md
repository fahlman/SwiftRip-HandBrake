# SwiftRip-HandBrake — Repository Instructions

Read the shared `AGENTS.md` first. This repository is the HandBrake source fork
used to build SwiftRip's bundled HandBrakeCLI, not the SwiftRip application.

## Upstream and integration boundaries

- Integrate SwiftRip fork changes, including these guide files, into
  `swiftrip-1.11.2` on `fahlman/SwiftRip-HandBrake`. The tools repository pins
  that fork line; `master` is not the integration base for this migration.
  Keep published source tags immutable.
- `master` holds `.github/workflows/swiftrip-release.yml`. For each new upstream
  release it creates a `swiftrip-<version>` branch from the upstream tag, applies
  only the libdvdcss path change, removes the workflows, and tags the result
  `swiftrip-handbrake-<version>`. These guide files do not carry over to a new
  branch by themselves. That workflow is the only path here that publishes;
  `REPO_AGENTS.md` on `master` records its triggers and its switch.

- Read `README.markdown`, `CONTRIBUTING.md`, and the upstream source documentation.
  Preserve the existing cross-platform languages, configure/build system, and
  upstream layout; general SwiftUI defaults do not authorize rewriting this fork.
- The SwiftRip-specific libdvdread patch is
  `contrib/libdvdread/A03-macOS-hardened-runtime-dlopen.patch`. It loads
  `@executable_path/../Frameworks/libdvdcss.2.dylib` to match SwiftRip's bundle.
- Keep app-specific changes narrow and reviewable against the upstream revision.
  Retain upstream license files and notices.
- SwiftRip-Tools owns artifact construction, architecture checks, packaging,
  and the exact fork revision consumed by SwiftRip. A local source edit is not
  a published tool update; coordinate source pins and releases through that repo.
  Releases published by this fork's workflow are candidates that SwiftRip does
  not consume automatically.

## Verification

- Upstream HandBrake's `.github/workflows/mac.yml` describes the upstream macOS
  toolchain and build sequence; the `swiftrip-<version>` branches do not carry
  it. Its full application build is different from the HandBrakeCLI-only build
  in SwiftRip-Tools' `Scripts/build-handbrakecli.zsh`.
- Use the affected build path for a source change. SwiftRip's bundled tool is
  Apple silicon only: Intel was retired for the SwiftRip family on 2026-09-26.
  Leave upstream HandBrake's own Intel configuration as it is. Do not invent a
  SwiftPM or app-project test gate for this source fork.
- Keep published source tags available for the binaries they identify. Publishing
  an updated fork tag and rebuilding the consumer are separate release actions.

## Toolchain and platforms

Configuration inspected on 2026-12-21; this is an upstream C/C++/Objective-C
build with its existing support tools, not a Swift package. Swift compiler and
Swift language-mode requirements do not apply.

- Selected local tools: Xcode 27.3 (`27C47`), Apple Clang 21.0.0
  (`clang-2100.5.3.3`), macOS SDK 27.3. These are observations, not upstream pins.
- SDK: the macOS project selects `macosx` without an exact SDK version.
- Deployment settings vary by build path: `macosx/HandBrake.xcodeproj/project.pbxproj`
  contains macOS 10.13 settings; `macosx/xcconfig/base/os.osx1013.xcconfig`
  specifies 10.13.4. Check the chosen target/configuration before claiming a minimum.
- SwiftRip's CLI build uses `../SwiftRipTools/Scripts/build-handbrakecli.zsh`
  in the sibling tools repository with `--disable-xcode`; that build, not the GUI
  project's setting, determines the CLI's target. SwiftRip's minimum is macOS
  27.0, which that script sets explicitly (fahlman/SwiftRip-Tools#10).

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
