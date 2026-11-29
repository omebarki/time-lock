import AppKit

// timelock-menu — le Tableau de bord : icône de barre de menus + fenêtre, dans toute
// session graphique du Mac. Pure interface : tout passe par le Gardien, qui vérifie
// le code parent et revalide ce qu'il reçoit.

let app = NSApplication.shared
let delegate = MenuDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
