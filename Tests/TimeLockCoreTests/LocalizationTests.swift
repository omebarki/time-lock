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
        // timelockctl et les interfaces d'une version antérieure lisent `error` : il ne bouge pas.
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
