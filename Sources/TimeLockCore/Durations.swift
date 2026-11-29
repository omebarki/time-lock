import Foundation

/// Jours de la semaine, dans l'ordre d'affichage (clés de `TLConfig.quotaMinutes`).
public let tlDayKeys = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

public let tlDayNamesFR = ["mon": "lundi", "tue": "mardi", "wed": "mercredi", "thu": "jeudi",
                           "fri": "vendredi", "sat": "samedi", "sun": "dimanche"]

/// Bornes d'un quota journalier, en minutes (0:00 = jour interdit, 24:00 = illimité de fait).
public let tlQuotaMinutesRange = 0...(24 * 60)
/// Bornes d'une rallonge, en minutes.
public let tlExtensionMinutesRange = 1...(24 * 60)

/// Lit une durée au format strict `h:mm` (ex. "1:30", "0:05", "24:00") et la rend en minutes.
/// nil si le format n'est pas respecté ; les bornes métier sont à vérifier par l'appelant.
public func tlParseHM(_ text: String) -> Int? {
    let parts = text.trimmingCharacters(in: .whitespaces)
        .split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2 else { return nil }
    let (h, m) = (parts[0], parts[1])
    let isDigits: (Substring) -> Bool = { !$0.isEmpty && $0.allSatisfy { ("0"..."9").contains($0) } }
    guard (1...2).contains(h.count), m.count == 2, isDigits(h), isDigits(m),
          let hours = Int(h), let minutes = Int(m), minutes < 60 else { return nil }
    return hours * 60 + minutes
}

/// Écrit une durée en minutes au format `h:mm`.
public func tlFormatHM(minutes: Int) -> String {
    let m = max(0, minutes)
    return "\(m / 60):" + String(format: "%02d", m % 60)
}

/// Un jeu de quotas est valide s'il couvre exactement les 7 jours, chacun dans les bornes.
public func tlQuotasAreValid(_ quotas: [String: Int]) -> Bool {
    Set(quotas.keys) == Set(tlDayKeys) && quotas.values.allSatisfy { tlQuotaMinutesRange.contains($0) }
}
