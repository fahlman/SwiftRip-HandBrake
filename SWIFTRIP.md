# SwiftRip HandBrake Fork

This fork tracks upstream HandBrake releases for SwiftRip's bundled `HandBrakeCLI`.

It can build and release SwiftRip-patched HandBrakeCLI candidates when upstream
HandBrake publishes a new stable release. SwiftRip does not use them automatically:
the `SwiftRip-Tools` repository pins the exact source tag and commit that the app
release uses.

The release workflow has been turned off since 2026-12-21, so nothing is published
automatically. `REPO_AGENTS.md` records the switch.

## Release Flow

1. The `SwiftRip HandBrake Release` workflow checks the latest stable upstream
   HandBrake tag.
2. If this fork does not already have `swiftrip-handbrake-<version>`, the workflow
   creates a `swiftrip-<version>` branch from the upstream tag.
3. On that branch it verifies the libdvdread hardened-runtime patch and changes its
   libdvdcss lookup path to:

   ```text
   @executable_path/../Frameworks/libdvdcss.2.dylib
   ```

   It also removes upstream's own workflows, then tags the result.

4. The workflow builds `HandBrakeCLI` for `arm64` (Apple silicon) only.
5. The workflow publishes that artifact as a release on this fork.

To ship a candidate in SwiftRip, update `SwiftRip-Tools` deliberately:

- `HANDBRAKE_VERSION`
- `HANDBRAKE_SWIFTRIP_TAG`
- `HANDBRAKE_SWIFTRIP_COMMIT`
- artifact checksums, if publishing new SwiftRip-Tools artifacts
