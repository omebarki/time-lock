import Foundation
import SystemConfiguration
import IOKit

/// Nom de l'utilisateur actuellement sur la console (nil = fenêtre de connexion).
func consoleUsername() -> String? {
    var uid: uid_t = 0
    var gid: gid_t = 0
    guard let name = SCDynamicStoreCopyConsoleUser(nil, &uid, &gid) as String? else { return nil }
    return name == "loginwindow" ? nil : name
}

/// Secondes depuis la dernière entrée clavier/souris, au niveau système (IOKit).
func hidIdleSeconds() -> Double? {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                       IOServiceMatching("IOHIDSystem"),
                                       &iterator) == KERN_SUCCESS else { return nil }
    defer { IOObjectRelease(iterator) }
    let entry = IOIteratorNext(iterator)
    guard entry != 0 else { return nil }
    defer { IOObjectRelease(entry) }

    var props: Unmanaged<CFMutableDictionary>?
    guard IORegistryEntryCreateCFProperties(entry, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
          let dict = props?.takeRetainedValue() as? [String: Any] else { return nil }
    if let ns = dict["HIDIdleTime"] as? Int64 {
        return Double(ns) / 1_000_000_000
    }
    if let num = dict["HIDIdleTime"] as? NSNumber {
        return num.doubleValue / 1_000_000_000
    }
    return nil
}

/// Date de démarrage du système (epoch).
func currentBootTimeEpoch() -> Double? {
    var tv = timeval()
    var size = MemoryLayout<timeval>.size
    guard sysctlbyname("kern.boottime", &tv, &size, nil, 0) == 0 else { return nil }
    return Double(tv.tv_sec)
}

/// Nombre de redémarrages depuis `sinceEpoch`, d'après `last reboot`.
/// Sert à détecter un boot que le Gardien n'a jamais vu (mode sans échec).
func rebootsSince(_ sinceEpoch: Double) -> Int {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/last")
    p.arguments = ["reboot"]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = Pipe()
    guard (try? p.run()) != nil else { return 1 }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard let text = String(data: data, encoding: .utf8) else { return 1 }

    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "MMM d HH:mm yyyy"
    let now = Date()
    let year = Calendar.current.component(.year, from: now)

    var count = 0
    for line in text.split(separator: "\n") where line.hasPrefix("reboot") {
        // Exemple : "reboot    ~                         Sat Nov 15 09:12"
        let tokens = line.split(separator: " ").map(String.init)
        guard tokens.count >= 5 else { continue }
        let tail = tokens.suffix(4) // ["Sat", "Nov", "15", "09:12"]
        guard tail.count == 4 else { continue }
        let candidate = "\(tail[tail.startIndex + 1]) \(tail[tail.startIndex + 2]) \(tail[tail.startIndex + 3]) \(year)"
        guard var date = formatter.date(from: candidate) else { continue }
        if date > now.addingTimeInterval(86_400) {
            date = Calendar.current.date(byAdding: .year, value: -1, to: date) ?? date
        }
        if date.timeIntervalSince1970 > sinceEpoch + 90 { count += 1 }
    }
    return count
}

/// Ferme de force la session graphique de l'utilisateur (fail-closed).
func bootoutSession(username: String) {
    guard let pw = getpwnam(username) else { return }
    let uid = pw.pointee.pw_uid
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = ["bootout", "gui/\(uid)"]
    try? p.run()
    p.waitUntilExit()
    NSLog("TimeLock: session de \(username) (uid \(uid)) fermée de force")
}
