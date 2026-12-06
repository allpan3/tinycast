# The VMPal VM

How this fork builds and tests changes. Upstream's own commands are in [development.md](development.md)
and [testing.md](testing.md); this file says where to run them.

Build, test and try every change in the VMPal macOS VM `macOS VM 1`, not on this Mac. This Mac has
no Xcode and no signing identity. The VM has Xcode, the fork's `Tinycast Self-Signed` identity,
`swiftlint` and Node. A change reaches it without a commit, a push or a release.

`./Scripts/vm-run.sh <command>` syncs this checkout into the VM, then runs the command there:

```sh
./Scripts/vm-run.sh xcodebuild -project Tinycast.xcodeproj -scheme Tinycast -configuration Debug \
    -derivedDataPath build/DerivedData build
./Scripts/vm-run.sh xcodebuild test -project Tinycast.xcodeproj -scheme Tinycast \
    -destination "platform=macOS,arch=arm64" -derivedDataPath build/DerivedData \
    -parallel-testing-enabled NO -quiet CODE_SIGNING_ALLOWED=NO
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

Commands such as `./Scripts/sync-strings.sh --unsigned` write to the mirror. Copy any changes you
need back before the next sync. For example, to retrieve the app catalog for review, run

```sh
vmpal cp "macOS VM 1:Developer/tinycast-host/Tinycast/Resources/Localizable.xcstrings" \
    /tmp/Tinycast-Localizable.xcstrings
```

Drive and check the running app with VMPal's MCP tools: `vmpal_screenshot`, `vmpal_observe` and
`vmpal_act`. From a shell, `vmpal ui "macOS VM 1" …` does the same, and `vmpal exec` runs anything
else in the VM.

- **Accessibility is already granted** to `Tinycast Dev` in the VM. macOS 27 lists it under
  Privacy & Security › Device Control and Data Access. The grant follows the bundle id and signing
  certificate, so rebuilds keep it.
- **Other projects and agents use this VM too.** Don't revert its snapshots, and don't close windows
  Tinycast didn't open. It runs two commands at a time: when both are taken, `vmpal` exits 125 with
  "Two CLI commands are already running". Wait and retry; never cancel a job you didn't start.
- **Known failures in this VM** also occur on unmodified upstream v0.23.0. Vision returns
  `unknownError` in `ClipboardTextTests`, text alignment checks fail in `FormInputTests`, and
  `ExtensionUIAppKitTests.extensionFormFitsRequestedColumns` reports unequal column widths.
  Compare failures with the upstream tag before attributing them to the VM.
- **`~/Developer/tinycast` in the VM is a separate clone.** It holds the local release tags and
  packages of earlier releases. Leave it alone.

If the VM is ever rebuilt, it needs the `tinycast-host` share, the signing identity from
[signing.md](signing.md) §1, and both `swiftlint` and Node on the login shell's `PATH`.
