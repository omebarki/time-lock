import XCTest
@testable import TimeLockCore

final class SetupTests: XCTestCase {
    private let parent = TLAccount(name: "omar", fullName: "Omar M.", isAdmin: true)
    private let child = TLAccount(name: "leo", fullName: "Léo M.")
    private let sibling = TLAccount(name: "zoe", fullName: "zoe")
    private let french = TLLanguage.french.strings

    // MARK: Comptes

    func testLabelCarriesFullNameAdminAndYou() {
        XCTAssertEqual(parent.label(currentUser: "omar", strings: french), "omar  (Omar M., admin, vous)")
        XCTAssertEqual(child.label(currentUser: "omar", strings: french), "leo  (Léo M.)")
        // Un nom complet identique au nom de compte n'apporte rien.
        XCTAssertEqual(sibling.label(currentUser: "omar", strings: french), "zoe")
        XCTAssertEqual(parent.label(currentUser: "omar", strings: TLLanguage.english.strings),
                       "omar  (Omar M., admin, you)")
        XCTAssertEqual(parent.label(currentUser: "omar", strings: TLLanguage.spanish.strings),
                       "omar  (Omar M., admin, tú)")
    }

    func testSuggestedChildIsFirstStandardAccountOtherThanInstaller() {
        XCTAssertEqual(tlSuggestedChildIndex(in: [child, parent, sibling], currentUser: "omar"), 0)
        XCTAssertEqual(tlSuggestedChildIndex(in: [parent, child], currentUser: "omar"), 1)
        // Installé depuis la session de l'enfant : ce n'est pas lui qu'on propose d'office.
        XCTAssertEqual(tlSuggestedChildIndex(in: [child, parent, sibling], currentUser: "leo"), 2)
    }

    func testNoSuggestionWhenNoStandardAccount() {
        XCTAssertNil(tlSuggestedChildIndex(in: [parent], currentUser: "omar"))
        XCTAssertNil(tlSuggestedChildIndex(in: [parent, child], currentUser: "leo"))
        XCTAssertNil(tlSuggestedChildIndex(in: [], currentUser: "omar"))
    }

    // MARK: Code parent

    func testParentCodeProblem() {
        XCTAssertNil(tlParentCodeProblem("1234", confirmation: "1234"))
        XCTAssertEqual(tlParentCodeProblem("123", confirmation: "123"), .tooShort)
        XCTAssertEqual(tlParentCodeProblem("1234", confirmation: "1235"), .mismatch)
        // Trop court l'emporte : c'est le premier champ qu'il faut corriger.
        XCTAssertEqual(tlParentCodeProblem("123", confirmation: "1235"), .tooShort)
        XCTAssertEqual(french.parentCodeProblem(.tooShort), "4 caractères minimum")
        XCTAssertEqual(french.parentCodeProblem(.mismatch), "les deux saisies ne correspondent pas")
    }

    // MARK: Résultat de l'assistant

    func testResultHashesTheCodeWithAFreshSalt() {
        let first = TLSetupResult(childUsername: "leo", code: "1234")
        let second = TLSetupResult(childUsername: "leo", code: "1234")
        XCTAssertTrue(first.isWellFormed)
        XCTAssertEqual(tlHashCode("1234", saltHex: first.parentCodeSaltHex), first.parentCodeHashHex)
        XCTAssertNotEqual(first.parentCodeSaltHex, second.parentCodeSaltHex)
        XCTAssertFalse(String(data: try! JSONEncoder().encode(first), encoding: .utf8)!.contains("1234"))
    }

    func testResultSurvivesJSONRoundTrip() throws {
        let result = TLSetupResult(childUsername: "leo", code: "secret")
        let decoded = try JSONDecoder().decode(TLSetupResult.self, from: JSONEncoder().encode(result))
        XCTAssertEqual(decoded, result)
    }

    func testMalformedResultsAreRejected() {
        let good = TLSetupResult(childUsername: "leo", code: "1234")
        var bad = good
        bad.childUsername = ""
        XCTAssertFalse(bad.isWellFormed)
        bad = good
        bad.parentCodeSaltHex = ""
        XCTAssertFalse(bad.isWellFormed, "un sel vide rendrait le code devinable")
        bad = good
        bad.parentCodeHashHex = String(good.parentCodeHashHex.dropLast())
        XCTAssertFalse(bad.isWellFormed)
        bad = good
        bad.parentCodeHashHex = String(repeating: "z", count: 64)
        XCTAssertFalse(bad.isWellFormed)
    }
}
