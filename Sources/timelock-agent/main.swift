import AppKit

let app = NSApplication.shared
let delegate = AgentDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
