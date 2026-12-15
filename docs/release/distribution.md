# Distribution, recovery and release gates

**Planning only, 16 December 2026.** No application, release tag, artifact, distributable signature or successful install exists yet. The source-build contract below becomes usable after implementation and release qualification. Keep the planning repository private. No publication or purchase is authorized.

## What zero dollars buys

Use a private checkout for authorized development, then a source beta for technical Mac users after founder approval. Each user builds an ad hoc signed app locally with SwiftPM. Assume an existing Apple Silicon Mac, network access for setup, free Apple developer tools and no incremental spend. Initial downloads, disk space, setup time and user support are real costs. No paid API, third-party model download or Apple developer enrollment is planned for this path.

The planning machine reported arm64, macOS 26.4, Command Line Tools, macOS SDK 26.4, Swift and SwiftPM 6.3, Git, make and codesign. This verifies tooling only. The deployment target is macOS 26.0 or later on Apple Silicon. A machine that can run a binary may lack a compatible build toolchain. Check [Apple's toolchain matrix](https://developer.apple.com/xcode/system-requirements) and the exact SDK listed for each tested release. Treat an untested combination as unverified. Do not silently raise the minimum OS.

Apple's [enrollment guide](https://developer.apple.com/help/account/membership/program-enrollment) lists **US$99 annually** or regional pricing. Apple provides [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates) through its developer program. An [ad hoc signature](https://developer.apple.com/documentation/security/seccodesignatureflags/adhoc) has no verified signing identity. It cannot replace Developer ID and [notarization for downloaded software](https://developer.apple.com/macos/distribution/). A normal identified-developer download experience exceeds the initial budget unless an eligible membership or approved waiver already exists. No exemption is assumed. Do not ship an anonymous prebuilt app, strip quarantine, disable Gatekeeper or ask users to override enterprise policy.

## Proposed first installation

1. Confirm an Apple Silicon Mac, macOS 26+, adequate space and a supported Swift 6.3 toolchain. If missing, use Apple's [Command Line Tools installation](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) via `xcode-select --install`, then finish the system dialog. Use the documented compatible package version if the latest one differs. No Xcode project, package manager install script or third-party key is required by design.
2. Obtain a reviewed source URL and full approved commit ID through the release notes and an independently confirmed channel. Check repository ownership and release authenticity. For private testing, authenticate with GitHub using its official flow. Never embed a secret in the clone URL. Choose an empty parent directory outside cloud-synced folders.
3. Run the following in Terminal after setting `SOURCE_URL` and `RELEASE_COMMIT` to those reviewed values. Use a new checkout directory. Stop at the first error. Inspect the checkout, particularly build scripts and dependency declarations, before running any project code.

```sh
uname -m
sw_vers -productVersion
xcode-select -p
xcrun --sdk macosx --show-sdk-version
swift --version
swift package --version
git clone "${SOURCE_URL:?Set the reviewed repository URL}" Oncepath
cd Oncepath
git switch --detach "${RELEASE_COMMIT:?Set the approved full commit ID}"
git rev-parse HEAD
git status --short
```

4. Verify the full commit matches, the worktree is clean and the tool versions are supported. Review any dependency lockfile against the approved tag. With zero external Swift packages an absent SwiftPM lockfile is expected. Build and verify from the repository root.

```sh
make test && make app && codesign --verify --strict --verbose=2 build/Oncepath.app
```

5. `make test` should call `scripts/swift-test.sh`. The build must produce a complete locally signed `build/Oncepath.app`, with no unexpected toolchain downloads. Signature verification checks bundle integrity only. If verification fails or macOS blocks the app, stop and report the release, OS and exact sanitized failure. Do not weaken platform protections. In Finder open the verified bundle in place and retain it at a stable location.
6. Start with a synthetic PNG using the file picker. No broad desktop permission, Accessibility, Input Monitoring, microphone or sign-in should be requested. Select **Handoff**, check source lines and the final preview, approve one new file and verify its content. Only then try an optional single-window still from TextEdit or Preview through the system picker. Canceling must create no capture. Do not request whole-display access to work around a failed picker.
7. English natural-language assistance uses the [local SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel). Check runtime availability and language support even on eligible hardware. Apple's [availability guide](https://support.apple.com/en-us/121115) describes regional, settings and model-download considerations. Asset downloads can require network access before offline use. If unavailable, keep exact-label extraction and manual review usable. Never opt into cloud processing, bypass system guardrails or substitute a provider silently.

## Updates, loss and removal

**Keep the previous app intact.** Quit Oncepath, back up, build the new version in a separate checkout and check the exact revision. Test a read of an existing synthetic workflow before using real material. Apple [TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/) explains that an ad hoc designated requirement identifies a specific code version. A rebuild can change identity. Recheck permissions and Keychain access. Never approve an unexpected access prompt based on the app name alone. An unexplained prompt or unreadable store blocks the upgrade. Keep the original files and key. Do not initialize an empty store over an existing one.

| Data | Recovery plan and limits |
| --- | --- |
| Original screenshots and source documents | Users retain their originals. Oncepath is not a backup service. A still that was never saved may be impossible to reproduce. |
| Approved handoffs | New UTF‑8 plaintext files live under `~/Library/Application Support/Oncepath/Outputs`. These have independent lifetimes from seven-day sanitized history. Back up wanted files to encrypted storage and explicitly remove unwanted outputs. Finder copies, search indexes and older backups may persist. |
| Workflow definitions, settings, preferences and history | Sensitive SQLite fields depend on the matching local Keychain secret. With the app closed, use a trusted encrypted user-level or full-system backup covering application data, SQLite sidecars and the user's keychain. A database alone cannot recover encrypted fields. Do not promise cross-machine key recovery. |
| Portable exports, where supported | Inspect the contents first and encrypt outside the app before copying. Store the recovery password separately. Export does not imply import support. If key recovery fails, recreate non-secret recipes and settings by hand. |
| Code and design assets | Recover from the approved Git tag or private checkpoint. Never include user data, Keychain files, signing identities or runtime exports in source control. |

Use a trusted encrypted disk and keep its password separately from the Mac and backup. See [Apple's Time Machine guidance](https://support.apple.com/guide/mac-help/keep-your-time-machine-backup-disk-secure-mh21241/mac). The zero-spend assumption requires existing storage. Apple [TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains) distinguishes file-based and entitlement-bound Keychain implementations and notes that a keychain file may have additional dependencies on macOS 26.4+. Never rely on manually copying one keychain file. Require a non-synchronizing protected local key and qualify it with the actual app signature.

For a restore drill, use a disposable account with synthetic records. Restore the matching user environment through the supported macOS backup process, retain the original backup, open the matching trusted app build and verify one recipe and preference. Check an output against its original digest. Deny Keychain access in a separate test and verify an explicit locked state with no writes or key replacement. On loss of the key, preserve the encrypted store for possible later recovery, restore plaintext outputs separately and start a new profile only after informed consent. Never ask a tester to send a key, database or backup.

Rollback requires the previous app **and** a compatible pre-upgrade snapshot. If schema versions differ, stop instead of opening a newer database with old code. For removal, quit, preserve wanted files first, remove the app, then separately confirm deletion of app data and the matching Oncepath Keychain item. Removing a key can permanently lock encrypted backups. Revoke any previously granted access in System Settings. Do not remove unrelated keychain entries, source documents or user outputs implicitly.

## Candidate release checklist

Keep dated evidence in the project state or release notes, including exact commit, toolchain, OS, chip, memory, model mode, participant count, failures and untested combinations. Publish only sanitized aggregates. All boxes are initially open.

- [ ] Founder approves candidate scope, intended audience and access. Confirm the working name, repository identity, license, notices and Apple [Foundation Models terms](https://developer.apple.com/support/terms/acceptable-use-requirements-for-the-foundation-models-framework). Reject secrets, private traces and unreviewed dependency changes.
- [ ] Fresh checkout passes project checks, `make test`, `make app` and bundle verification. Record prerequisites and installation time separately from model download and startup. Validate minimum advertised OS or narrow the published compatibility claim with approval. Test an independent clean Mac environment before broad rollout.
- [ ] Verify English extraction with model enabled and unavailable, offline with provisioned assets, changed input, ambiguous evidence and hostile visible text. No model download should be needed for manual review. Observe actual network behavior. Document any system traffic separately.
- [ ] Verify picker cancellation, unsupported-window refusal, one still only, no microphone or desktop control, immediate cancellation and no persistence of screenshots. Test lock, sleep and permission loss.
- [ ] Verify explicit approval binds the exact preview, exclusive new files only, no overwrite, digest readback, disk-full handling and no success claim after mismatch. Confirm optional Finder reveal is separately requested.
- [ ] Test Keychain denial and identity changes across builds, database migrations, retention, deletion, encrypted recovery drill and rollback. Preserve the previous release and pre-upgrade backup through these tests.
- [ ] Pass all P0 benchmark, regression and security gates, with zero unresolved release blockers. Repeat [the demonstration and pilot checks](../business/launch.md) for the applicable stage. Document any unsupported cases. Do not convert a dry run into a benchmark result.
- [ ] Confirm issue templates, private reporting channel, known issues, release notes, source revision and reproducible build commands. Obtain separate founder authorization before any public visibility change, download, announcement or outside invitation. Verify approved tags and remote contents afterward.

### Later binary channel

Only after budget and distribution approval, obtain Developer ID Application credentials through the authorized account holder, keep private keys and notarization credentials outside Git, apply hardened runtime and minimal entitlements, sign nested code then the app, notarize, staple and validate the distributable per [Apple's procedure](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/). Check Gatekeeper on a clean Mac using an actual browser download, test upgrade from a local build and publish checksums with the signed release. A checksum alone cannot establish publisher identity. Require a fresh security review before introducing an updater.
