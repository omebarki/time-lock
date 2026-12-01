import Foundation

/// Les langues des interfaces graphiques : Bouclier, Tableau de bord, Assistant d'installation.
/// `timelockctl` et les journaux du Gardien restent en français.
public enum TLLanguage: String, CaseIterable {
    case french = "fr"
    case english = "en"
    case spanish = "es"

    /// La langue d'une session réglée sur une langue que TimeLock ne parle pas.
    public static let fallback = TLLanguage.english

    /// La première langue connue d'une liste de préférences, dans l'ordre de celle-ci.
    /// Les identifiants sont ceux de macOS (« es-MX », « fr_CA », « en ») ; la région est ignorée.
    public static func preferred(among identifiers: [String]) -> TLLanguage {
        for identifier in identifiers {
            let code = identifier.lowercased().split { $0 == "-" || $0 == "_" }.first.map(String.init)
            if let language = code.flatMap(TLLanguage.init(rawValue:)) { return language }
        }
        return fallback
    }

    /// La langue de la session en cours : l'ordre de Réglages Système > Général > Langue et
    /// région du compte qui affiche l'interface (l'enfant surveillé et le parent peuvent donc
    /// ne pas lire TimeLock dans la même langue). Pour essayer une langue sans toucher aux
    /// réglages : `timelock-menu -AppleLanguages '(es)'`.
    public static let current = preferred(among: Locale.preferredLanguages)

    public var strings: TLStrings {
        switch self {
        case .french: return TLFrenchStrings()
        case .english: return TLEnglishStrings()
        case .spanish: return TLSpanishStrings()
        }
    }
}

/// Les textes de l'interface dans la langue de la session en cours.
public let tlStrings: TLStrings = TLLanguage.current.strings
