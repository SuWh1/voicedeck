import AppKit
import Observation
import SwiftUI

@MainActor @Observable
final class PillHover {
    var isInside = false
}

@MainActor
final class PillController {
    private static let bottomGap: CGFloat = 6
    private static let noticeGap: CGFloat = 8

    private let dictation: Dictation
    private let pill: OverlayPanel
    private let notice = OverlayPanel()
    private var screenTimer: Timer?

    init(dictation: Dictation, openSettings: @escaping () -> Void) {
        self.dictation = dictation
        let hover = PillHover()
        pill = OverlayPanel()
        let view = PillHostingView(rootView: PillView(dictation: dictation, hover: hover, openSettings: openSettings))
        view.onHover = { hover.isInside = $0 }
        pill.contentView = view
        pill.setContentSize(PillView.areaSize)
        pill.title = "Voicedeck pill"
        notice.ignoresMouseEvents = true
        place()
        pill.orderFrontRegardless()
        screenTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.place() }
        }
        watchNotice()
    }

    // The pill follows the mouse between screens, and the Dock as it moves or hides.
    private func place() {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let origin = NSPoint(x: (area.midX - PillView.areaSize.width / 2).rounded(), y: area.minY + Self.bottomGap)
        if pill.frame.origin != origin { pill.setFrameOrigin(origin) }
        placeNotice()
    }

    private func placeNotice() {
        guard notice.isVisible else { return }
        notice.setFrameOrigin(NSPoint(x: pill.frame.midX - notice.frame.width / 2, y: pill.frame.maxY + Self.noticeGap))
    }

    private func watchNotice() {
        let text = withObservationTracking { dictation.notice } onChange: { [weak self] in
            Task { @MainActor in self?.watchNotice() }
        }
        guard let text else { return notice.orderOut(nil) }
        let content = NSHostingController(rootView: NoticeView(text: text))
        content.sizingOptions = []
        notice.contentViewController = content
        notice.setContentSize(content.sizeThatFits(in: NoticeView.maximumSize))
        notice.orderFrontRegardless()
        placeNotice()
        NSAccessibility.post(element: notice, notification: .announcementRequested, userInfo: [.announcement: text])
    }
}

private final class OverlayPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
}

// SwiftUI hover and first clicks need an active window, and this one never becomes active.
private final class PillHostingView<Content: View>: NSHostingView<Content> {
    var onHover: ((Bool) -> Void)?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.filter { $0.owner === self && $0.userInfo?["pill"] != nil }.forEach(removeTrackingArea)
        let strip = NSRect(x: bounds.midX - 32, y: isFlipped ? bounds.maxY - 32 : 0, width: 64, height: 32)
        addTrackingArea(NSTrackingArea(rect: strip, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: ["pill": true]))
    }

    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
