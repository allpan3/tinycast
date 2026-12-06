# The VMPal VM

How this fork builds and tests changes. Upstream's own commands are in [development.md](development.md)
and [testing.md](testing.md); this file says where to run them.

Build, test and try every change in the VMPal macOS VM `macOS VM 1`, not on this Mac. This Mac has
no Xcode and no signing identity. The VM has Xcode, the fork's `Tinycast Self-Signed` identity,
`swiftlint` and `xcodegen`. A change reaches it without a commit, a push or a release.

`./Scripts/vm-run.sh <command>` syncs this checkout into the VM, then runs the command there:

```sh
./Scripts/vm-run.sh xcodebuild -project Tinycast.xcodeproj -scheme Tinycast -configuration Debug \
    -derivedDataPath build/DerivedData build
./Scripts/vm-run.sh xcodebuild test -project Tinycast.xcodeproj -scheme Tinycast \
    -destination "platform=macOS,arch=arm64" -derivedDataPath build/DerivedData -quiet \
    CODE_SIGNING_ALLOWED=NO
./Scripts/vm-run.sh ./Scripts/lint.sh
./Scripts/vm-run.sh osascript -e 'quit app "Tinycast Dev"'    # open only activates a running copy
./Scripts/vm-run.sh open "build/DerivedData/Build/Products/Debug/Tinycast Dev.app"
```

The VM reads this checkout read-only from the shared folder `tinycast-host`. Each run copies it with
`rsync --delete` into `~/Developer/tinycast-host` in the VM, without `.git/` and `build/`. So the VM
tests uncommitted edits, and its own `build/` survives. Never edit the mirror, because the next sync
overwrites it; run git on this Mac. `TINYCAST_VM` names a different VM.

The VM's login keychain is often locked, and a signed build then fails with `errSecInternalComponent`.
Tests and checks don't need the signature, so the test command above passes `CODE_SIGNING_ALLOWED=NO`.
A build you want to run does need it, because the Accessibility grant follows the signing certificate:
unlock the keychain in the VM first.

A command that writes sources, such as `xcodegen generate` or `lint.sh --fix`, writes them into the
mirror. Copy the result back before the next sync:

```sh
vmpal cp "macOS VM 1:Developer/tinycast-host/Tinycast.xcodeproj/project.pbxproj" \
    Tinycast.xcodeproj/project.pbxproj
```

The VM's `xcodegen` writes `LastUpgradeCheck = 1430` where upstream's project has `1600`. Keep
upstream's value, so the generated project differs only in what the change added.

Drive and check the running app with VMPal's MCP tools: `vmpal_screenshot`, `vmpal_observe` and
`vmpal_act`. From a shell, `vmpal ui "macOS VM 1" …` does the same, and `vmpal exec` runs anything
else in the VM.

- **Accessibility is already granted** to `Tinycast Dev` in the VM. macOS 27 lists it under
  Privacy & Security › Device Control and Data Access. The grant follows the bundle id and signing
  certificate, so rebuilds keep it.
- **Other projects and agents use this VM too.** Don't revert its snapshots, and don't close windows
  Tinycast didn't open. It runs two commands at a time: when both are taken, `vmpal` exits 125 with
  "Two CLI commands are already running". Wait and retry; never cancel a job you didn't start.
- **`ClipboardTextTests` and `FormInputTests` fail in this VM**, on upstream's source too: Vision
  text recognition raises `CRImageReaderError.unknownError`, and the text-rendering captures come
  back wrong. A failure there says nothing about a change, so those two stay unverified.
- **`~/Developer/tinycast` in the VM is a separate clone.** It holds the local release tags and
  packages of earlier releases. Leave it alone.

If the VM is ever rebuilt, it needs the `tinycast-host` share, the signing identity from
[signing.md](signing.md) §1, and `swiftlint` and `xcodegen` on the login shell's `PATH`. Start
`xcodegen` from a wrapper script, not a symlink: it finds its presets next to the path it ran from.
