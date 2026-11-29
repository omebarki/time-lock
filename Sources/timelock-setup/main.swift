import AppKit

// timelock-setup — l'Assistant d'installation : la fenêtre où le parent choisit l'enfant
// surveillé dans la liste des comptes du Mac et fixe le code parent. Lancé par
// `timelockctl init --assistant` (lui-même lancé par le paquet d'installation) dans la
// session graphique ouverte, sans privilège : il n'écrit rien, il rend son résultat en
// JSON sur la sortie standard, et timelockctl le revalide avant d'écrire la configuration.
//
// Usage : timelock-setup [minutes en semaine] [minutes le week-end]   (pour l'affichage)
// Sortie : 0 = résultat rendu ; 1 = reporté par le parent.

let quotas = CommandLine.arguments.dropFirst().compactMap { Int($0) }

let app = NSApplication.shared
let delegate = SetupDelegate(weekdayMinutes: quotas.count == 2 ? quotas[0] : 120,
                             weekendMinutes: quotas.count == 2 ? quotas[1] : 180)
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
