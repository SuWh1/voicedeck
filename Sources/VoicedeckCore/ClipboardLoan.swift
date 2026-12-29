import AppKit

@MainActor
public struct ClipboardLoan {
    private static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    private static let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    private let pasteboard: NSPasteboard
    private let previousItems: [[NSPasteboard.PasteboardType: Data]]
    private let changeCount: Int

    public init(text: String, on pasteboard: NSPasteboard) {
        self.pasteboard = pasteboard
        // Putting a password back would stop its password manager from clearing it later.
        let isSecret = pasteboard.types?.contains(Self.concealed) == true
        previousItems = (isSecret ? [] : pasteboard.pasteboardItems ?? []).map { item in
            Dictionary(item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }) { first, _ in first }
        }
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: Self.transient)
        changeCount = pasteboard.changeCount
    }

    public func giveBack() {
        guard pasteboard.changeCount == changeCount else { return }
        pasteboard.clearContents()
        pasteboard.writeObjects(previousItems.map { contents in
            let item = NSPasteboardItem()
            contents.forEach { item.setData($0.value, forType: $0.key) }
            return item
        })
    }
}
