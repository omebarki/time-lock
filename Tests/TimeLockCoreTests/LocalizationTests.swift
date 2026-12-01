import XCTest
@testable import TimeLockCore

final class LocalizationTests: XCTestCase {
    private let french = TLLanguage.french.strings
    private let english = TLLanguage.english.strings
    private let spanish = TLLanguage.spanish.strings

    // MARK: Choix de la langue

    func testPreferredLanguageIgnoresRegionAndCase() {
        XCTAssertEqual(TLLanguage.preferred(among: ["fr-FR"]), .french)
        XCTAssertEqual(TLLanguage.preferred(among: ["es-MX", "en-US"]), .spanish)
        XCTAssertEqual(TLLanguage.preferred(among: ["en_GB"]), .english)
        XCTAssertEqual(TLLanguage.preferred(among: ["ES"]), .spanish)
        XCTAssertEqual(TLLanguage.preferred(among: ["es-419"]), .spanish)
    }

    func testPreferredLanguageSkipsUnknownOnes() {
        // Session en allemand, français en second : le français, pas la langue de repli.
        XCTAssertEqual(TLLanguage.preferred(among: ["de-DE", "fr-CA", "en"]), .french)
    }

    func testPreferredLanguageFallsBackToEnglish() {
        XCTAssertEqual(TLLanguage.preferred(among: ["de-DE", "ja"]), .english)
        XCTAssertEqual(TLLanguage.preferred(among: []), .english)
        // « fra » ou « english » ne sont pas des codes de langue.
        XCTAssertEqual(TLLanguage.preferred(among: ["fra", "english"]), .english)
    }

    func testEachLanguageHasItsOwnStrings() {
        XCTAssertEqual(TLLanguage.allCases.count, 3)
        XCTAssertEqual(Set(TLLanguage.allCases.map { $0.strings.shieldUnlockButton }),
                       ["Déverrouiller", "Unlock", "Desbloquear"])
    }

    // MARK: Jours

    func testEveryLanguageNamesTheSevenDays() {
        for language in TLLanguage.allCases {
            let strings = language.strings
            XCTAssertEqual(Set(strings.dayNames.keys), Set(tlDayKeys), "\(language)")
            XCTAssertEqual(Set(tlDayKeys.map(strings.dayName)).count, 7, "\(language)")
        }
    }

    func testDayLabelIsCapitalizedDayNameIsNot() {
        XCTAssertEqual(french.dayName("wed"), "mercredi")
        XCTAssertEqual(french.dayLabel("wed"), "Mercredi")
        XCTAssertEqual(spanish.dayName("sat"), "sábado")
        XCTAssertEqual(spanish.dayLabel("sat"), "Sábado")
        XCTAssertEqual(spanish.dayLabel("wed"), "Miércoles")
        XCTAssertEqual(english.dayName("wed"), "Wednesday")
        XCTAssertEqual(english.dayLabel("wed"), "Wednesday")
        // Une clé inconnue s'affiche telle quelle plutôt que de disparaître.
        XCTAssertEqual(french.dayName("holiday"), "holiday")
    }

    // MARK: Textes à trous

    func testValuesLandInTheSentences() {
        for language in TLLanguage.allCases {
            let strings = language.strings
            XCTAssertTrue(strings.bannerRemaining(minutes: 7).contains("7 min"), "\(language)")
            XCTAssertTrue(strings.menuTooltipRemaining(child: "leo", hm: "1:30").contains("leo"), "\(language)")
            XCTAssertTrue(strings.menuTooltipRemaining(child: "leo", hm: "1:30").contains("1:30"), "\(language)")
            XCTAssertTrue(strings.menuTooltipUnlocked(child: "leo").contains("leo"), "\(language)")
            XCTAssertTrue(strings.dashAllowed(hm: "2:30", extensionHM: "0:30").contains("2:30"), "\(language)")
            XCTAssertTrue(strings.dashAllowed(hm: "2:30", extensionHM: "0:30").contains("0:30"), "\(language)")
            XCTAssertTrue(strings.dashGaugeValue(usedHM: "0:10", allowedHM: "2:00").hasPrefix("0:10"), "\(language)")
            XCTAssertTrue(strings.dashQuotaStepperAccessibility(day: "X", stepMinutes: 15).contains("15"), "\(language)")
            XCTAssertTrue(strings.setupQuotaNote(weekdayHM: "2:00", weekendHM: "3:00").contains("2:00"), "\(language)")
            XCTAssertTrue(strings.setupQuotaNote(weekdayHM: "2:00", weekendHM: "3:00").contains("3:00"), "\(language)")
            XCTAssertTrue(strings.setupAdminWarning(account: "leo").contains("leo"), "\(language)")
            XCTAssertTrue(strings.parentCodeProblem(.tooShort).contains("\(tlParentCodeMinLength)"), "\(language)")
            XCTAssertTrue(strings.dashRemainingCaption(day: strings.dayName("mon"))
                .hasSuffix(strings.dayName("mon")), "\(language)")
        }
    }

    func testShieldSpeaksOfHoursForSixtyMinutes() {
        XCTAssertEqual(french.shieldExtend(minutes: 15), "Rallonge de 15 min")
        XCTAssertEqual(french.shieldExtend(minutes: 60), "Rallonge d'1 heure")
        XCTAssertEqual(english.shieldExtend(minutes: 60), "1 hour of extra time")
        XCTAssertEqual(spanish.shieldExtend(minutes: 30), "Tiempo extra de 30 min")
    }

    func testEveryLockReasonHasItsOwnMessage() {
        let reasons = ["quota", "curfew", "bypass", "locked", "inattendu"]
        for language in TLLanguage.allCases {
            let strings = language.strings
            XCTAssertEqual(Set(reasons.map { strings.shieldMessage(reason: $0) }).count, 5, "\(language)")
            XCTAssertEqual(Set(reasons.map { strings.dashLockReason($0) }).count, 5, "\(language)")
            XCTAssertEqual(strings.dashLockReason(nil), strings.dashLockReason("inattendu"), "\(language)")
        }
    }

    // MARK: Refus du Gardien

    func testFailureCarriesTheCodeAndTheFrenchText() throws {
        // Les timelockctl et interfaces d'une version antérieure lisent `error` : il ne bouge pas.
        XCTAssertEqual(TLResponse.failure(.wrongCode).error, "Code incorrect")
        XCTAssertEqual(TLResponse.failure(.notConfigured).error, "non configuré")
        XCTAssertEqual(TLResponse.failure(.invalidQuotas).error, "Quotas invalides")
        XCTAssertEqual(TLResponse.failure(.tooManyAttempts, retryAfterSeconds: 42).error,
                       "Trop d'essais — réessayez dans 42 s")

        let sent = TLResponse.failure(.tooManyAttempts, retryAfterSeconds: 42)
        let received = try JSONDecoder().decode(TLResponse.self, from: JSONEncoder().encode(sent))
        XCTAssertFalse(received.ok)
        XCTAssertEqual(received.errorCode, "too-many-attempts")
        XCTAssertEqual(received.retryAfterSeconds, 42)
    }

    func testGuardianFailureSpeaksTheInterfaceLanguage() {
        let lockedOut = TLResponse.failure(.tooManyAttempts, retryAfterSeconds: 42)
        XCTAssertEqual(french.guardianFailure(lockedOut), "Trop d'essais — réessayez dans 42 s")
        XCTAssertEqual(english.guardianFailure(lockedOut), "Too many attempts — try again in 42 s")
        XCTAssertEqual(spanish.guardianFailure(lockedOut), "Demasiados intentos — inténtalo de nuevo en 42 s")
        XCTAssertEqual(english.guardianFailure(.failure(.wrongCode)), "Incorrect code")
        XCTAssertEqual(spanish.guardianFailure(.failure(.wrongCode)), "Código incorrecto")
    }

    func testGuardianFailureWithoutAResponse() {
        XCTAssertEqual(french.guardianFailure(nil), "Le Gardien ne répond pas")
        XCTAssertEqual(english.guardianFailure(nil), english.guardianUnreachable)
        // Une réponse sans motif (ok mais sans état) ne dit rien de mieux.
        XCTAssertEqual(spanish.guardianFailure(TLResponse(ok: true)), spanish.guardianUnreachable)
    }

    func testGuardianFailureFallsBackToTheRawText() throws {
        // Un Gardien d'une version antérieure n'envoie que le texte français.
        let legacy = try JSONDecoder().decode(TLResponse.self,
                                              from: Data(#"{"ok":false,"error":"Code incorrect"}"#.utf8))
        XCTAssertNil(legacy.errorCode)
        XCTAssertEqual(english.guardianFailure(legacy), "Code incorrect")
        // Un Gardien plus récent peut connaître un motif que cette interface ignore.
        let newer = TLResponse(ok: false, error: "Trop tôt", errorCode: "too-early")
        XCTAssertEqual(english.guardianFailure(newer), "Trop tôt")
    }

    func testEveryErrorCodeIsTranslated() {
        for language in TLLanguage.allCases {
            let texts = TLErrorCode.allCases.map { language.strings.guardianError($0, retryAfterSeconds: 9) }
            XCTAssertEqual(Set(texts).count, TLErrorCode.allCases.count, "\(language)")
            XCTAssertFalse(texts.contains(""), "\(language)")
        }
    }

    // MARK: Ligne de commande

    /// Ce qui se tape est le même dans toutes les langues : seul ce qui se lit est traduit.
    func testHelpNamesTheSameCommandLineInEveryLanguage() throws {
        let commands = ["init", "init", "set-quota", "set-curfew", "set-code",
                        "extend", "cancel-extend", "unlock-today", "lock-now", "status"]
        let option = try NSRegularExpression(pattern: "--[a-z]+")
        for language in TLLanguage.allCases {
            let help = language.commandLineStrings.help
            let typed = help.components(separatedBy: "\n").compactMap { line -> String? in
                // Les lignes de commande sont en retrait ; le titre, lui, commence la ligne.
                let words = line.split(separator: " ").map(String.init)
                guard line.hasPrefix("  "), let name = words.firstIndex(of: "timelockctl"),
                      name <= 1, name + 1 < words.count else { return nil }
                return words[name + 1]
            }
            XCTAssertEqual(typed, commands, "\(language)")

            let options = option.matches(in: help, range: NSRange(help.startIndex..., in: help))
                .map { String(help[Range($0.range, in: help)!]) }
            XCTAssertEqual(Set(options), ["--child", "--weekdays", "--weekend", "--assistant"], "\(language)")
            XCTAssertTrue(help.contains("<mon…sun|weekdays|weekend|all>"), "\(language)")
            XCTAssertTrue(help.contains("<HH:MM> <HH:MM> | off"), "\(language)")
            XCTAssertTrue(help.contains("mon tue wed thu fri sat sun"), "\(language)")
        }
    }

    func testEachLanguageHasItsOwnHelp() {
        let helps = TLLanguage.allCases.map { $0.commandLineStrings.help }
        XCTAssertEqual(Set(helps).count, TLLanguage.allCases.count)
        XCTAssertTrue(TLLanguage.french.commandLineStrings.help.contains("<durée>"))
        XCTAssertTrue(TLLanguage.english.commandLineStrings.help.contains("<duration>"))
        XCTAssertTrue(TLLanguage.spanish.commandLineStrings.help.contains("<duración>"))
    }

    func testUsageLinesKeepTheCommandLine() {
        for language in TLLanguage.allCases {
            let cli = language.commandLineStrings
            XCTAssertTrue(cli.usageSetQuota.contains("set-quota <mon…sun|weekdays|weekend|all> <"), "\(language)")
            XCTAssertTrue(cli.usageSetCurfew.contains("set-curfew <HH:MM"), "\(language)")
            XCTAssertTrue(cli.usageSetCurfew.hasSuffix("| off"), "\(language)")
            XCTAssertTrue(cli.usageExtend.contains("extend 30"), "\(language)")
            XCTAssertTrue(cli.setupPostponed.hasSuffix("sudo timelockctl init --assistant"), "\(language)")
            XCTAssertTrue(cli.configMissing.contains("sudo timelockctl init --child <"), "\(language)")
            XCTAssertTrue(cli.lockedNow.contains("unlock-today"), "\(language)")
        }
    }

    func testCommandLineErrorsCarryTheirPrefix() {
        XCTAssertEqual(TLLanguage.french.commandLineStrings.error("choix invalide"), "Erreur : choix invalide")
        XCTAssertEqual(TLLanguage.english.commandLineStrings.error("invalid choice"), "Error: invalid choice")
        XCTAssertEqual(TLLanguage.spanish.commandLineStrings.error("opción no válida"), "Error: opción no válida")
    }

    func testCommandLineValuesLandInTheSentences() {
        for language in TLLanguage.allCases {
            let cli = language.commandLineStrings
            XCTAssertTrue(cli.unknownCommand("frobnicate").hasSuffix("frobnicate"), "\(language)")
            XCTAssertTrue(cli.unknownOption("--zzz").hasSuffix("--zzz"), "\(language)")
            XCTAssertTrue(cli.invalidDuration(option: "--weekdays").contains("--weekdays"), "\(language)")
            XCTAssertTrue(cli.accountMissing("leo").contains("leo"), "\(language)")
            XCTAssertTrue(cli.unknownDay("lun").contains("lun (mon tue wed thu fri sat sun)"), "\(language)")
            XCTAssertTrue(cli.quotaSet(target: "weekdays", duration: "1 h 30").contains("weekdays"), "\(language)")
            XCTAssertTrue(cli.quotaSet(target: "weekdays", duration: "1 h 30").hasSuffix("1 h 30"), "\(language)")
            XCTAssertTrue(cli.curfewSet(from: "07:30", to: "20:30").contains("07:30"), "\(language)")
            XCTAssertTrue(cli.curfewSet(from: "07:30", to: "20:30").contains("20:30"), "\(language)")
            XCTAssertTrue(cli.assistantNotFound(path: "/x/timelock-setup").contains("/x/timelock-setup"), "\(language)")
            XCTAssertTrue(cli.assistantStopped(status: 7).contains("7"), "\(language)")
            XCTAssertTrue(cli.configWriteFailed(detail: "disque plein").hasSuffix("disque plein"), "\(language)")

            let configured = cli.initDone(child: "leo", weekdayMinutes: 120, weekendMinutes: 180)
            XCTAssertEqual(configured.components(separatedBy: "\n").count, 2, "\(language)")
            for value in ["leo", "120 min", "180 min", "set-quota / set-curfew", "timelockctl status"] {
                XCTAssertTrue(configured.contains(value), "\(language) \(value)")
            }

            let warning = cli.adminWarning(account: "leo")
            XCTAssertEqual(warning.components(separatedBy: "\n").count, 2, "\(language)")
            XCTAssertTrue(warning.contains("leo"), "\(language)")
        }
    }

    func testContinuePromptShowsTheLetterThatAnswersYes() {
        for language in TLLanguage.allCases {
            let cli = language.commandLineStrings
            XCTAssertEqual(cli.yesAnswer, cli.yesAnswer.lowercased(), "\(language)")
            XCTAssertTrue(cli.promptContinueAnyway.contains("(\(cli.yesAnswer)/N)"), "\(language)")
        }
    }

    func testStatusLabelsLineUp() {
        for language in TLLanguage.allCases {
            let cli = language.commandLineStrings
            let widths = [cli.statusChildLabel, cli.statusTodayLabel, cli.statusStateLabel].map(\.count)
            XCTAssertEqual(Set(widths).count, 1, "\(language) \(widths)")
            XCTAssertTrue(cli.statusChildLabel.hasSuffix(": "), "\(language)")
        }
    }

    func testStatusSentences() {
        let french = TLLanguage.french.commandLineStrings
        XCTAssertEqual(french.statusToday(used: "45 min", quota: "2 h 00", extensions: nil),
                       "45 min utilisées / quota 2 h 00")
        XCTAssertEqual(french.statusToday(used: "45 min", quota: "2 h 00", extensions: "30 min"),
                       "45 min utilisées / quota 2 h 00 + rallonges 30 min")
        XCTAssertEqual(french.statusLocked(reason: "curfew"), "🔒 verrouillé (couvre-feu)")
        XCTAssertEqual(TLLanguage.english.commandLineStrings.statusFree(remaining: "1 h 15"), "✓ free — 1 h 15 left")
        XCTAssertEqual(TLLanguage.spanish.commandLineStrings.statusLocked(reason: "quota"),
                       "🔒 bloqueado (cuota agotada)")

        for language in TLLanguage.allCases {
            let cli = language.commandLineStrings
            let reasons = ["quota", "curfew", "bypass", "locked"].map { cli.statusLocked(reason: $0) }
            XCTAssertEqual(Set(reasons).count, 4, "\(language)")
            // Un motif que cette version ne connaît pas s'affiche tel quel plutôt que de disparaître.
            XCTAssertTrue(cli.statusLocked(reason: "holiday").contains("(holiday)"), "\(language)")
            XCTAssertTrue(cli.statusLocked(reason: nil).contains("(?)"), "\(language)")
            XCTAssertTrue(cli.statusToday(used: "A", quota: "B", extensions: "C").hasSuffix("C"), "\(language)")
            XCTAssertFalse(cli.statusToday(used: "A", quota: "B", extensions: nil).contains("+"), "\(language)")
        }
    }

    /// Sous sudo, la langue est lue dans le dossier personnel du compte qui a tapé la commande.
    func testAccountLanguagesAreReadFromItsHome() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("timelock-\(UUID().uuidString)")
        let preferences = home.appendingPathComponent("Library/Preferences")
        try FileManager.default.createDirectory(at: preferences, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let file = preferences.appendingPathComponent(".GlobalPreferences.plist")

        XCTAssertNil(tlPreferredLanguages(inHome: home)) // pas de fichier

        func write(_ plist: [String: Any]) throws {
            try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0).write(to: file)
        }
        try write(["AppleLanguages": ["es-MX", "en-US"], "AppleLocale": "es_MX"])
        XCTAssertEqual(tlPreferredLanguages(inHome: home), ["es-MX", "en-US"])
        XCTAssertEqual(TLLanguage.preferred(among: tlPreferredLanguages(inHome: home) ?? []), .spanish)

        try write(["AppleLocale": "fr_FR"]) // compte sans liste de langues
        XCTAssertNil(tlPreferredLanguages(inHome: home))
        try write(["AppleLanguages": [String]()])
        XCTAssertNil(tlPreferredLanguages(inHome: home))
    }

    // MARK: Installeur du paquet

    /// Les écrans de l'installeur macOS ne sont pas du Swift : `scripts/pkg/resources`.
    private let installerResources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("scripts/pkg/resources")

    func testInstallerSpeaksExactlyTheInterfaceLanguages() throws {
        let folders = try FileManager.default.contentsOfDirectory(atPath: installerResources.path)
            .filter { $0.hasSuffix(".lproj") }
        XCTAssertEqual(Set(folders), Set(TLLanguage.allCases.map { "\($0.rawValue).lproj" }))
    }

    func testInstallerPagesExistInEveryLanguage() throws {
        for language in TLLanguage.allCases {
            let folder = installerResources.appendingPathComponent("\(language.rawValue).lproj")
            for page in ["welcome", "conclusion"] {
                let html = try String(contentsOf: folder.appendingPathComponent("\(page).html"), encoding: .utf8)
                XCTAssertTrue(html.contains(#"<html lang="\#(language.rawValue)">"#), "\(language) \(page)")
            }
        }
    }

    func testInstallerConclusionNamesTheAssistantButton() throws {
        // L'écran de fin cite le bouton « Plus tard » de l'Assistant d'installation.
        for language in TLLanguage.allCases {
            let page = installerResources.appendingPathComponent("\(language.rawValue).lproj/conclusion.html")
            let html = try String(contentsOf: page, encoding: .utf8)
            XCTAssertTrue(html.contains(language.strings.setupLater), "\(language)")
        }
    }
}
