import AppKit

enum Credits {
    static let author = "Danyil Kobzar"
    static let github = URL(string: "https://github.com/polodarb")!
    static let x = URL(string: "https://x.com/polodarb")!
    static let engine = URL(string: "https://github.com/dkaraush/tinyasr")!

    /// For the About panel.
    static var panel: NSAttributedString {
        let text = NSMutableAttributedString()
        let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let center = NSMutableParagraphStyle()
        center.alignment = .center
        func add(_ string: String, link: URL? = nil) {
            var attributes: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: center,
                                                             .foregroundColor: NSColor.labelColor]
            if let link { attributes[.link] = link }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }
        add("Made by \(author)\n")
        add("GitHub @polodarb", link: github)
        add("  ·  ")
        add("X @polodarb", link: x)
        add("\n\nFully open source, GPL-3.0-or-later.\nSpeech recognition by ")
        add("tinyasr", link: engine)
        add(" (dkaraush).")
        return text
    }
}
