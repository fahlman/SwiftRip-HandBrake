// Tests the scripts inside .github/workflows/swiftrip-release.yml.
//
//   swift -swift-version 6 scripts/test-release-workflow.swift
//
// Checks the syntax of every script, and runs the five that make decisions exactly as
// written, in temporary folders. Local stand-ins replace gh, Xcode and the build, and
// local repositories replace GitHub, so nothing is downloaded, built, pushed or
// published. This does not test what only GitHub can run: the jobs' order,
// permissions, actions and runners.

import Foundation

struct Problem: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

/// The parts of the workflow file the tests need: its settings and its scripts.
struct Workflow {
    let settings: [String: String]
    let scripts: [(step: String, text: String)]

    init(file: URL) throws {
        let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")

        guard let start = lines.firstIndex(of: "env:") else { throw Problem("no env block") }
        var settings: [String: String] = [:]
        for line in lines[(start + 1)...].prefix(while: { $0.hasPrefix("  ") }) {
            let text = line.trimmingCharacters(in: .whitespaces)
            guard !text.hasPrefix("#"), let colon = text.firstIndex(of: ":") else { continue }
            settings[String(text[..<colon])] = text[text.index(after: colon)...]
                .trimmingCharacters(in: CharacterSet(charactersIn: " \""))
        }

        let stepPrefix = "      - name: ", scriptIndent = String(repeating: " ", count: 10)
        var scripts: [(step: String, text: String)] = []
        var step = ""
        for (index, line) in lines.enumerated() {
            if line.hasPrefix(stepPrefix) { step = String(line.dropFirst(stepPrefix.count)) }
            guard line.trimmingCharacters(in: .whitespaces).hasPrefix("run:") else { continue }
            guard line == "        run: |" else { throw Problem("unexpected form of run in \(step)") }
            let body = lines[(index + 1)...].prefix { $0.isEmpty || $0.hasPrefix(scriptIndent) }
            scripts.append((step, body.map { String($0.dropFirst(10)) }.joined(separator: "\n")))
        }
        self.settings = settings
        self.scripts = scripts
    }

    func script(_ step: String) throws -> String {
        guard let script = scripts.first(where: { $0.step == step }) else {
            throw Problem("no script in a step named \(step)")
        }
        return script.text
    }
}

final class Tests {
    private let workflow: Workflow
    private let root: URL
    private var folders = 0
    private(set) var passed = 0
    private(set) var failed = 0

    init(workflow: Workflow, root: URL) {
        self.workflow = workflow
        self.root = root
    }

    func expect(_ name: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
        if condition {
            passed += 1
            print("ok    \(name)")
        } else {
            failed += 1
            print("FAIL  \(name)\n\(detail())")
        }
    }

    // MARK: Running a script

    struct Run {
        let folder: URL
        let status: Int32
        let output: String

        var succeeded: Bool { status == 0 }

        /// The text of a file the script or a stand-in wrote, or nothing.
        func file(_ name: String) -> String {
            (try? String(contentsOf: folder.appending(path: name), encoding: .utf8)) ?? ""
        }
    }

    func makeFolder() throws -> URL {
        folders += 1
        let folder = root.appending(path: "\(folders)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Runs a script the way GitHub runs `shell: bash`. The only commands it finds
    /// are the stand-ins and those in /usr/bin and /bin.
    func run(
        _ script: String, in folder: URL, environment: [String: String] = [:],
        standIns: [String: String] = [:]
    ) throws -> Run {
        let tools = try makeFolder()
        for (name, body) in standIns {
            let file = tools.appending(path: name)
            try "#!/bin/bash\n\(body)\n".write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        let scriptFile = tools.appending(path: "step.sh")
        try script.write(to: scriptFile, atomically: true, encoding: .utf8)

        let process = Process()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = ["--noprofile", "--norc", "-eo", "pipefail", scriptFile.path]
        process.currentDirectoryURL = folder
        process.environment = workflow.settings
            .merging([
                "PATH": "\(tools.path):/usr/bin:/bin",
                "HOME": tools.path,
                "GIT_CONFIG_NOSYSTEM": "1",
                "GITHUB_REPOSITORY": "owner/fork",
                "GITHUB_SERVER_URL": "https://github.invalid",
                "GITHUB_OUTPUT": folder.appending(path: "output").path,
                "GITHUB_ENV": folder.appending(path: "environment").path,
                "CALLS": folder.appending(path: "calls").path,
            ]) { $1 }
            .merging(environment) { $1 }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return Run(folder: folder, status: process.terminationStatus, output: output)
    }

    // MARK: Every script

    func testEveryScript() throws {
        expect("the workflow has scripts to test", workflow.scripts.count >= 6)
        for (step, text) in workflow.scripts {
            let folder = try makeFolder()
            let file = folder.appending(path: "script.sh")
            try text.write(to: file, atomically: true, encoding: .utf8)
            let check = try run("bash -n script.sh", in: folder)
            expect("\(step): is valid Bash", check.succeeded, check.output)
            expect("\(step): gets its values from the environment", !text.contains("${{"))
        }
    }

    // MARK: Resolve target release

    private func resolve(
        requested: String = "", rebuild: String = "", forkTag: String = "", releases: String = "",
        assets: String = ""
    ) throws -> Run {
        try run(
            workflow.script("Resolve target release"), in: makeFolder(),
            environment: [
                "REQUESTED_TAG": requested, "REBUILD_EXISTING_RELEASE": rebuild,
                "FORK_TAG": forkTag, "RELEASES": releases, "ASSETS": assets,
            ],
            standIns: [
                "git": #"""
                    case "$*" in
                      *HandBrake/HandBrake.git*)
                        printf 'x\trefs/tags/%s\n' 1.9.0 1.12.0 1.13.0-beta ;;
                      *owner/fork.git*)
                        [[ "$FORK_TAG" != unreadable ]] || exit 128
                        [[ -z "$FORK_TAG" ]] || printf 'x\trefs/tags/%s\n' "$FORK_TAG" ;;
                      *) exit 99 ;;
                    esac
                    """#,
                "gh": #"""
                    case "$1 $2" in
                      "release list") [[ "$RELEASES" != unreadable ]] || exit 1; echo "$RELEASES" ;;
                      "release view") [[ "$ASSETS" != unreadable ]] || exit 1; echo "$ASSETS" ;;
                      *) exit 99 ;;
                    esac
                    """#,
            ])
    }

    func testResolve() throws {
        let tag = "swiftrip-handbrake-1.12.0"
        func expectOutput(_ name: String, _ run: Run, _ lines: [String]) {
            let output = run.file("output").components(separatedBy: "\n")
            expect(
                name, run.succeeded && lines.allSatisfy(output.contains),
                run.output + run.file("output"))
        }
        func expectStop(_ name: String, _ run: Run) {
            expect(name, !run.succeeded && run.file("output").isEmpty, run.output + run.file("output"))
        }

        expectOutput(
            "a new upstream version is built from a new tag", try resolve(),
            [
                "upstream_tag=1.12.0", "swiftrip_branch=swiftrip-1.12.0", "swiftrip_tag=\(tag)",
                "source_tag_exists=false", "release_exists=false", "should_build=true",
            ])
        expectOutput(
            "an existing source tag is reused", try resolve(forkTag: tag),
            ["source_tag_exists=true", "should_build=true"])
        expectOutput(
            "a published version is left alone", try resolve(forkTag: tag, releases: tag),
            ["release_exists=true", "should_build=false"])
        expectOutput(
            "a release with a longer name is not this one",
            try resolve(releases: "\(tag)-test"), ["release_exists=false"])
        expectOutput(
            "an older version can be requested", try resolve(requested: "refs/tags/1.9.0"),
            ["upstream_tag=1.9.0", "should_build=true"])
        expectOutput(
            "an Apple silicon release can be rebuilt",
            try resolve(
                requested: "1.12.0", rebuild: "true", forkTag: tag, releases: tag,
                assets: "HandBrakeCLI-macos-arm64.tar.gz"),
            ["release_exists=true", "should_build=true"])

        expectStop(
            "a release with Intel files is not rebuilt",
            try resolve(
                requested: "1.12.0", rebuild: "true", forkTag: tag, releases: tag,
                assets: "HandBrakeCLI-macos-x86_64.tar.gz"))
        expectStop(
            "unreadable release files stop a rebuild",
            try resolve(
                requested: "1.12.0", rebuild: "true", forkTag: tag, releases: tag,
                assets: "unreadable"))
        expectStop("unreadable fork tags stop the run", try resolve(forkTag: "unreadable"))
        expectStop("unreadable releases stop the run", try resolve(releases: "unreadable"))
        expectStop("a test version is refused", try resolve(requested: "1.13.0-beta"))
        let injected = try resolve(requested: "1.0.0\"; touch ran; \"")
        expectStop("a request that contains a command is refused", injected)
        expect("a command in a request does not run", !FileManager.default
            .fileExists(atPath: injected.folder.appending(path: "ran").path))
    }

    // MARK: Create patched source branch and tag

    /// Runs the step in a copy of a local fork whose branches hold only the first of
    /// upstream's three commits. The fork has the other two outside its branches and
    /// tags, where a copy doesn't get them, as GitHub shares upstream's commits with
    /// its forks.
    private func createSource(patchLine: String, refuseTags: Bool = false) throws -> Run {
        let folder = try makeFolder()
        let environment = [
            "UPSTREAM_URL": folder.appending(path: "upstream").absoluteString,
            "UPSTREAM_TAG": "1.12.0", "SWIFTRIP_BRANCH": "swiftrip-1.12.0",
            "SWIFTRIP_TAG": "swiftrip-handbrake-1.12.0", "PATCH_LINE": patchLine,
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.invalid",
        ]
        let setup = try run(
            #"""
            git init -q upstream
            cd upstream
            mkdir -p .github/workflows "$(dirname "$LIBDVDREAD_PATCH")"
            echo "on: push" > .github/workflows/linux.yml
            echo "$PATCH_LINE" > "$LIBDVDREAD_PATCH"
            git add -A
            git commit -q -m one
            git clone -q --bare . ../fork.git
            git commit -q --allow-empty -m two
            git commit -q --allow-empty -m three
            git tag 1.12.0
            git push -q ../fork.git HEAD:refs/shared/upstream
            cd ..
            git clone -q fork.git copy
            """#, in: folder, environment: environment)
        guard setup.succeeded else { throw Problem("could not make repositories: \(setup.output)") }
        if refuseTags {
            let hook = folder.appending(path: "fork.git/hooks/update")
            try FileManager.default.createDirectory(
                at: hook.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "#!/bin/bash\n[[ $1 != refs/tags/* ]]\n"
                .write(to: hook, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
        }
        return try run(
            workflow.script("Create patched source branch and tag"),
            in: folder.appending(path: "copy"), environment: environment)
    }

    private func inFork(_ run: Run, _ command: String) throws -> String {
        let fork = run.folder.deletingLastPathComponent().appending(path: "fork.git")
        return try self.run(command, in: fork).output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func testCreateSource() throws {
        guard let patch = workflow.settings["LIBDVDREAD_PATCH"],
            let oldPath = workflow.settings["LEGACY_LIBDVDCSS_PATH"],
            let newPath = workflow.settings["SWIFTRIP_LIBDVDCSS_PATH"]
        else { throw Problem("the patch settings are missing") }
        let line = "+  #define CSS_USR_LOCAL_LIB "
        let refs = "git for-each-ref --format='%(refname)' 'refs/heads/swiftrip-*' refs/tags"

        let created = try createSource(patchLine: "\(line)\"\(oldPath)\"")
        expect("a new version's source is pushed", created.succeeded, created.output)
        expect(
            "its branch and its tag both arrive",
            try inFork(created, refs)
                == "refs/heads/swiftrip-1.12.0\nrefs/tags/swiftrip-handbrake-1.12.0")
        let tag = "refs/tags/swiftrip-handbrake-1.12.0"
        expect(
            "it is one commit on top of the upstream version",
            try inFork(created, "git log --format=%s -2 \(tag)")
                == "Load libdvdcss from app bundle frameworks\nthree")
        expect(
            "the patch uses SwiftRip's path",
            try inFork(created, "git show \(tag):\(patch)") == "\(line)\"\(newPath)\"")
        expect(
            "upstream's workflows are removed and nothing else changes",
            try inFork(created, "git diff --name-status \(tag)^ \(tag)")
                == "D\t.github/workflows/linux.yml\nM\t\(patch)")

        let changed = try createSource(patchLine: "\(line)\"/somewhere/else.dylib\"")
        expect("a patch that upstream changed stops the step", !changed.succeeded)
        expect("and nothing is pushed", try inFork(changed, refs).isEmpty)

        let refused = try createSource(patchLine: "\(line)\"\(oldPath)\"", refuseTags: true)
        expect("a refused tag stops the step", !refused.succeeded)
        expect("and leaves no branch behind", try inFork(refused, refs).isEmpty)
    }

    // MARK: Select Xcode

    func testSelectXcode() throws {
        guard let version = workflow.settings["XCODE_VERSION"],
            let build = workflow.settings["XCODE_BUILD"]
        else { throw Problem("the Xcode settings are missing") }
        func select(_ found: String) throws -> Run {
            try run(
                workflow.script("Select Xcode"), in: makeFolder(), environment: ["FOUND": found],
                standIns: ["xcodebuild": #"[[ -n "$FOUND" ]] || exit 1; printf '%s\n' "$FOUND""#])
        }
        let right = try select("Xcode \(version)\nBuild version \(build)")
        expect(
            "the expected Xcode is selected",
            right.succeeded && right.file("environment")
                == "DEVELOPER_DIR=/Applications/Xcode_\(version).app/Contents/Developer\n",
            right.output)
        for (name, found) in [
            ("another build of that Xcode", "Xcode \(version)\nBuild version 1A1"),
            ("a missing Xcode", ""),
        ] {
            let wrong = try select(found)
            expect("\(name) stops the build", !wrong.succeeded && wrong.file("environment").isEmpty)
        }
    }

    // MARK: Build HandBrakeCLI

    private func build(
        script: String? = nil, library: String = "/usr/lib/libz.1.dylib", minimum: String? = nil,
        paths: [String]? = nil
    ) throws -> Run {
        let folder = try makeFolder()
        let settings = workflow.settings
        let configure = folder.appending(path: "configure")
        try #"""
        #!/bin/bash
        echo "$*" > configure-arguments
        while (($#)) && [[ "$1" != --build ]]; do shift; done
        if [[ "${2:-}" != [!-]* ]]; then
          echo "configure was not given a build folder" >&2
          exit 1
        fi
        mkdir -p "$2"
        echo "$PATHS" > "$2/HandBrakeCLI"
        """#.write(to: configure, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: configure.path)
        return try run(
            script ?? workflow.script("Build HandBrakeCLI"), in: folder,
            environment: [
                "PATHS": (paths ?? [settings["SWIFTRIP_LIBDVDCSS_PATH"] ?? ""])
                    .joined(separator: "\n"),
                "LIBRARY": library, "MINIMUM": minimum ?? settings["MINIMUM_MACOS"] ?? "",
            ],
            standIns: [
                "file": "true",
                "otool": #"""
                    printf '%s:\n' "$2"
                    printf '\t%s (compatibility version 1.0.0, current version 1.0.0)\n' \
                      /System/Library/Frameworks/Metal.framework/Versions/A/Metal "$LIBRARY"
                    """#,
                "vtool": #"printf ' platform MACOS\n    minos %s\n' "$MINIMUM""#,
            ])
    }

    func testBuild() throws {
        let archive = "HandBrakeCLI-macos-arm64.tar.gz"
        let good = try build()
        expect("a correct build is packaged", good.succeeded, good.output)
        let check = try run("shasum -c \(archive).sha256 && tar -tzf \(archive)", in: good.folder)
        expect(
            "the package holds only HandBrakeCLI and matches its checksum",
            check.succeeded && check.output == "\(archive): OK\nHandBrakeCLI\n", check.output)
        let arguments = good.file("configure-arguments")
        for wanted in ["--arch arm64", "--minver \(workflow.settings["MINIMUM_MACOS"] ?? "?")"] {
            expect("the build is configured with \(wanted)", arguments.contains(wanted), arguments)
        }

        func expectNoPackage(_ name: String, _ run: Run) {
            expect("\(name) is refused", !run.succeeded && run.file("\(archive).sha256").isEmpty, run.output)
        }
        // The configure stand-in looks for its build folder, and must not look forever.
        let script = try workflow.script("Build HandBrakeCLI")
        for (name, changed) in [("no --build", ""), ("no folder after --build", "--build")] {
            let refused = try build(script: script.replacing(#"--build "$build_dir""#, with: changed))
            expect(
                "a build with \(name) stops at configure",
                !refused.succeeded && refused.output.contains("configure was not given a build folder"),
                refused.output)
        }
        for library in [
            "/opt/homebrew/lib/libx.dylib", "/opt/local/lib/libx.dylib", "/usr/local/lib/libx.dylib",
            "@rpath/libx.dylib", "/Users/runner/work/contrib/lib/libx.dylib",
        ] {
            expectNoPackage("a build that needs \(library)", try build(library: library))
        }
        expectNoPackage("a build for another minimum macOS", try build(minimum: "26.0"))
        expectNoPackage("a build without SwiftRip's libdvdcss path", try build(paths: ["nothing"]))
        expectNoPackage(
            "a build that still has the old libdvdcss path",
            try build(paths: [
                workflow.settings["SWIFTRIP_LIBDVDCSS_PATH"] ?? "",
                workflow.settings["LEGACY_LIBDVDCSS_PATH"] ?? "",
            ]))
    }

    // MARK: Publish release

    private func publish(releaseExists: Bool, failOn: String = "") throws -> Run {
        let folder = try makeFolder()
        let assets = folder.appending(path: "release-assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        try "x".write(to: assets.appending(path: "a.tar.gz"), atomically: true, encoding: .utf8)
        return try run(
            workflow.script("Publish release"), in: folder,
            environment: [
                "UPSTREAM_TAG": "1.12.0", "SWIFTRIP_TAG": "swiftrip-handbrake-1.12.0",
                "RELEASE_EXISTS": "\(releaseExists)", "FAIL_ON": failOn,
            ],
            standIns: ["gh": #"echo "$1 $2 $3" >> "$CALLS"; [[ "$2" != "$FAIL_ON" ]]"#])
    }

    func testPublish() throws {
        let tag = "swiftrip-handbrake-1.12.0"
        let new = try publish(releaseExists: false)
        expect(
            "a new release is created once", new.succeeded && new.file("calls") == "release create \(tag)\n",
            new.output + new.file("calls"))
        expect(
            "its notes name the version", new.file("release-notes.md").contains("HandBrake 1.12.0."))
        let rebuilt = try publish(releaseExists: true)
        expect(
            "a rebuild replaces files and deletes no release",
            rebuilt.succeeded
                && rebuilt.file("calls") == "release upload \(tag)\nrelease edit \(tag)\n",
            rebuilt.output + rebuilt.file("calls"))
        let failed = try publish(releaseExists: true, failOn: "upload")
        expect(
            "a failed upload stops there",
            !failed.succeeded && failed.file("calls") == "release upload \(tag)\n", failed.file("calls"))
    }
}

let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let workflowFile = repository.appending(path: ".github/workflows/swiftrip-release.yml")
let temporary = FileManager.default.temporaryDirectory
    .appending(path: "test-release-workflow-\(UUID().uuidString)")
var exitStatus: Int32 = 1
do {
    let tests = Tests(workflow: try Workflow(file: workflowFile), root: temporary)
    try tests.testEveryScript()
    try tests.testResolve()
    try tests.testCreateSource()
    try tests.testSelectXcode()
    try tests.testBuild()
    try tests.testPublish()
    print("\(tests.passed) passed, \(tests.failed) failed")
    exitStatus = tests.failed == 0 ? 0 : 1
} catch {
    print("The tests could not finish: \(error)")
}
try? FileManager.default.removeItem(at: temporary)
exit(exitStatus)
