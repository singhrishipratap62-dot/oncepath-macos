# Platform evidence and reuse • 16 December 2026

## What was actually checked

On the designated Mac, arm64 macOS 26.4, Apple Command Line Tools, Swift 6.3, macOS SDK 26.4, Git 2.50.1, GitHub CLI 2.103.3 and Python 3.15.2 were observed. A compiler-only probe targeting arm64 macOS 26.0 accepted SwiftUI, AppKit, FoundationModels, Vision, ScreenCaptureKit, Security, CryptoKit, SQLite3, ImageIO and UniformTypeIdentifiers. SDK interfaces expose single-window picker mode, the screenshot method, model availability and context size. Token counting calls inspected require 26.4. This is evidence for building a spike. No capture permission, AI eligibility, OCR accuracy, model speed, signing identity continuity or release reliability has been tested.

| Decision | Verified basis | What to prove before shipping |
|---|---|---|
| SwiftUI scenes with AppKit panel | [Apple NSPanel](https://developer.apple.com/documentation/appkit/nspanel) and [NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace/activatefileviewerselecting%28_%3A%29) support a floating panel and Finder reveal | Focus, VoiceOver, Escape, display changes and explicit reveal. Dispatch alone cannot prove a visible selection. |
| Picker first, one still frame | [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit), [picker](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker) and [screenshot manager](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager) | Verify picker filter maps to one eligible window, handling of protected content, OS prompts and revocation on both target versions. Reject uncertain identity. No continuous recording. |
| Local line geometry | [Vision text recognition](https://developer.apple.com/documentation/vision/vnrecognizetextrequest) yields candidates with boxes | OCR misses punctuation and dark/low contrast text. Calibrate threshold on held-out Mac captures. Work in oriented image coordinates. |
| Apple on-device planner | [Availability](https://developer.apple.com/documentation/foundationmodels/detecting-available-apple-foundation-models), [guided generation](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models), [context](https://developer.apple.com/documentation/foundationmodels/managing-the-context-window) | macOS 26, Apple Intelligence enabled, downloaded assets, supported language. A 4,096-token session budget is small. Keep requests bounded and separate. Test missing model and refusals. No server model. |
| Storage and credentials | [Keychain variants on Mac](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains), [CryptoKit](https://developer.apple.com/documentation/cryptokit), [SQLite public domain](https://sqlite.org/copyright.html) | Use system SQLite with a narrow prepared-statement wrapper. Test file-based Keychain ACL after rebuild. No assumption that an ad hoc build has provisioned access groups. |
| Later Accessibility and voice | [AX messaging timeout](https://developer.apple.com/documentation/applicationservices/1459345-axuielementsetmessagingtimeout) and [local speech requirement](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition) | Per-app supported actions vary. Put blocking calls on a bounded worker. Require local speech availability for locale, no server fallback. No permission for either at launch. |

## Dependency and license inventory

No third-party app source, packages, fonts, weights, SDK binaries or images vendored. Planning uses Python standard library, Git, POSIX shell and Make. GitHub CLI is an operator tool. For a dependency-free Swift package commit the manifest and any genuine SwiftPM resolution file if generated. Do not fabricate a lockfile. Compare system versions to `toolchain.lock.json`. Pin SDK and OS in release evidence because system models may change independently of source.

| Component | License or conditions | Disposition |
|---|---|---|
| Own engine, UI, examples, tests and docs | [Apache 2.0](https://opensource.org/license/apache-2.0) proposed and staged | Express patent terms and permissive distribution help adoption and optional commercial hosting. Retain license and applicable notices, mark modified upstream files. No trademark grant. |
| Swift language and toolchain | [Swift license](https://github.com/swiftlang/swift/blob/main/LICENSE.txt), Apple SDK agreements separately | Use installed compiler and system frameworks. No SDK redistribution or extraction of model weights. |
| Apple Foundation Models | [Acceptable use](https://developer.apple.com/support/terms/acceptable-use-requirements-for-the-foundation-models-framework) | Scope to ordinary project materials and human review. No sensitive profiling, high-impact decisions, guardrail bypass or other prohibited use. Recheck before release. |
| SQLite and Apple platform frameworks | System libraries subject to respective terms above | Link on device. No copied binary. Platform dependencies limit portability. |
| Ollama, MLX, Cua, other agents | See provider and ecosystem reports for per-component licensing | No runtime dependency or copied code. Review each exact release including transitive licenses, assets, model terms, telemetry and notices before adoption. |
| Cloud inference | Service terms independent of client code | No MVP credential. Revalidate audience, territory, retention and spend at feature gate. |

MIT is simpler with fewer redistribution duties but lacks Apache's explicit patent language. GPLv3 offers stronger reciprocal distribution. AGPL adds obligations for certain modified network deployments, increasing adoption and hosting friction. See [OSI overview](https://opensource.org/faq) and [ASF compatibility](https://apache.org/licenses/GPL-compatibility.html). Do not combine GPL-only code into an Apache-only distribution without resolving obligations. Exclude noncommercial, ambiguous or unlicensed code. Treat permissive copying as possible competition. Protect trust through tested workflows, quality and support. Confirm license choice and ownership before a public release or outside contribution. No license has been granted to the public by publishing this private plan.

## Build or reuse

| Area | Decision | Alternative and reason |
|---|---|---|
| App shell, settings, panels | Build in SwiftUI and AppKit | Electron/Tauri ease a second OS but add packaging, bridge and privacy surfaces. Native capture and focus are the current risk. |
| Planning and intent | Reuse OS model with own enum schema | Hosting costs money. Bundling a VLM needs RAM, weights and license review. Benchmark Ollama later. |
| Perception, permissions | Reuse system picker and Vision, build verification | Avoid private window APIs and continuous video. |
| Actions, approval, cancellation | Build narrow Swift coordinator with public native APIs | General drivers and gateways carry extra capabilities and permission boundaries. Evaluate bounded Cua later. |
| Learning and replay | Build typed linear recipe and trace compiler | Scripts and prose skills are hard to validate. DAG scheduling has no initial branching use case. |
| Memory, audit, suggestions | Reuse SQLite, CryptoKit and Keychain. Own consent, TTL, scoring | No vector database, raw recording or background daemon needed for low-cardinality settings. |
| Export/import | Foundation encoding plus strict validated grammar | No archives, executable plugins or remote registry. |
| Speech, later | Reuse Apple local speech if available | Compare separately downloaded Whisper only after hardware and model review. |
| Testing and distribution | SwiftPM, Python checks, Git tags and source build | Forking an entire desktop agent imports its auth assumptions. Existing Shortcuts is the first baseline. Paid notarized builds remain gated. |

## Test toolchain finding

The Command Line Tools installation failed to find Swift Testing with plain `swift test`. On a disposable library manifest with macOS 26 as the target, explicit framework and two runtime search paths enabled the generated test to pass. See `scripts/swift-test.sh`. This only validates test discovery and execution. No product code or product tests exist yet.
