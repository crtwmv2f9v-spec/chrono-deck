import AppKit
import Foundation

@MainActor
private func bootChronoDeck() {
    let args = CommandLine.arguments

    if let idx = args.firstIndex(of: "--self-test") {
        _ = idx
        let ok = PreviewAndIconTool.runSelfTests()
        exit(ok ? 0 : 1)
    }

    if let idx = args.firstIndex(of: "--generate-iconset"), idx + 1 < args.count {
        do {
            try PreviewAndIconTool.generateIconset(at: args[idx + 1])
            print("Generated iconset at \(args[idx + 1])")
            exit(0)
        } catch {
            fputs("Icon generation error: \(error)\n", stderr)
            exit(1)
        }
    }

    if let idx = args.firstIndex(of: "--export-previews"), idx + 1 < args.count {
        do {
            try PreviewAndIconTool.exportRetinaPreviews(to: args[idx + 1])
            print("Exported Retina previews to \(args[idx + 1])")
            exit(0)
        } catch {
            fputs("Preview export error: \(error)\n", stderr)
            exit(1)
        }
    }

    if let idx = args.firstIndex(of: "--command"), idx + 1 < args.count {
        let cmd = args[idx + 1]
        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name("com.wang.chronodeck.command"),
            object: nil,
            userInfo: ["cmd": cmd],
            deliverImmediately: true
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.08))
        print("Dispatched command '\(cmd)' to running ChronoDeck instance.")
        exit(0)
    }

    // Single-instance check: if another ChronoDeck GUI process is already running, summon its briefing window & exit
    let myPID = ProcessInfo.processInfo.processIdentifier
    if let bundleID = Bundle.main.bundleIdentifier {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != myPID && !$0.isTerminated }
        if !others.isEmpty {
            DistributedNotificationCenter.default().postNotificationName(
                NSNotification.Name("com.wang.chronodeck.command"),
                object: nil,
                userInfo: ["cmd": "briefing"],
                deliverImmediately: true
            )
            RunLoop.current.run(until: Date().addingTimeInterval(0.08))
            exit(0)
        }
    }

    let app = NSApplication.shared
    let delegate = ChronoAppController()
    app.delegate = delegate
    withExtendedLifetime(delegate) {
        app.run()
    }
}

MainActor.assumeIsolated {
    bootChronoDeck()
}
