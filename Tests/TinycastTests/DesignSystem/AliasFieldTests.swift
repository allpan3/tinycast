import AppKit
import SwiftUI
import Testing

@testable import Tinycast

extension DesignSystemSuite {
    @MainActor
    @Suite("Alias Field")
    struct AliasFieldTests {
        @Test(arguments: [false, true])
        func aSpaceAliasKeepsItsNativeTextThroughDisplayFocusAndEdits(dark: Bool) throws {
            let field = try MountedAliasField(dark: dark)
            let (aliases, editor, key) = (field.aliases, field.editor, MountedAliasField.key)
            #expect(editor.string == " ", "Space's native text stays blank")
            #expect(editor.accessibilityValue() == "Space", "accessibility reads Space without inserting it")
            #expect(editor.string == " ", "reading accessibility cannot change the alias")
            #expect(!aliases.opensImmediately(for: key), "a new Space alias requires Enter")

            aliases.setOpensImmediately(true, for: key)
            field.settle()
            #expect(editor.string == " ", "changing activation cannot insert a second Space label")
            field.window.makeFirstResponder(editor)
            field.settle()
            #expect(editor.string == " ", "focusing Space cannot turn it into the word Space")
            let font = try #require(editor.font)
            let labelWidth = ("Space" as NSString).size(withAttributes: [.font: font]).width
            let editorOrigin = field.window.convertPoint(toScreen: editor.convert(NSPoint.zero, to: nil))
            for index in 0...1 {
                let range = NSRange(location: index, length: 0)
                editor.setSelectedRange(range)
                field.settle()
                let caret = editor.firstRect(forCharacterRange: range, actualRange: nil)
                #expect(
                    abs(caret.minX - editorOrigin.x - labelWidth) <= 1,
                    "Space's caret sits at its label's end at position \(index)")
            }
            field.window.makeFirstResponder(nil)
            field.settle()
            #expect(aliases.alias(for: key) == " ", "focus loss preserves the saved Space alias")

            aliases.setAlias("files", for: key)
            field.settle()
            #expect(editor.string == "files", "a normal alias still displays its actual text")
            #expect(editor.textContainerInset.width == 0, "a letter alias keeps its original editing area")
            #expect(editor.accessibilityValue() == "files", "normal alias accessibility stays native")

            aliases.setAlias(" ", for: key)
            field.settle()
            field.window.makeFirstResponder(editor)
            editor.selectAll(nil)
            editor.insertText("f", replacementRange: editor.selectedRange())
            field.settle()
            field.window.makeFirstResponder(nil)
            field.settle()
            #expect(aliases.alias(for: key) == "f", "editing Space commits the user's replacement")
            #expect(!aliases.opensImmediately(for: key), "letter replacements cannot inherit auto-activation")

            aliases.setAlias("", for: key)
            field.settle()
            #expect(editor.string.isEmpty, "clearing an alias empties the native editor")

            field.window.makeFirstResponder(editor)
            editor.insertText(" ", replacementRange: NSRange(location: 0, length: 0))
            field.settle()
            let typedCaret = editor.firstRect(forCharacterRange: editor.selectedRange(), actualRange: nil)
            #expect(
                abs(typedCaret.minX - editorOrigin.x - labelWidth) <= 1,
                "typing Space places the caret at its label's end")
        }
    }
}

/// The shipped `AliasField` for Search Files, holding a Space alias, in an off-screen window.
@MainActor
private final class MountedAliasField {
    static let key = "command:search-files"

    let aliases: AliasStore
    let window: NSWindow
    let editor: NSTextView
    private let hosting: NSView
    private let scratch: ScratchDefaults

    init(dark: Bool) throws {
        scratch = try ScratchDefaults("alias-field")
        aliases = AliasStore(defaults: scratch.defaults)
        aliases.setAlias(" ", for: Self.key)
        hosting = NSHostingView(
            rootView: AliasField(key: Self.key, name: "Search Files")
                .environment(aliases)
                .frame(width: 140, height: 32))
        window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: 140, height: 32),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = hosting
        window.orderFront(nil)
        Self.settle(hosting)
        editor = try #require(Self.editor(in: hosting), "the alias field mounts its native editor")
    }

    isolated deinit {
        window.close()
    }

    func settle() {
        Self.settle(hosting)
    }

    /// Lays the host out, which is where SwiftUI applies a changed alias to its AppKit editor.
    private static func settle(_ hosting: NSView) {
        hosting.layoutSubtreeIfNeeded()
    }

    private static func editor(in view: NSView) -> NSTextView? {
        if let editor = view as? NSTextView { return editor }
        return view.subviews.lazy.compactMap { editor(in: $0) }.first
    }
}
