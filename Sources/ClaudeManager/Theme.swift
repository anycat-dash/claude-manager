import SwiftUI
import AppKit
import SwiftTerm

/// Tokyo Night Moon palette + helpers to theme the app chrome and SwiftTerm panes.
enum Theme {
    // Core palette (Tokyo Night Moon)
    static let bg: UInt32        = 0x222436
    static let bgDark: UInt32    = 0x1e2030
    static let bgHighlight: UInt32 = 0x2f334d
    static let fg: UInt32        = 0xc8d3f5
    static let fgDark: UInt32    = 0x828bb8
    static let comment: UInt32   = 0x636da6
    static let blue: UInt32      = 0x82aaff
    static let cyan: UInt32      = 0x86e1fc
    static let selection: UInt32 = 0x2d3f76
    static let cursor: UInt32    = 0xc8d3f5
    static let border: UInt32    = 0x3b4261

    // 16 ANSI colors
    nonisolated(unsafe) static let ansi: [SwiftTerm.Color] = [
        term(0x1b1d2b), // 0 black
        term(0xff757f), // 1 red
        term(0xc3e88d), // 2 green
        term(0xffc777), // 3 yellow
        term(0x82aaff), // 4 blue
        term(0xc099ff), // 5 magenta
        term(0x86e1fc), // 6 cyan
        term(0x828bb8), // 7 white
        term(0x444a73), // 8 bright black
        term(0xff757f), // 9 bright red
        term(0xc3e88d), // 10 bright green
        term(0xffc777), // 11 bright yellow
        term(0x82aaff), // 12 bright blue
        term(0xc099ff), // 13 bright magenta
        term(0x86e1fc), // 14 bright cyan
        term(0xc8d3f5)  // 15 bright white
    ]

    // MARK: - Conversions

    static func color(_ hex: UInt32) -> SwiftUI.Color {
        SwiftUI.Color(.sRGB,
                      red: Double((hex >> 16) & 0xff) / 255,
                      green: Double((hex >> 8) & 0xff) / 255,
                      blue: Double(hex & 0xff) / 255,
                      opacity: 1)
    }

    static func nsColor(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
                green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255,
                alpha: 1)
    }

    static func term(_ hex: UInt32) -> SwiftTerm.Color {
        SwiftTerm.Color(red: UInt16((hex >> 16) & 0xff) &* 257,
                        green: UInt16((hex >> 8) & 0xff) &* 257,
                        blue: UInt16(hex & 0xff) &* 257)
    }

    // MARK: - Apply to a terminal pane

    @MainActor
    static func apply(to terminal: LocalProcessTerminalView) {
        terminal.installColors(ansi)
        terminal.nativeForegroundColor = nsColor(fg)
        terminal.nativeBackgroundColor = nsColor(bg)
        terminal.caretColor = nsColor(cursor)
        terminal.selectedTextBackgroundColor = nsColor(selection)
    }
}
