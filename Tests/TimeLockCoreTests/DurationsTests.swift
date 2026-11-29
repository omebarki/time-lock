import XCTest
@testable import TimeLockCore

final class DurationsTests: XCTestCase {
    func testParseAcceptsStrictHM() {
        XCTAssertEqual(tlParseHM("0:00"), 0)
        XCTAssertEqual(tlParseHM("0:05"), 5)
        XCTAssertEqual(tlParseHM("1:30"), 90)
        XCTAssertEqual(tlParseHM("01:30"), 90)
        XCTAssertEqual(tlParseHM("24:00"), 1440)
        XCTAssertEqual(tlParseHM("  2:00 "), 120)
    }

    func testParseRejectsEverythingElse() {
        for bad in ["", "90", "1h30", "1:3", "1:300", "1:60", ":30", "1:", "1:30:00",
                    "-1:30", "1:-5", "a:bc", "1 :30", "100:00", "1.30", "+1:30"] {
            XCTAssertNil(tlParseHM(bad), "« \(bad) » aurait dû être refusé")
        }
    }

    func testParseLeavesBusinessBoundsToCaller() {
        // 24:01 est bien formé ; c'est la borne du quota qui le refuse.
        XCTAssertEqual(tlParseHM("24:01"), 1441)
        XCTAssertFalse(tlQuotaMinutesRange.contains(1441))
        XCTAssertFalse(tlExtensionMinutesRange.contains(0))
        XCTAssertTrue(tlExtensionMinutesRange.contains(1440))
    }

    func testFormat() {
        XCTAssertEqual(tlFormatHM(minutes: 0), "0:00")
        XCTAssertEqual(tlFormatHM(minutes: 5), "0:05")
        XCTAssertEqual(tlFormatHM(minutes: 90), "1:30")
        XCTAssertEqual(tlFormatHM(minutes: 1440), "24:00")
        XCTAssertEqual(tlFormatHM(minutes: -10), "0:00")
    }

    func testFormatThenParseRoundTrips() {
        for minutes in [0, 1, 59, 60, 61, 125, 719, 1439, 1440] {
            XCTAssertEqual(tlParseHM(tlFormatHM(minutes: minutes)), minutes)
        }
    }

    func testQuotasValidity() {
        let good = TLConfig.defaultQuotas()
        XCTAssertTrue(tlQuotasAreValid(good))

        var withForbiddenDay = good
        withForbiddenDay["wed"] = 0
        XCTAssertTrue(tlQuotasAreValid(withForbiddenDay))

        var withFullDay = good
        withFullDay["sat"] = 1440
        XCTAssertTrue(tlQuotasAreValid(withFullDay))

        var missingDay = good
        missingDay["sun"] = nil
        XCTAssertFalse(tlQuotasAreValid(missingDay))

        var extraKey = good
        extraKey["holiday"] = 60
        XCTAssertFalse(tlQuotasAreValid(extraKey))

        var tooLong = good
        tooLong["mon"] = 1441
        XCTAssertFalse(tlQuotasAreValid(tooLong))

        var negative = good
        negative["tue"] = -1
        XCTAssertFalse(tlQuotasAreValid(negative))

        XCTAssertFalse(tlQuotasAreValid([:]))
    }

    func testRequestAndStatusCarryQuotasOverTheWire() throws {
        let request = TLRequest(cmd: "verify", role: "menu", code: "1234",
                                action: "set-quotas", quotas: TLConfig.defaultQuotas())
        let decoded = try JSONDecoder().decode(TLRequest.self, from: JSONEncoder().encode(request))
        XCTAssertEqual(decoded.quotas, TLConfig.defaultQuotas())

        // Un Gardien d'une version antérieure n'envoie pas les quotas de la semaine.
        let legacy = Data("""
        {"childUser":"lea","blocked":false,"remainingSeconds":60,"usedSeconds":0,"quotaSeconds":60,
         "extensionSeconds":0,"unlockedForDay":false,"bypassSuspected":false,"warnAtRemainingMinutes":[10,5]}
        """.utf8)
        XCTAssertNil(try JSONDecoder().decode(TLStatusPayload.self, from: legacy).weeklyQuotaMinutes)
    }
}
