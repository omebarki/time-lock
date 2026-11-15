import Foundation

guard getuid() == 0 else {
    FileHandle.standardError.write(Data("timelockd doit tourner en root (LaunchDaemon).\n".utf8))
    exit(1)
}

let daemon = Daemon()
daemon.start()
RunLoop.main.run()
