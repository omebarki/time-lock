import Foundation

/// Les langues de TimeLock : Bouclier, Tableau de bord, Assistant d'installation et
/// `timelockctl`. Les journaux du Gardien restent en français.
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

    /// La langue de `timelockctl` : celle du compte qui tape la commande. Sous `sudo` le
    /// processus est root, dont les réglages de langue ne sont pas ceux du parent : la liste
    /// lue est alors celle du compte d'origine (`SUDO_USER`). Un `-AppleLanguages '(es)'`
    /// passé à la commande l'emporte, comme pour les interfaces graphiques.
    public static func forCommandLine(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> TLLanguage {
        let forced = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["AppleLanguages"]
        if forced == nil, geteuid() == 0, let account = environment["SUDO_USER"],
           let home = getpwnam(account)?.pointee.pw_dir,
           let languages = tlPreferredLanguages(inHome: URL(fileURLWithPath: String(cString: home))) {
            return preferred(among: languages)
        }
        return current
    }

    public var strings: TLStrings {
        switch self {
        case .french: return TLFrenchStrings()
        case .english: return TLEnglishStrings()
        case .spanish: return TLSpanishStrings()
        }
    }

    /// Les textes de `timelockctl` dans cette langue.
    public var commandLineStrings: TLCommandLineStrings {
        switch self {
        case .french: return TLFrenchCommandLine()
        case .english: return TLEnglishCommandLine()
        case .spanish: return TLSpanishCommandLine()
        }
    }
}

/// La liste de langues d'un compte, telle que Réglages Système l'écrit dans son dossier
/// personnel. nil si elle n'y est pas (compte sans réglage de langue, dossier illisible).
func tlPreferredLanguages(inHome home: URL) -> [String]? {
    let file = home.appendingPathComponent("Library/Preferences/.GlobalPreferences.plist")
    guard let data = try? Data(contentsOf: file),
          let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
          let languages = plist["AppleLanguages"] as? [String], !languages.isEmpty else { return nil }
    return languages
}

/// Les textes de l'interface dans la langue de la session en cours.
public let tlStrings: TLStrings = TLLanguage.current.strings
