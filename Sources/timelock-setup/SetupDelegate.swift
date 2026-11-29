import AppKit
import TimeLockCore

/// La fenêtre de l'Assistant d'installation : une liste déroulante des comptes du Mac
/// pour choisir l'enfant surveillé, et la double saisie du code parent.
final class SetupDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private enum Layout {
        static let margin: CGFloat = 24
        static let contentWidth: CGFloat = 420
    }

    private let weekdayMinutes: Int
    private let weekendMinutes: Int
    private let accounts = tlLocalUserAccounts()
    private let currentUser = NSUserName()

    private var window: NSWindow?
    private var form: NSGridView?
    private let accountPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let adminWarning = NSTextField(wrappingLabelWithString: "")
    private let codeField = NSSecureTextField(frame: .zero)
    private let confirmField = NSSecureTextField(frame: .zero)
    private let errorLabel = NSTextField(wrappingLabelWithString: " ")
    private let laterButton = NSButton(title: "Plus tard", target: nil, action: nil)
    private let configureButton = NSButton(title: "Configurer", target: nil, action: nil)

    /// L'index de la ligne du formulaire qui porte l'avertissement « compte administrateur ».
    private static let adminWarningRow = 1

    init(weekdayMinutes: Int, weekendMinutes: Int) {
        self.weekdayMinutes = weekdayMinutes
        self.weekendMinutes = weekendMinutes
    }

    private var selectedAccount: TLAccount? {
        guard let name = accountPopup.selectedItem?.representedObject as? String else { return nil }
        return accounts.first { $0.name == name }
    }

    // MARK: - Cycle de vie

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.keyboardMenu()
        let window = buildWindow()
        self.window = window
        accountChanged()
        window.center()
        // Au-dessus de la fenêtre de l'installeur, qui attend la fin de l'assistant.
        window.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(selectedAccount == nil ? accountPopup : codeField)
    }

    func windowWillClose(_ notification: Notification) {
        exit(1) // fermer la fenêtre, c'est reporter la configuration
    }

    // MARK: - Construction

    private func buildWindow() -> NSWindow {
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 26, weight: .medium)
        icon.contentTintColor = .controlAccentColor

        let title = NSTextField(labelWithString: "Configurer TimeLock")
        title.font = .systemFont(ofSize: 20, weight: .semibold)
        let head = NSStackView(views: [icon, title])
        head.orientation = .horizontal
        head.spacing = 10

        let intro = NSTextField(wrappingLabelWithString:
            "Choisissez le compte de l'enfant dont le temps d'écran sera limité, puis le code "
            + "parent : lui seul lèvera un verrouillage, accordera une rallonge ou modifiera "
            + "les quotas.")
        intro.textColor = .secondaryLabelColor

        let quotaNote = NSTextField(wrappingLabelWithString:
            "Quotas journaliers de départ : \(tlFormatHM(minutes: weekdayMinutes)) en semaine, "
            + "\(tlFormatHM(minutes: weekendMinutes)) le week-end. Ils se règlent ensuite depuis "
            + "le Tableau de bord (le sablier de la barre de menus).")
        quotaNote.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        quotaNote.textColor = .secondaryLabelColor

        errorLabel.textColor = .systemRed
        errorLabel.setAccessibilityLabel("Erreur de saisie")

        laterButton.target = self
        laterButton.action = #selector(postpone)
        laterButton.keyEquivalent = "\u{1b}"
        configureButton.target = self
        configureButton.action = #selector(configure)
        configureButton.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttons = NSStackView(views: [spacer, laterButton, configureButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let form = buildForm()
        let stack = NSStackView(views: [head, intro, form, quotaNote, errorLabel, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.setCustomSpacing(8, after: head)
        stack.setCustomSpacing(18, after: intro)
        stack.setCustomSpacing(18, after: form)
        stack.setCustomSpacing(8, after: quotaNote)
        stack.setCustomSpacing(8, after: errorLabel)
        stack.edgeInsets = NSEdgeInsets(top: 8, left: Layout.margin, bottom: 20, right: Layout.margin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        for view in [intro, quotaNote, errorLabel, buttons] {
            view.widthAnchor.constraint(equalToConstant: Layout.contentWidth).isActive = true
        }

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.widthAnchor.constraint(equalToConstant: Layout.contentWidth + 2 * Layout.margin),
        ])

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 468, height: 400),
                              styleMask: [.titled, .closable],
                              backing: .buffered,
                              defer: false)
        window.title = "TimeLock — installation"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = content
        window.setContentSize(content.fittingSize)
        return window
    }

    /// Le formulaire : la liste déroulante des comptes, puis le code parent et sa confirmation.
    private func buildForm() -> NSGridView {
        if tlSuggestedChildIndex(in: accounts, currentUser: currentUser) == nil {
            // Aucun compte ne s'impose : au parent de choisir explicitement.
            accountPopup.menu?.addItem(NSMenuItem(title: "Choisir un compte…", action: nil, keyEquivalent: ""))
        }
        for account in accounts {
            let item = NSMenuItem(title: account.label(currentUser: currentUser), action: nil, keyEquivalent: "")
            item.representedObject = account.name
            accountPopup.menu?.addItem(item)
        }
        if let suggested = tlSuggestedChildIndex(in: accounts, currentUser: currentUser) {
            accountPopup.selectItem(at: suggested)
        }
        accountPopup.target = self
        accountPopup.action = #selector(accountChanged)
        accountPopup.setAccessibilityLabel("Compte de l'enfant surveillé")

        adminWarning.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        adminWarning.textColor = .systemOrange

        codeField.placeholderString = "\(tlParentCodeMinLength) caractères minimum"
        codeField.setAccessibilityLabel("Code parent")
        confirmField.setAccessibilityLabel("Confirmation du code parent")

        let label: (String) -> NSTextField = { NSTextField(labelWithString: $0) }
        let grid = NSGridView(views: [
            [label("Enfant surveillé :"), accountPopup],
            [NSGridCell.emptyContentView, adminWarning],
            [label("Code parent :"), codeField],
            [label("Confirmation :"), confirmField],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.rowSpacing = 10
        grid.columnSpacing = 8
        grid.row(at: Self.adminWarningRow).isHidden = true
        // La colonne des champs prend toute la largeur restante.
        grid.widthAnchor.constraint(equalToConstant: Layout.contentWidth).isActive = true
        grid.column(at: 1).xPlacement = .fill
        for control in [accountPopup, adminWarning, codeField, confirmField] {
            control.setContentHuggingPriority(.defaultLow, for: .horizontal)
            control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        self.form = grid
        return grid
    }

    /// Une app sans barre de menus n'a aucun raccourci clavier : ce menu, jamais affiché,
    /// rend ⌘V (coller le code parent), ⌘A et ⌘W à la fenêtre.
    private static func keyboardMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Fermer", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        menu.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let root = NSMenu()
        let item = NSMenuItem()
        item.submenu = menu
        root.addItem(item)
        return root
    }

    // MARK: - Actions

    @objc private func accountChanged() {
        let isAdmin = selectedAccount?.isAdmin ?? false
        if let account = selectedAccount, isAdmin {
            adminWarning.stringValue = "⚠️ « \(account.name) » est administrateur : il pourra "
                + "désinstaller TimeLock. Rétrogradez-le en compte standard (Réglages Système > "
                + "Utilisateurs et groupes)."
        }
        form?.row(at: Self.adminWarningRow).isHidden = !isAdmin
        errorLabel.stringValue = " "
        resizeToFit()
    }

    @objc private func postpone() {
        exit(1)
    }

    @objc private func configure() {
        guard let account = selectedAccount else {
            return show(error: "Choisissez le compte de l'enfant surveillé.", focus: accountPopup)
        }
        let code = codeField.stringValue
        if let problem = tlParentCodeProblem(code, confirmation: confirmField.stringValue) {
            let tooShort = code.count < tlParentCodeMinLength
            return show(error: "Code parent : \(problem).", focus: tooShort ? codeField : confirmField)
        }
        guard account.isAdmin, let window else {
            finish(account: account, code: code)
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "« \(account.name) » est administrateur"
        alert.informativeText = "Un compte administrateur peut désinstaller TimeLock : le "
            + "verrouillage ne tiendra pas. Mieux vaut d'abord le rétrograder en compte standard."
        alert.addButton(withTitle: "Annuler")
        alert.addButton(withTitle: "Configurer quand même")
        alert.beginSheetModal(for: window) { [weak self] response in
            if response == .alertSecondButtonReturn {
                self?.finish(account: account, code: code)
            }
        }
    }

    private func show(error: String, focus: NSView) {
        errorLabel.stringValue = error
        resizeToFit()
        window?.makeFirstResponder(focus)
    }

    /// La hauteur suit le contenu (avertissement affiché ou non), le haut de la fenêtre restant en place.
    private func resizeToFit() {
        guard let window, let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let top = window.frame.maxY
        window.setContentSize(content.fittingSize)
        window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
    }

    /// Rend le résultat à `timelockctl` : une ligne de JSON sur la sortie standard.
    private func finish(account: TLAccount, code: String) -> Never {
        let result = TLSetupResult(childUsername: account.name, code: code)
        guard var data = try? JSONEncoder().encode(result) else { exit(2) }
        data.append(0x0A)
        FileHandle.standardOutput.write(data)
        exit(0)
    }
}
