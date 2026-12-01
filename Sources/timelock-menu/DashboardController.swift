import AppKit
import TimeLockCore

/// La fenêtre du Tableau de bord : état du jour et quotas journaliers lisibles par tous ;
/// rallonge, annulation des rallonges et réglage des quotas sous code parent.
/// Le code est demandé à chaque validation et n'est jamais conservé.
final class DashboardController: NSObject, NSTextFieldDelegate {
    /// Appelé avec l'état renvoyé par le Gardien après une action réussie.
    var onStatusChanged: ((TLStatusPayload) -> Void)?

    private enum Layout {
        static let width: CGFloat = 380
        static let margin: CGFloat = 18
        static let zonePadding: CGFloat = 14
        static let contentWidth = width - 2 * margin
        static let zoneWidth = contentWidth - 2 * zonePadding
        static let fieldWidth: CGFloat = 66
        static let dayWidth: CGFloat = 76
    }

    private enum Feedback {
        case none
        case pending(String)
        case success(String)
        case warning(String)
        case error(String)
    }

    /// La ligne d'un jour dans les quotas journaliers.
    private struct QuotaRow {
        let label: NSTextField
        let bar: QuotaBarView
        let field: NSTextField
        let stepper: NSStepper
    }

    private static let presetMinutes = [15, 30, 60]
    private static let quotaStepMinutes = 15

    private var window: NSWindow?
    private var status: TLStatusPayload?
    private var busy = false
    /// Les quotas tels que le Gardien les a donnés, au format h:mm. Tant que les champs
    /// s'en écartent, une saisie est en cours et le rafraîchissement ne les écrase pas.
    private var savedQuotaTexts: [String: String] = [:]

    private let captionLabel = NSTextField(labelWithString: "")
    private let remainingLabel = NSTextField(labelWithString: "")
    private let stateIcon = NSImageView()
    private let stateTitle = NSTextField(labelWithString: "")
    private let stateDetail = NSTextField(labelWithString: "")
    private let gauge = DayGaugeView()
    private let usedLabel = NSTextField(labelWithString: "")
    private let allowedLabel = NSTextField(labelWithString: "")
    private var presetButtons: [NSButton] = []
    private let extensionField = NSTextField(frame: .zero)
    private let grantButton = NSButton(title: tlStrings.dashGrant, target: nil, action: nil)
    private let cancelButton = NSButton(title: tlStrings.dashCancelExtensions, target: nil, action: nil)
    private var quotaRows: [String: QuotaRow] = [:]
    private let revertButton = NSButton(title: tlStrings.dashRevert, target: nil, action: nil)
    private let saveButton = NSButton(title: tlStrings.dashSave, target: nil, action: nil)
    private let feedbackIcon = NSImageView()
    private let feedbackLabel = NSTextField(wrappingLabelWithString: " ")

    private var quotasDirty: Bool {
        !savedQuotaTexts.isEmpty
            && tlDayKeys.contains { quotaRows[$0]?.field.stringValue != savedQuotaTexts[$0] }
    }

    // MARK: - Ouverture

    /// Ouvre ou referme la fenêtre. `anchor` est le cadre de l'icône de la barre de menus,
    /// en coordonnées d'écran : la fenêtre s'ouvre juste dessous.
    func toggle(anchor: NSRect? = nil) {
        let window = self.window ?? buildWindow()
        if window.isVisible && window.isKeyWindow {
            window.orderOut(nil)
            return
        }
        if !window.isVisible {
            // Réouverture : on repart des valeurs du Gardien, pas d'une saisie abandonnée.
            revertQuotas()
            extensionField.stringValue = ""
            extensionField.textColor = .labelColor
            show(.none)
            refresh()
            place(window, below: anchor)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // Aucun champ actif à l'ouverture : la fenêtre se lit d'abord, elle se règle ensuite.
        window.makeFirstResponder(nil)
    }

    func update(_ status: TLStatusPayload?) {
        self.status = status
        if window != nil { refresh() }
    }

    private func place(_ window: NSWindow, below anchor: NSRect?) {
        guard let anchor,
              let screen = NSScreen.screens.first(where: { $0.frame.intersects(anchor) }) else {
            window.center()
            return
        }
        let visible = screen.visibleFrame
        let size = window.frame.size
        let x = min(max(anchor.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let y = max(visible.minY + 8, min(anchor.minY, visible.maxY) - 6 - size.height)
        window.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - Construction

    private func buildWindow() -> NSWindow {
        let stack = NSStackView(views: [buildToday(), buildParentZone(), buildFeedback()])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.setCustomSpacing(8, after: stack.views[1])
        stack.edgeInsets = NSEdgeInsets(top: 6, left: Layout.margin, bottom: 6, right: Layout.margin)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.widthAnchor.constraint(equalToConstant: Layout.width),
        ])

        let newWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Layout.width, height: 640),
                                 styleMask: [.titled, .closable],
                                 backing: .buffered,
                                 defer: false)
        newWindow.title = "TimeLock"
        newWindow.titlebarAppearsTransparent = true
        newWindow.isReleasedWhenClosed = false
        newWindow.contentView = content
        newWindow.setContentSize(content.fittingSize)
        window = newWindow
        return newWindow
    }

    /// L'état du jour, lisible par tous : temps restant, état, jauge.
    private func buildToday() -> NSView {
        captionLabel.textColor = .secondaryLabelColor

        remainingLabel.font = Self.remainingFont(.semibold)

        stateIcon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        stateTitle.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        stateDetail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        stateDetail.textColor = .secondaryLabelColor
        let stateHead = NSStackView(views: [stateIcon, stateTitle])
        stateHead.orientation = .horizontal
        stateHead.spacing = 5
        let stateStack = NSStackView(views: [stateHead, stateDetail])
        stateStack.orientation = .vertical
        stateStack.alignment = .trailing
        stateStack.spacing = 1

        let numberRow = NSView()
        for view in [remainingLabel, stateStack] {
            view.translatesAutoresizingMaskIntoConstraints = false
            numberRow.addSubview(view)
        }
        NSLayoutConstraint.activate([
            remainingLabel.leadingAnchor.constraint(equalTo: numberRow.leadingAnchor),
            remainingLabel.topAnchor.constraint(equalTo: numberRow.topAnchor, constant: -6),
            remainingLabel.bottomAnchor.constraint(equalTo: numberRow.bottomAnchor),
            stateStack.trailingAnchor.constraint(equalTo: numberRow.trailingAnchor),
            stateStack.bottomAnchor.constraint(equalTo: remainingLabel.lastBaselineAnchor),
            stateStack.leadingAnchor.constraint(greaterThanOrEqualTo: remainingLabel.trailingAnchor,
                                                constant: 12),
        ])

        usedLabel.lineBreakMode = .byTruncatingTail
        usedLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        allowedLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        allowedLabel.textColor = .secondaryLabelColor
        let legend = NSStackView(views: [usedLabel, Self.spacer(), allowedLabel])
        legend.orientation = .horizontal
        legend.alignment = .firstBaseline

        let today = NSStackView(views: [captionLabel, numberRow, gauge, legend])
        today.orientation = .vertical
        today.alignment = .leading
        today.spacing = 0
        today.setCustomSpacing(4, after: numberRow)
        today.setCustomSpacing(4, after: gauge)
        Self.pin(width: Layout.contentWidth, of: [today, numberRow, gauge, legend])
        return today
    }

    /// La zone du parent : rallonge et quotas journaliers, chaque validation demandant le code.
    private func buildParentZone() -> NSView {
        let digits = NSFont.tlDuration(ofSize: NSFont.systemFontSize, weight: .regular)

        // En-tête
        let lock = NSImageView()
        lock.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: nil)
        lock.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        lock.contentTintColor = .secondaryLabelColor
        let notice = NSTextField(labelWithString: tlStrings.dashCodeNotice)
        notice.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        notice.textColor = .secondaryLabelColor
        let header = NSStackView(views: [lock, notice])
        header.orientation = .horizontal
        header.spacing = 5

        // Rallonge
        cancelButton.controlSize = .small
        cancelButton.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        cancelButton.target = self
        cancelButton.action = #selector(cancelExtensions)
        let extensionTitle = NSStackView(views: [Self.sectionTitle(tlStrings.dashExtensionTitle), Self.spacer(), cancelButton])
        extensionTitle.orientation = .horizontal
        extensionTitle.heightAnchor.constraint(equalToConstant: 20).isActive = true

        presetButtons = Self.presetMinutes.map { minutes in
            let button = NSButton(title: "+ " + tlFormatHM(minutes: minutes),
                                  target: self, action: #selector(grantPreset(_:)))
            button.tag = minutes
            button.font = digits
            button.setAccessibilityLabel(tlStrings.dashGrantExtension(hm: tlFormatHM(minutes: minutes)))
            return button
        }
        let presets = NSStackView(views: presetButtons)
        presets.orientation = .horizontal
        presets.distribution = .fillEqually
        presets.spacing = 8

        extensionField.placeholderString = "h:mm"
        extensionField.alignment = .center
        extensionField.font = digits
        extensionField.bezelStyle = .roundedBezel
        extensionField.delegate = self
        extensionField.target = self
        extensionField.action = #selector(grantCustom)
        (extensionField.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        extensionField.setAccessibilityLabel(tlStrings.dashOtherDurationAccessibility)
        extensionField.widthAnchor.constraint(equalToConstant: Layout.fieldWidth).isActive = true
        grantButton.target = self
        grantButton.action = #selector(grantCustom)
        let custom = NSStackView(views: [NSTextField(labelWithString: tlStrings.dashOtherDuration),
                                         extensionField, grantButton, Self.spacer()])
        custom.orientation = .horizontal
        custom.spacing = 8
        custom.alignment = .firstBaseline

        let separator = NSBox()
        separator.boxType = .separator

        // Quotas journaliers
        // La colonne des jours s'élargit pour le plus long, en gras (aujourd'hui), de la langue.
        let todayFont = NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        let dayWidth = tlDayKeys
            .map { (tlStrings.dayLabel($0) as NSString).size(withAttributes: [.font: todayFont]).width }
            .reduce(Layout.dayWidth) { max($0, $1.rounded(.up) + 4) }
        var rows: [NSView] = []
        for key in tlDayKeys {
            let day = tlStrings.dayName(key)
            let label = NSTextField(labelWithString: tlStrings.dayLabel(key))
            label.widthAnchor.constraint(equalToConstant: dayWidth).isActive = true

            let bar = QuotaBarView()
            bar.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let field = NSTextField(frame: .zero)
            field.placeholderString = "h:mm"
            field.alignment = .center
            field.font = digits
            field.bezelStyle = .roundedBezel
            field.delegate = self
            field.setAccessibilityLabel(tlStrings.dashQuotaFieldAccessibility(day: day))
            field.widthAnchor.constraint(equalToConstant: Layout.fieldWidth).isActive = true

            // Le curseur ne garde aucune valeur : il indique seulement le sens du clic.
            let stepper = NSStepper()
            stepper.controlSize = .small
            stepper.minValue = 0
            stepper.maxValue = 2
            stepper.integerValue = 1
            stepper.target = self
            stepper.action = #selector(stepQuota(_:))
            stepper.setAccessibilityLabel(
                tlStrings.dashQuotaStepperAccessibility(day: day, stepMinutes: Self.quotaStepMinutes))

            quotaRows[key] = QuotaRow(label: label, bar: bar, field: field, stepper: stepper)
            let row = NSStackView(views: [label, bar, field, stepper])
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 10
            row.setCustomSpacing(4, after: field)
            rows.append(row)
        }
        let week = NSStackView(views: rows)
        week.orientation = .vertical
        week.alignment = .leading
        week.spacing = 5

        revertButton.target = self
        revertButton.action = #selector(revertQuotas)
        saveButton.target = self
        saveButton.action = #selector(saveQuotas)
        saveButton.keyEquivalent = "\r"
        let footer = NSStackView(views: [Self.spacer(), revertButton, saveButton])
        footer.orientation = .horizontal
        footer.spacing = 8

        let stack = NSStackView(views: [header, extensionTitle, presets, custom, separator,
                                        Self.sectionTitle(tlStrings.dashQuotasTitle), week, footer])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.setCustomSpacing(12, after: header)
        stack.setCustomSpacing(14, after: custom)
        stack.setCustomSpacing(12, after: separator)
        stack.setCustomSpacing(12, after: week)
        stack.translatesAutoresizingMaskIntoConstraints = false
        Self.pin(width: Layout.zoneWidth, of: [extensionTitle, presets, custom, separator, week, footer] + rows)

        let zone = ParentZoneView()
        zone.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: zone.leadingAnchor, constant: Layout.zonePadding),
            stack.trailingAnchor.constraint(equalTo: zone.trailingAnchor, constant: -Layout.zonePadding),
            stack.topAnchor.constraint(equalTo: zone.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: zone.bottomAnchor, constant: -Layout.zonePadding),
            zone.widthAnchor.constraint(equalToConstant: Layout.contentWidth),
        ])
        return zone
    }

    /// Le résultat de la dernière action. Hauteur réservée pour deux lignes :
    /// la fenêtre ne change jamais de taille.
    private func buildFeedback() -> NSView {
        feedbackIcon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        feedbackLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        feedbackLabel.maximumNumberOfLines = 2
        feedbackLabel.preferredMaxLayoutWidth = Layout.contentWidth - 24
        let feedback = NSStackView(views: [feedbackIcon, feedbackLabel])
        feedback.orientation = .horizontal
        feedback.alignment = .centerY
        feedback.spacing = 6
        feedback.heightAnchor.constraint(equalToConstant: 30).isActive = true
        Self.pin(width: Layout.contentWidth, of: [feedback])
        return feedback
    }

    private static func remainingFont(_ weight: NSFont.Weight) -> NSFont {
        .tlDuration(ofSize: 52, weight: weight)
    }

    private static func sectionTitle(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        return label
    }

    private static func spacer() -> NSView {
        let view = NSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    private static func pin(width: CGFloat, of views: [NSView]) {
        views.forEach { $0.widthAnchor.constraint(equalToConstant: width).isActive = true }
    }

    private static func symbol(_ name: String, _ description: String?) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: description)
    }

    // MARK: - Affichage

    private func refresh() {
        let todayKey = tlWeekdayKey()
        for key in tlDayKeys {
            let isToday = key == todayKey
            quotaRows[key]?.label.font = .systemFont(ofSize: NSFont.systemFontSize,
                                                    weight: isToday ? .semibold : .regular)
            quotaRows[key]?.bar.isToday = isToday
        }
        captionLabel.stringValue = tlStrings.dashRemainingCaption(day: tlStrings.dayName(todayKey))

        guard let status, !status.childUser.isEmpty else {
            window?.title = "TimeLock"
            remainingLabel.stringValue = "-:--"
            remainingLabel.font = Self.remainingFont(.light)
            remainingLabel.textColor = .tertiaryLabelColor
            showState(.preavis, symbol: "exclamationmark.triangle.fill",
                      title: status == nil ? tlStrings.dashStateNoAnswer : tlStrings.dashStateNotConfigured,
                      detail: "")
            gauge.tone = .indisponible
            gauge.usedSeconds = 0
            gauge.quotaSeconds = 0
            gauge.extensionSeconds = 0
            usedLabel.attributedStringValue = Self.legend(
                status == nil ? tlStrings.guardianUnreachable + "."
                              : tlStrings.dashNotConfiguredHint,
                value: nil)
            allowedLabel.stringValue = ""
            setControlsEnabled(false)
            return
        }

        window?.title = "TimeLock — \(status.childUser)"
        let hm: (Int) -> String = { tlFormatHM(minutes: $0 / 60) }
        let tone = Self.tone(of: status)

        remainingLabel.stringValue = status.unlockedForDay ? "∞" : hm(status.remainingSeconds)
        remainingLabel.font = Self.remainingFont(.semibold)
        remainingLabel.textColor = tone == .libre ? .labelColor : tone.text
        showState(of: status, tone: tone)

        gauge.tone = tone
        gauge.usedSeconds = status.usedSeconds
        gauge.quotaSeconds = status.quotaSeconds
        gauge.extensionSeconds = status.extensionSeconds

        usedLabel.attributedStringValue = Self.legend(tlStrings.dashUsedPrefix, value: hm(status.usedSeconds))
        let allowed = hm(status.quotaSeconds + status.extensionSeconds)
        allowedLabel.stringValue = status.extensionSeconds > 0
            ? tlStrings.dashAllowed(hm: allowed, extensionHM: hm(status.extensionSeconds))
            : tlStrings.dashAllowed(hm: allowed)
        cancelButton.title = tlStrings.dashCancelExtensions(hm: hm(status.extensionSeconds))

        if !quotasDirty, let weekly = status.weeklyQuotaMinutes {
            for key in tlDayKeys {
                let text = weekly[key].map { tlFormatHM(minutes: $0) } ?? ""
                savedQuotaTexts[key] = text
                quotaRows[key]?.field.stringValue = text
                quotaRows[key]?.field.textColor = .labelColor
            }
        }
        quotasEdited()
    }

    private static func tone(of status: TLStatusPayload) -> DashboardTone {
        if status.unlockedForDay { return .libre }
        if status.blocked { return .verrouille }
        let warnSeconds = (status.warnAtRemainingMinutes.max() ?? 0) * 60
        return status.remainingSeconds <= warnSeconds ? .preavis : .libre
    }

    private func showState(of status: TLStatusPayload, tone: DashboardTone) {
        if status.unlockedForDay {
            showState(tone, symbol: "lock.open.fill", title: tlStrings.dashStateUnlocked,
                      detail: tlStrings.dashStateUnlockedDetail)
        } else if status.blocked {
            showState(tone, symbol: "lock.fill", title: tlStrings.dashStateLocked,
                      detail: tlStrings.dashLockReason(status.reason))
        } else if tone == .preavis {
            showState(tone, symbol: "hourglass.bottomhalf.filled", title: tlStrings.dashStateFree,
                      detail: tlStrings.dashStateFreeSoonDetail)
        } else {
            showState(tone, symbol: "hourglass", title: tlStrings.dashStateFree, detail: "")
        }
    }

    private func showState(_ tone: DashboardTone, symbol: String, title: String, detail: String) {
        stateIcon.image = Self.symbol(symbol, nil)
        stateIcon.contentTintColor = tone.text
        stateTitle.stringValue = title
        stateTitle.textColor = tone.text
        stateDetail.stringValue = detail
        stateDetail.isHidden = detail.isEmpty
    }

    /// Un libellé discret suivi, s'il y en a une, d'une durée mise en avant.
    private static func legend(_ text: String, value: String?) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
        if let value {
            result.append(NSAttributedString(string: value, attributes: [
                .font: NSFont.tlDuration(ofSize: NSFont.systemFontSize, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ]))
        }
        return result
    }

    private func setControlsEnabled(_ enabled: Bool) {
        presetButtons.forEach { $0.isEnabled = enabled }
        extensionField.isEnabled = enabled
        grantButton.isEnabled = enabled
        cancelButton.isEnabled = enabled
        cancelButton.isHidden = (status?.extensionSeconds ?? 0) <= 0
        for row in quotaRows.values {
            row.field.isEnabled = enabled
            row.stepper.isEnabled = enabled
        }
        let dirty = quotasDirty
        saveButton.isEnabled = enabled && dirty
        revertButton.isEnabled = enabled
        revertButton.isHidden = !dirty
    }

    /// À appeler dès que les champs des quotas changent : barres et boutons suivent la saisie.
    private func quotasEdited() {
        let minutes = tlDayKeys.map { key -> Int? in
            guard let value = tlParseHM(quotaRows[key]?.field.stringValue ?? ""),
                  tlQuotaMinutesRange.contains(value) else { return nil }
            return value
        }
        let longest = max(minutes.compactMap { $0 }.max() ?? 0, 60)
        for (key, value) in zip(tlDayKeys, minutes) {
            quotaRows[key]?.bar.fraction = CGFloat(value ?? 0) / CGFloat(longest)
        }
        setControlsEnabled(!busy && !(status?.childUser.isEmpty ?? true))
    }

    private func show(_ feedback: Feedback) {
        let (symbol, text, color): (String?, String, NSColor)
        switch feedback {
        case .none: (symbol, text, color) = (nil, " ", .secondaryLabelColor)
        case .pending(let message): (symbol, text, color) = (nil, message, .secondaryLabelColor)
        case .success(let message):
            (symbol, text, color) = ("checkmark.circle.fill", message, DashboardTone.libre.text)
        case .warning(let message):
            (symbol, text, color) = ("exclamationmark.triangle.fill", message, DashboardTone.preavis.text)
        case .error(let message):
            (symbol, text, color) = ("xmark.octagon.fill", message, DashboardTone.verrouille.text)
        }
        feedbackIcon.image = symbol.flatMap { Self.symbol($0, nil) }
        feedbackIcon.contentTintColor = color
        feedbackIcon.isHidden = symbol == nil
        feedbackLabel.stringValue = text
        feedbackLabel.textColor = color
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        field.textColor = .labelColor
        if quotaRows.values.contains(where: { $0.field === field }) {
            quotasEdited()
        }
    }

    // MARK: - Actions

    /// Vrai si, avec ce total autorisé, le verrouillage tombe dès la validation.
    private func wouldLockNow(allowedSeconds: Int) -> Bool {
        guard let status, !status.blocked, !status.unlockedForDay else { return false }
        return status.usedSeconds >= allowedSeconds
    }

    @objc private func grantPreset(_ sender: NSButton) {
        grantExtension(minutes: sender.tag)
    }

    @objc private func grantCustom() {
        guard let minutes = tlParseHM(extensionField.stringValue),
              tlExtensionMinutesRange.contains(minutes) else {
            extensionField.textColor = .systemRed
            show(.error(tlStrings.dashOtherDurationInvalid))
            return
        }
        grantExtension(minutes: minutes)
    }

    private func grantExtension(minutes: Int) {
        let label = tlFormatHM(minutes: minutes)
        askCode(title: tlStrings.dashGrantExtension(hm: label), warning: nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "extend", minutes: minutes)) { status in
                self?.extensionField.stringValue = ""
                return status.blocked
                    ? .warning(tlStrings.dashExtensionGrantedStillLocked(hm: label))
                    : .success(tlStrings.dashExtensionGranted(hm: label))
            }
        }
    }

    @objc private func cancelExtensions() {
        guard let status else { return }
        let lockWarning = wouldLockNow(allowedSeconds: status.quotaSeconds)
        let cancelled = tlFormatHM(minutes: status.extensionSeconds / 60)
        askCode(title: tlStrings.dashCancelExtensionsTitle(hm: cancelled),
                warning: lockWarning ? tlStrings.dashLockWarning : nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "cancel-extend")) { _ in
                .success(tlStrings.dashExtensionsCancelled)
            }
        }
    }

    /// Un clic sur les flèches : le quota passe au quart d'heure rond suivant ou précédent.
    @objc private func stepQuota(_ sender: NSStepper) {
        let up = sender.integerValue > 1
        sender.integerValue = 1
        guard let (key, row) = quotaRows.first(where: { $0.value.stepper === sender }) else { return }
        let step = Self.quotaStepMinutes
        let current = tlParseHM(row.field.stringValue) ?? tlParseHM(savedQuotaTexts[key] ?? "") ?? 0
        let next = up ? (current / step + 1) * step : ((current + step - 1) / step - 1) * step
        let clamped = min(max(next, tlQuotaMinutesRange.lowerBound), tlQuotaMinutesRange.upperBound)
        row.field.stringValue = tlFormatHM(minutes: clamped)
        row.field.textColor = .labelColor
        quotasEdited()
    }

    @objc private func revertQuotas() {
        for key in tlDayKeys {
            quotaRows[key]?.field.stringValue = savedQuotaTexts[key] ?? ""
            quotaRows[key]?.field.textColor = .labelColor
        }
        show(.none)
        quotasEdited()
    }

    @objc private func saveQuotas() {
        var quotas: [String: Int] = [:]
        var invalid = false
        for key in tlDayKeys {
            guard let field = quotaRows[key]?.field else { continue }
            if let minutes = tlParseHM(field.stringValue), tlQuotaMinutesRange.contains(minutes) {
                quotas[key] = minutes
                field.textColor = .labelColor
            } else {
                field.textColor = .systemRed
                invalid = true
            }
        }
        guard !invalid, tlQuotasAreValid(quotas) else {
            show(.error(tlStrings.dashQuotasInvalid))
            return
        }
        let todayAllowed = (quotas[tlWeekdayKey()] ?? 0) * 60 + (status?.extensionSeconds ?? 0)
        askCode(title: tlStrings.dashSaveQuotasTitle,
                warning: wouldLockNow(allowedSeconds: todayAllowed) ? tlStrings.dashLockWarning : nil) { [weak self] code in
            self?.send(TLRequest(cmd: "verify", role: "menu", code: code,
                                 action: "set-quotas", quotas: quotas)) { _ in
                // Les champs redeviennent la référence : le prochain état du Gardien les réécrit.
                for key in tlDayKeys {
                    self?.savedQuotaTexts[key] = self?.quotaRows[key]?.field.stringValue
                }
                return .success(tlStrings.dashQuotasSaved)
            }
        }
    }

    /// Demande le code parent pour une validation. Le code n'est transmis qu'à `then`, jamais gardé.
    private func askCode(title: String, warning: String?, then: @escaping (String) -> Void) {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = [warning, tlStrings.dashAskCode]
            .compactMap { $0 }.joined(separator: "\n\n")
        alert.addButton(withTitle: tlStrings.dashValidate)
        alert.addButton(withTitle: tlStrings.cancel).keyEquivalent = "\u{1b}"
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 230, height: 24))
        field.placeholderString = tlStrings.parentCode
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { response in
            let code = field.stringValue
            field.stringValue = ""
            guard response == .alertFirstButtonReturn, !code.isEmpty else { return }
            then(code)
        }
    }

    /// Envoie une demande au Gardien ; `success` rend le message à afficher si elle est acceptée.
    private func send(_ request: TLRequest, success: @escaping (TLStatusPayload) -> Feedback) {
        busy = true
        setControlsEnabled(false)
        show(.pending(tlStrings.dashSending))
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let response = tlSendRequest(request)
            DispatchQueue.main.async {
                guard let self else { return }
                self.busy = false
                if let response, response.ok, let newStatus = response.status {
                    self.show(success(newStatus))
                    self.onStatusChanged?(newStatus)
                } else {
                    self.show(.error(tlStrings.guardianFailure(response)))
                    self.refresh()
                }
            }
        }
    }
}
