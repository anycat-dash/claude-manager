import AppKit
import CoreText

enum FontRegistrar {
    static let fontSize: CGFloat = 14

    nonisolated(unsafe) private static var registered = false
    nonisolated(unsafe) private static var resolvedPostScriptName: String?

    static func registerBundledFonts() {
        guard !registered else { return }
        registered = true

        guard let url = Bundle.main.url(
            forResource: "JetBrainsMonoNerdFont-Regular",
            withExtension: "ttf"
        ) else {
            return
        }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)

        // The on-disk filename does not match the font's PostScript name, so read it.
        if let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
           let first = descs.first,
           let ps = CTFontDescriptorCopyAttribute(first, kCTFontNameAttribute) as? String {
            resolvedPostScriptName = ps
        }
    }

    /// The terminal font, falling back to a monospaced system font if the Nerd Font is unavailable.
    static func terminalFont() -> NSFont {
        if let name = resolvedPostScriptName, let font = NSFont(name: name, size: fontSize) {
            return font
        }
        // Try by family name as a secondary path.
        if let font = NSFont(name: "JetBrainsMonoNF-Regular", size: fontSize) {
            return font
        }
        return NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
    }
}
