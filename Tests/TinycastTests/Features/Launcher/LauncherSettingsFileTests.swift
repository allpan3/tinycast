import Carbon.HIToolbox
import Foundation
import Testing

@testable import Tinycast

extension LauncherSuite {
    @MainActor
    @Suite("Settings File")
    struct LauncherSettingsFileTests {
        static let chord = HotKeyBinding.combo(
            KeyShortcut(carbonKeyCode: kVK_ANSI_V, carbonModifiers: cmdKey | shiftKey))
        static let chordText = "cmd+shift+key-\(kVK_ANSI_V)"
        static let bundleID = "com.example.launcher-file-test"

        // MARK: Invalid command records

        @Test func aNonObjectRecordIsReportedAndChangesNothing() throws {
            let launcher = try Launcher()
            launcher.customizeClipboardHistory()
            let aliasRevision = launcher.aliases.revision
            let visibilityRevision = launcher.visibility.revision
            let issues = launcher.clipboard.write(.object(["clipboard-history": Self.chordText.settingsJSON]))
            #expect(issues.count == 1)
            #expect(launcher.hotKeys.binding(for: .command(.clipboardHistory)) == Self.chord)
            #expect(launcher.aliases.alias(for: Launcher.clipboardHistory) == "ch")
            #expect(!launcher.visibility.isItemVisible(key: Launcher.clipboardHistory))
            #expect(launcher.aliases.revision == aliasRevision)
            #expect(launcher.visibility.revision == visibilityRevision)
        }

        @Test func invalidFieldsAreReportedAndChangeNothing() throws {
            let launcher = try Launcher()
            launcher.customizeClipboardHistory()
            let issues = launcher.clipboard.write(
                .object(["clipboard-history": .object(["shortcut": 5, "alias": true, "showInLauncher": "no"])]
                ))
            #expect(issues.count == 3)
            #expect(launcher.hotKeys.binding(for: .command(.clipboardHistory)) == Self.chord)
            #expect(launcher.aliases.alias(for: Launcher.clipboardHistory) == "ch")
            #expect(!launcher.visibility.isItemVisible(key: Launcher.clipboardHistory))
        }

        @Test func aPartialEditChangesOnlyItsField() throws {
            let launcher = try Launcher()
            launcher.customizeClipboardHistory()
            let issues = launcher.clipboard.write(
                .object(["clipboard-history": .object(["alias": "history"])]))
            #expect(issues.isEmpty)
            #expect(launcher.hotKeys.binding(for: .command(.clipboardHistory)) == Self.chord)
            #expect(launcher.aliases.alias(for: Launcher.clipboardHistory) == "history")
        }

        @Test func deletingACommandRecordRestoresItsDefaults() throws {
            let launcher = try Launcher()
            launcher.customizeClipboardHistory()
            #expect(launcher.clipboard.write(.object([])).isEmpty)
            #expect(launcher.hotKeys.binding(for: .command(.clipboardHistory)) == nil)
            #expect(launcher.aliases.alias(for: Launcher.clipboardHistory) == nil)
            #expect(launcher.visibility.isItemVisible(key: Launcher.clipboardHistory))
        }

        // MARK: An app outside the search scopes

        @Test func clearingTheLastShortcutOfAnUnlistedAppKeepsItsRecord() throws {
            let launcher = try Launcher()
            launcher.customizeUnlistedApp()
            let issues = launcher.apps.write(.object([Self.bundleID: .object(["shortcut": .null])]))
            #expect(issues.isEmpty)
            #expect(launcher.shortcuts.commit().isEmpty)
            #expect(launcher.hotKeys.binding(for: .app(bundleID: Self.bundleID)) == nil)
            let saved = try #require(launcher.apps.read()[Self.bundleID])
            #expect(saved["alias"] == "outside")
            #expect(saved["showInLauncher"] == false)
        }

        @Test func aPartialEditStillFindsAnUnlistedAppWithoutAShortcut() throws {
            let launcher = try Launcher()
            try launcher.unbindUnlistedApp()
            let issues = launcher.apps.write(.object([Self.bundleID: .object(["alias": "renamed"])]))
            #expect(issues.isEmpty)
            #expect(launcher.aliases.alias(for: Self.bundleID) == "renamed")
        }

        @Test func aScanKeepsAnUnlistedRecordWithoutRestoringItsShortcut() throws {
            let launcher = try Launcher()
            try launcher.unbindUnlistedApp()
            try #require(launcher.apps.write(.object([Self.bundleID: .object(["alias": "renamed"])])).isEmpty)
            #expect(launcher.file.applyInstalled().isEmpty)
            #expect(launcher.hotKeys.binding(for: .app(bundleID: Self.bundleID)) == nil)
            #expect(launcher.aliases.alias(for: Self.bundleID) == "renamed")
        }

        @Test func deletingARetainedRecordClearsItEverywhere() throws {
            let launcher = try Launcher()
            try launcher.unbindUnlistedApp()
            #expect(launcher.apps.write(.object([])).isEmpty)
            #expect(launcher.aliases.alias(for: Self.bundleID) == nil)
            #expect(launcher.visibility.isItemVisible(key: Self.bundleID))
            #expect(launcher.apps.read()[Self.bundleID] == nil)
        }

        // MARK: Records waiting for their app

        @Test func anUnknownAppsRecordWaitsWithoutApplying() throws {
            let launcher = try Launcher()
            let record: SettingsFileJSON = .object([
                "shortcut": Self.chordText.settingsJSON, "alias": "later", "showInLauncher": true
            ])
            #expect(launcher.apps.write(.object([Self.bundleID: record])).isEmpty)
            #expect(launcher.shortcuts.commit().isEmpty)
            #expect(launcher.hotKeys.binding(for: .app(bundleID: Self.bundleID)) == nil)
            #expect(launcher.aliases.alias(for: Self.bundleID) == nil)
        }

        @Test func aWaitingRecordAcceptsAPartialEdit() throws {
            let launcher = try Launcher()
            try launcher.waitForUnknownApp()
            let saved = try #require(launcher.apps.read()[Self.bundleID])
            #expect(saved["shortcut"] == Self.chordText.settingsJSON)
            #expect(saved["alias"] == "later")
            #expect(saved["showInLauncher"] == false)
        }

        @Test func aMalformedWaitingRecordIsReportedAndKeepsItsValues() throws {
            let launcher = try Launcher()
            try launcher.waitForUnknownApp()
            let saved = try #require(launcher.apps.read()[Self.bundleID])
            #expect(launcher.apps.write(.object([Self.bundleID: false])).count == 1)
            #expect(launcher.apps.read()[Self.bundleID] == saved)
        }

        @Test func aWaitingRecordSurvivesARelaunch() throws {
            let launcher = try Launcher()
            try launcher.waitForUnknownApp()
            let saved = try #require(launcher.apps.read()[Self.bundleID])
            #expect(launcher.relaunched().appsBinding(for: .applications).read()[Self.bundleID] == saved)
        }

        @Test func theFirstScanThatFindsTheAppAppliesItsWaitingRecord() throws {
            let launcher = try Launcher()
            try launcher.waitForUnknownApp()
            launcher.install(Self.bundleID, kind: .application)
            #expect(launcher.file.applyInstalled().isEmpty)
            #expect(launcher.hotKeys.binding(for: .app(bundleID: Self.bundleID)) == Self.chord)
            #expect(launcher.aliases.alias(for: Self.bundleID) == "later")
            #expect(!launcher.visibility.isItemVisible(key: Self.bundleID))
        }

        @Test func aSecondScanNeverReplaysTheFile() throws {
            let launcher = try Launcher()
            try launcher.applyWaitingRecord()
            launcher.aliases.setAlias("edited in app", for: Self.bundleID)
            #expect(launcher.file.applyInstalled().isEmpty)
            #expect(launcher.aliases.alias(for: Self.bundleID) == "edited in app")
        }

        @Test func anAppliedRecordStaysInTheMirrorOnceItsAppGoes() throws {
            let launcher = try Launcher()
            try launcher.applyWaitingRecord()
            launcher.aliases.setAlias("edited in app", for: Self.bundleID)
            launcher.installed.entries = []
            launcher.hotKeys.setBinding(nil, for: .app(bundleID: Self.bundleID))
            #expect(launcher.apps.read()[Self.bundleID]?["alias"] == "edited in app")
        }

        @Test func aDeletedWaitingPaneRecordIsNeverApplied() throws {
            let launcher = try Launcher()
            let panes = launcher.file.panesBinding(for: .systemSettings)
            let record: SettingsFileJSON = .object(["shortcut": Self.chordText.settingsJSON, "alias": "pane"])
            #expect(panes.write(.object([Self.bundleID: record])).isEmpty)
            #expect(panes.write(.object([])).isEmpty)
            launcher.install(Self.bundleID, kind: .systemSettings)
            #expect(launcher.file.applyInstalled().isEmpty)
            #expect(launcher.hotKeys.binding(for: .settingsPane(bundleID: Self.bundleID)) == nil)
            #expect(launcher.aliases.alias(for: Self.bundleID) == nil)
        }

        // MARK: Shortcuts across sections

        @Test func aShortcutMovesAcrossSectionsWithoutAConflict() throws {
            let launcher = try Launcher()
            launcher.hotKeys.setBinding(Self.chord, for: .command(.clipboardHistory))
            let launcherShortcut = launcher.shortcuts.binding(
                for: .launcherShortcut, action: .togglePalette, name: "App Launcher")
            let issues =
                launcherShortcut.write(Self.chordText.settingsJSON) + launcher.clipboard.write(.object([]))
                + launcher.shortcuts.commit()
            #expect(issues.isEmpty)
            #expect(launcher.hotKeys.binding(for: .togglePalette) == Self.chord)
            #expect(launcher.hotKeys.binding(for: .command(.clipboardHistory)) == nil)
        }

        // MARK: Space aliases

        @Test func aSingleSpaceIsAnAliasButOtherBlanksAreNot() throws {
            let scratch = try ScratchDefaults("space-alias")
            let aliases = AliasStore(defaults: scratch.defaults)
            let key = CommandID.searchFiles.rawValue
            aliases.setAlias(" ", for: key)
            #expect(aliases.alias(for: key) == " ")
            #expect(AliasStore(defaults: scratch.defaults).alias(for: key) == " ", "Space survives reloading")
            let revision = aliases.revision
            aliases.setAlias(" ", for: key)
            #expect(aliases.revision == revision, "saving Space again keeps the revision")
            aliases.setAlias("", for: key)
            #expect(aliases.alias(for: key) == nil)
            #expect(AliasStore(defaults: scratch.defaults).alias(for: key) == nil, "clearing Space is persisted")
            for blank in ["  ", "\t", "\n", " \t "] {
                aliases.setAlias(blank, for: key)
                #expect(aliases.alias(for: key) == nil, "other blank aliases are discarded")
            }
        }

        @Test func aBackupImportKeepsASpaceAliasAndDropsOtherBlanks() throws {
            let scratch = try ScratchDefaults("space-alias-import")
            let aliases = AliasStore(defaults: scratch.defaults)
            let key = CommandID.searchFiles.rawValue
            aliases.replace([key: " ", "blank": "  ", "empty": "", "normal": "files "])
            #expect(aliases.alias(for: key) == " ")
            #expect(aliases.aliases.count == 2)
            #expect(aliases.alias(for: "normal") == "files ", "normal aliases stay as typed")
            #expect(AliasStore(defaults: scratch.defaults).alias(for: key) == " ", "imported Space is persisted")
        }

        @Test func settingsJSONAppliesRendersAndClearsASpaceAlias() throws {
            let launcher = try Launcher()
            let binding = launcher.file.commandsBinding(for: .fileSearchCommands, owner: .fileSearch)
            let key = CommandID.searchFiles.rawValue
            #expect(binding.write(.object(["search-files": .object(["alias": " "])])).isEmpty)
            #expect(launcher.aliases.alias(for: key) == " ")
            #expect(binding.read()["search-files"]?["alias"] == " ")
            #expect(binding.write(.object(["search-files": .object(["alias": ""])])).isEmpty)
            #expect(launcher.aliases.alias(for: key) == nil)
            #expect(binding.read()["search-files"] == nil, "the cleared record no longer renders")
        }

        @Test func openingASpaceAliasImmediatelyIsAnExplicitChoice() throws {
            let scratch = try ScratchDefaults("space-activation")
            let aliases = AliasStore(defaults: scratch.defaults)
            let key = CommandID.searchFiles.rawValue
            aliases.setAlias(" ", for: key)
            #expect(!aliases.opensImmediately(for: key), "a new Space alias requires Enter")
            aliases.setOpensImmediately(true, for: key)
            #expect(aliases.opensImmediately(for: key))
            #expect(AliasStore(defaults: scratch.defaults).opensImmediately(for: key), "the choice survives relaunch")
            aliases.setOpensImmediately(false, for: key)
            #expect(!aliases.opensImmediately(for: key), "the user can return to confirmation")

            aliases.setOpensImmediately(true, for: key)
            aliases.setAlias("files", for: key)
            #expect(!aliases.opensImmediately(for: key), "a letter alias cannot open immediately")
            aliases.setOpensImmediately(true, for: key)
            #expect(aliases.immediateAliases.isEmpty, "a letter alias cannot opt in")
            aliases.setAlias(" ", for: key)
            #expect(!aliases.opensImmediately(for: key), "reassigning Space defaults to confirmation")

            aliases.setOpensImmediately(true, for: key)
            aliases.removeKeys([key])
            #expect(aliases.immediateAliases.isEmpty, "removing the entry also removes its choice")
        }

        @Test func aSpaceAliasFromBeforeTheChoiceKeepsOpeningImmediately() throws {
            let scratch = try ScratchDefaults("space-activation-upgrade")
            let key = CommandID.searchFiles.rawValue
            scratch.defaults.set([key: " "], forKey: "launcherAliases")
            let existing = AliasStore(defaults: scratch.defaults)
            #expect(existing.opensImmediately(for: key))
            existing.setOpensImmediately(false, for: key)
            #expect(
                !AliasStore(defaults: scratch.defaults).opensImmediately(for: key),
                "confirmation persists for an existing Space alias")
        }

        @Test func settingsJSONCarriesTheImmediateChoices() throws {
            let launcher = try Launcher()
            let binding = launcher.file.immediateAliasesBinding(for: .immediateAliases)
            let key = CommandID.searchFiles.rawValue
            #expect(binding.write([key, "extension:old/action"].settingsJSON).isEmpty)
            launcher.aliases.setAlias(" ", for: key)
            #expect(launcher.aliases.opensImmediately(for: key), "file order cannot discard a later alias's choice")
            #expect(binding.read() == [key].settingsJSON)
            #expect(binding.write([true].settingsJSON).count == 1, "an invalid choice is reported")
            #expect(launcher.aliases.opensImmediately(for: key), "an invalid choice keeps the current one")
            #expect(binding.write([String]().settingsJSON).isEmpty)
            #expect(!launcher.aliases.opensImmediately(for: key), "clearing the choices restores confirmation")
        }
    }
}

@MainActor
private final class Launcher {
    final class Installed {
        var entries: [AppEntry] = []
    }

    static let clipboardHistory = CommandID.clipboardHistory.rawValue

    let installed = Installed()
    let hotKeys: HotKeyManager
    let aliases: AliasStore
    let visibility: VisibilityStore
    let shortcuts: HotKeySettingsFile
    let file: LauncherSettingsFile
    let clipboard: SettingsFileBinding
    let apps: SettingsFileBinding
    private let scratch: ScratchDefaults

    init() throws {
        scratch = try ScratchDefaults("launcher-settings-file")
        hotKeys = HotKeyManager(defaults: scratch.defaults, center: FakeHotKeyCenter())
        aliases = AliasStore(defaults: scratch.defaults)
        visibility = VisibilityStore(defaults: scratch.defaults)
        shortcuts = HotKeySettingsFile(hotKeys: hotKeys)
        file = Self.file(
            installed: installed, aliases: aliases, visibility: visibility, shortcuts: shortcuts,
            defaults: scratch.defaults)
        clipboard = file.commandsBinding(for: .clipboardCommands, owner: .clipboard)
        apps = file.appsBinding(for: .applications)
    }

    func relaunched() -> LauncherSettingsFile {
        Self.file(
            installed: installed, aliases: aliases, visibility: visibility, shortcuts: shortcuts,
            defaults: scratch.defaults)
    }

    func install(_ bundleID: String, kind: AppEntry.Kind) {
        installed.entries = [
            AppEntry(
                id: bundleID, name: "Fixture", url: URL(fileURLWithPath: "/fixture"), bundleID: bundleID,
                kind: kind)
        ]
    }

    func customizeClipboardHistory() {
        hotKeys.setBinding(LauncherSuite.LauncherSettingsFileTests.chord, for: .command(.clipboardHistory))
        aliases.setAlias("ch", for: Self.clipboardHistory)
        visibility.setItemVisible(false, forKey: Self.clipboardHistory)
    }

    func customizeUnlistedApp() {
        let bundleID = LauncherSuite.LauncherSettingsFileTests.bundleID
        hotKeys.setBinding(LauncherSuite.LauncherSettingsFileTests.chord, for: .app(bundleID: bundleID))
        aliases.setAlias("outside", for: bundleID)
        visibility.setItemVisible(false, forKey: bundleID)
    }

    /// The unlisted app once the file cleared its shortcut, its only claim to being known.
    func unbindUnlistedApp() throws {
        customizeUnlistedApp()
        let cleared: SettingsFileJSON = .object([
            LauncherSuite.LauncherSettingsFileTests.bundleID: .object(["shortcut": .null])
        ])
        try #require(apps.write(cleared).isEmpty)
    }

    func waitForUnknownApp() throws {
        let bundleID = LauncherSuite.LauncherSettingsFileTests.bundleID
        let record: SettingsFileJSON = .object([
            "shortcut": LauncherSuite.LauncherSettingsFileTests.chordText.settingsJSON, "alias": "later",
            "showInLauncher": true
        ])
        try #require(apps.write(.object([bundleID: record])).isEmpty)
        try #require(apps.write(.object([bundleID: .object(["showInLauncher": false])])).isEmpty)
    }

    func applyWaitingRecord() throws {
        try waitForUnknownApp()
        install(LauncherSuite.LauncherSettingsFileTests.bundleID, kind: .application)
        try #require(file.applyInstalled().isEmpty)
    }

    private static func file(
        installed: Installed, aliases: AliasStore, visibility: VisibilityStore, shortcuts: HotKeySettingsFile,
        defaults: UserDefaults
    ) -> LauncherSettingsFile {
        LauncherSettingsFile(
            installedEntries: { installed.entries }, aliases: aliases, visibility: visibility,
            shortcuts: shortcuts, defaults: defaults)
    }
}
