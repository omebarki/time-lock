import AppKit

/// Préavis : petit bandeau en haut à droite, disparaît tout seul.
final class BannerController {
    private var panel: NSPanel?
    private var closeTimer: Timer?

    func show(text: String, seconds: TimeInterval = 12) {
        closeTimer?.invalidate()
        panel?.orderOut(nil)

        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor(calibratedRed: 0.75, green: 0.25, blue: 0.1, alpha: 0.95).cgColor
        content.layer?.cornerRadius = 12
        content.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            label.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
            label.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
        ])

        let newPanel = NSPanel(contentRect: .zero,
                               styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered,
                               defer: false)
        newPanel.level = .statusBar
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.contentView = content
        newPanel.setContentSize(content.fittingSize)

        if let screen = NSScreen.main {
            let frame = newPanel.frame
            newPanel.setFrameOrigin(NSPoint(
                x: screen.visibleFrame.maxX - frame.width - 20,
                y: screen.visibleFrame.maxY - frame.height - 20
            ))
        }
        newPanel.orderFrontRegardless()
        panel = newPanel

        closeTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.panel?.orderOut(nil)
            self?.panel = nil
        }
    }
}
