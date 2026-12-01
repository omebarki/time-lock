import AppKit
import TimeLockCore

/// La teinte de l'état du jour : elle colore la jauge, l'état et le temps restant.
enum DashboardTone {
    case libre, preavis, verrouille, indisponible

    /// Couleur des aplats (jauge).
    var fill: NSColor {
        switch self {
        case .libre: return Self.libreFill
        case .preavis: return Self.preavisFill
        case .verrouille: return Self.verrouilleFill
        case .indisponible: return .tertiaryLabelColor
        }
    }

    /// Couleur du texte et des pictogrammes : plus soutenue en clair, pour rester lisible.
    var text: NSColor {
        switch self {
        case .libre: return Self.libreText
        case .preavis: return Self.preavisText
        case .verrouille: return Self.verrouilleText
        case .indisponible: return .tertiaryLabelColor
        }
    }

    private static let libreFill = NSColor.tlDynamic(light: 0x17A086, dark: 0x4CCFB0)
    private static let libreText = NSColor.tlDynamic(light: 0x0F7A68, dark: 0x4CCFB0)
    private static let preavisFill = NSColor.tlDynamic(light: 0xE08A00, dark: 0xFFB340)
    private static let preavisText = NSColor.tlDynamic(light: 0x9A5B00, dark: 0xFFB340)
    private static let verrouilleFill = NSColor.tlDynamic(light: 0xD8443A, dark: 0xFF7A6B)
    private static let verrouilleText = NSColor.tlDynamic(light: 0xB8322A, dark: 0xFF7A6B)
}

extension NSColor {
    /// Une couleur qui suit l'apparence claire ou sombre de la vue qui la dessine.
    static func tlDynamic(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        }
    }
}

extension NSFont {
    /// La police des durées : système arrondie, chiffres à chasse fixe (rien ne saute d'une minute à l'autre).
    static func tlDuration(ofSize size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let features: [[NSFontDescriptor.FeatureKey: Int]] = [[
            .typeIdentifier: kNumberSpacingType,
            .selectorIdentifier: kMonospacedNumbersSelector,
        ]]
        let descriptor = (base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor)
            .addingAttributes([.featureSettings: features])
        return NSFont(descriptor: descriptor, size: size)
            ?? .monospacedDigitSystemFont(ofSize: size, weight: weight)
    }
}

/// La jauge du jour : une réglette dont la longueur est le temps autorisé (quota, puis
/// rallonges en hachures) et dont la partie pleine est le temps actif déjà écoulé.
final class DayGaugeView: NSView {
    var usedSeconds = 0 { didSet { needsDisplay = true } }
    var quotaSeconds = 0 { didSet { needsDisplay = true } }
    var extensionSeconds = 0 { didSet { needsDisplay = true } }
    var tone = DashboardTone.indisponible { didSet { needsDisplay = true } }

    private let barHeight: CGFloat = 12

    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 22) }

    override func viewDidChangeEffectiveAppearance() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let bar = NSRect(x: 0, y: 0, width: bounds.width, height: barHeight)
        let capsule = NSBezierPath(roundedRect: bar, xRadius: barHeight / 2, yRadius: barHeight / 2)
        let allowed = quotaSeconds + extensionSeconds
        guard allowed > 0 else {
            NSColor.quaternaryLabelColor.setFill()
            capsule.fill()
            return
        }

        let quotaEnd = extensionSeconds > 0
            ? (bar.width * CGFloat(quotaSeconds) / CGFloat(allowed)).rounded()
            : bar.width

        NSGraphicsContext.saveGraphicsState()
        capsule.addClip()

        tone.fill.withAlphaComponent(0.22).setFill()
        NSRect(x: 0, y: 0, width: quotaEnd, height: barHeight).fill()

        if extensionSeconds > 0 {
            let extensionRect = NSRect(x: quotaEnd, y: 0, width: bar.width - quotaEnd, height: barHeight)
            tone.fill.withAlphaComponent(0.10).setFill()
            extensionRect.fill()
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: extensionRect).addClip()
            let hatch = NSBezierPath()
            hatch.lineWidth = 1.5
            var x = extensionRect.minX - barHeight
            while x < extensionRect.maxX {
                hatch.move(to: NSPoint(x: x, y: barHeight))
                hatch.line(to: NSPoint(x: x + barHeight, y: 0))
                x += 5
            }
            tone.fill.withAlphaComponent(0.6).setStroke()
            hatch.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }

        let usedEnd = bar.width * min(1, CGFloat(max(0, usedSeconds)) / CGFloat(allowed))
        if usedEnd > 0 {
            // Bout arrondi, même quand la partie pleine est plus courte que haute.
            let width = max(usedEnd, barHeight)
            let used = NSRect(x: usedEnd - width, y: 0, width: width, height: barHeight)
            tone.fill.setFill()
            NSBezierPath(roundedRect: used, xRadius: barHeight / 2, yRadius: barHeight / 2).fill()
        }

        if extensionSeconds > 0 {
            // Encoche : la fin du quota reste visible, même sous la partie pleine.
            NSColor.windowBackgroundColor.setFill()
            NSRect(x: quotaEnd - 1, y: 0, width: 2, height: barHeight).fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        drawTicks(allowedMinutes: allowed / 60)
    }

    /// Graduations sous la réglette : un trait long par heure, un court entre deux.
    private func drawTicks(allowedMinutes: Int) {
        guard allowedMinutes > 0 else { return }
        let step = [15, 30, 60, 120, 180, 360].first { allowedMinutes / $0 <= 16 } ?? 360
        NSColor.tertiaryLabelColor.setFill()
        var minute = step
        while minute < allowedMinutes {
            let x = (bounds.width * CGFloat(minute) / CGFloat(allowedMinutes)).rounded()
            let isHour = step >= 60 || minute % 60 == 0
            NSRect(x: x - 0.5, y: barHeight + 4, width: 1, height: isHour ? 6 : 3).fill()
            minute += step
        }
    }

    // MARK: Accessibilité

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .levelIndicator }
    override func accessibilityLabel() -> String? { tlStrings.dashGaugeLabel }
    override func accessibilityValue() -> Any? {
        let hm: (Int) -> String = { tlFormatHM(minutes: $0 / 60) }
        return tlStrings.dashGaugeValue(usedHM: hm(usedSeconds), allowedHM: hm(quotaSeconds + extensionSeconds))
    }
}

/// La barre d'un jour dans les quotas : sa longueur compare ce jour aux autres jours de la semaine.
final class QuotaBarView: NSView {
    /// Part du plus grand quota de la semaine, de 0 à 1.
    var fraction: CGFloat = 0 { didSet { needsDisplay = true } }
    var isToday = false { didSet { needsDisplay = true } }

    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 4) }

    override func viewDidChangeEffectiveAppearance() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        NSColor.quaternaryLabelColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        let width = bounds.width * min(1, max(0, fraction))
        guard width > 0 else { return }
        (isToday ? NSColor.labelColor : NSColor.tertiaryLabelColor).setFill()
        let filled = NSRect(x: 0, y: 0, width: max(width, bounds.height), height: bounds.height)
        NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius).fill()
    }
}

/// Le fond de la zone réservée au parent : tout ce qu'elle contient demande le code parent.
final class ParentZoneView: NSView {
    private static let background = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.06)
            : NSColor(white: 0, alpha: 0.045)
    }

    override func viewDidChangeEffectiveAppearance() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        Self.background.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10).fill()
    }
}
