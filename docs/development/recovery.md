# Rebuild the planning workspace

## Source and history

Use a new directory and official GitHub access. Requirements are Git, make, Python 3.9+ and GitHub CLI or an equivalent approved Git credential helper. [Toolchain baseline](../../toolchain.lock.json) records observed versions. No package manager install, API key or paid runner is needed for planning. After setup the checks run offline.

~~~sh
gh auth status
gh api user --jq .login
gh repo view singhrishipratap62-dot/oncepath-macos --json url,visibility,defaultBranchRef
gh repo clone singhrishipratap62-dot/oncepath-macos Oncepath
cd Oncepath
git fetch origin --tags
git fsck --full
git status --short --branch
git rev-parse HEAD
git ls-remote origin refs/heads/main
git tag -n
make check
make next
~~~

Verify matching main SHA, private visibility and read the [index](../../README.md). For an earlier milestone inspect `git show blueprint-v1`. Use `git switch --detach blueprint-v1` only in a clean recovery checkout if that revision is needed. Locate remote WIP using `git branch -r`. Restore via a new branch from the verified remote ref. Preserve divergent work and use reviewed merges. Never force-push to repair a missing folder.

## Future app build

No product manifest or distributable exists in the planning milestone. After A01 use the approved Swift 6.3 and SDK, `swift build` and `scripts/swift-test.sh`. After A05 use `make test` and `make app`. The expected artifact is `build/Oncepath.app`. Confirm `codesign --verify --strict --verbose=2 build/Oncepath.app`. See [distribution](../release/distribution.md) for an isolated install and upgrade. No external Swift package is planned. Commit the generated Package.resolved when dependencies are actually resolved and use locked resolution in release checks. There is no genuine resolution file to restore today.

## Separate confidential recovery

- Keep GitHub recovery codes, second factor and approved password manager recovery material in independent protected locations outside Git and the project. Verify account recovery before loss. After loss revoke affected sessions and rotate any credentials accessible to the lost device. Grant only necessary OS and provider permissions again.
- No application secrets in environment templates. The [nonsecret defaults](../../config/example.json) are a design contract. User choices and future provider tokens belong in private app state and Keychain. Reauthorize with official provider flows. Do not copy login files across hosts or reuse an OAuth host identity.
- Keep encrypted offline or encrypted system backups of the private app data and explicitly wanted output documents separately. A database without its corresponding key may be unreadable. Never place a raw key beside an encrypted database. Rehearse supported Keychain recovery using only disposable records before promising portability. Loss of a nonrecoverable key can mean permanent loss. No automatic Git backup of workflow data, audit or private settings. See [user recovery](../release/distribution.md).
- If a future signing identity exists, protect certificate exports and passphrases separately under the account holder's control. Revoke and reissue compromised certificates using official tools. No signing credentials or billing changes are required today.
