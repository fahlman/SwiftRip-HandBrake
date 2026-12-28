# SwiftRip HandBrake Fork

This fork tracks upstream HandBrake releases for SwiftRip's bundled `HandBrakeCLI`.

The fork may automatically build and release SwiftRip-patched HandBrakeCLI candidate
artifacts when upstream HandBrake publishes a new stable release. SwiftRip itself
does not float to those artifacts automatically. The `SwiftRip-Tools` repository
pins the exact SwiftRip HandBrake tag and commit that the app release should use.

The release workflow has been turned off since 2026-12-21, so nothing is published
automatically. `REPO_AGENTS.md` records the switch.

## Release Flow

1. The `SwiftRip HandBrake Release` workflow checks the latest stable upstream
   HandBrake tag.
2. If this fork does not already have `swiftrip-handbrake-<version>`, the workflow
   creates `swiftrip-<version>` from the upstream tag.
3. The workflow verifies the libdvdread hardened-runtime patch and changes its
   libdvdcss lookup path to:

   ```text
   @executable_path/../Frameworks/libdvdcss.2.dylib
   ```

4. The workflow builds `HandBrakeCLI` for `arm64` (Apple silicon) only.
5. The workflow publishes that artifact as a release on this fork.

To ship a candidate in SwiftRip, update `SwiftRip-Tools` deliberately:

- `Manifest/sources.json`: HandBrake's version and exact commit. The version gives
  the source tag's name, `swiftrip-handbrake-<version>`.
- `Manifest/swiftrip-tools.json`: the package's address and checksum, if publishing a
  new SwiftRip-Tools package.

That separation is intentional: this fork can prepare candidates automatically,
but SwiftRip only consumes a version after we choose and pin it.
