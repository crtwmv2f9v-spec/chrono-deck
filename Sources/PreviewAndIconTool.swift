import AppKit
import Foundation
import SwiftUI

@MainActor
enum PreviewAndIconTool {

    // MARK: - Export Retina PNG Snapshots of All Views for Visual QA

    static func exportRetinaPreviews(to outputDir: String) throws {
        let dirURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let tempStoreDir = dirURL.appendingPathComponent("_preview_store", isDirectory: true)
        try? FileManager.default.removeItem(at: tempStoreDir)
        let store = ChronoStore(customDirectory: tempStoreDir)

        let previewNow = Calendar(identifier: .gregorian).date(
            from: DateComponents(year: 2026, month: 11, day: 25, hour: 8, minute: 0, second: 0)
        ) ?? Date()

        // 1. Desktop HUD (Standard Matrix over simulated bright & dark desktop backdrop)
        let hudDesktopPreview = ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.18, blue: 0.26),
                    Color(red: 0.08, green: 0.11, blue: 0.17)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            DesktopHUDView(
                store: store,
                fixedPreviewDate: previewNow,
                onOpenComposer: { _ in },
                onShowBriefing: {},
                onTogglePinMode: {},
                onToggleLock: {},
                onResizeNeeded: {}
            )
            .padding(32)
        }
        try renderSwiftUIView(hudDesktopPreview, to: dirURL.appendingPathComponent("01_desktop_hud.png"))

        // 2. Luxury Composer View (Demonstrating live natural-language recognition pill!)
        let composerPreview = ZStack {
            Color(red: 0.07, green: 0.09, blue: 0.14)
            ComposerView(
                store: store,
                editingItem: MilestoneItem(
                    title: "提交论文初稿 2027-03-15",
                    subtitle: "实验表征与正文收口",
                    category: .manuscript,
                    theme: .cryoCyan,
                    startDate: previewNow,
                    targetDate: Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 3, day: 15))!,
                    isPinnedHero: false
                ),
                fixedPreviewDate: previewNow,
                onSave: { _ in },
                onDelete: nil,
                onCancel: {}
            )
            .padding(28)
        }
        try renderSwiftUIView(composerPreview, to: dirURL.appendingPathComponent("02_luxury_composer.png"))

        // 3. Ceremonial Daily Briefing Modal
        let briefingPreview = ZStack {
            Color(red: 0.06, green: 0.08, blue: 0.13)
            DailyBriefingView(
                store: store,
                fixedPreviewDate: previewNow,
                onAcknowledge: {},
                onSnooze: {},
                onOpenComposer: {}
            )
            .padding(28)
        }
        try renderSwiftUIView(briefingPreview, to: dirURL.appendingPathComponent("03_daily_briefing.png"))

        try? FileManager.default.removeItem(at: tempStoreDir)
    }

    private static func renderSwiftUIView<V: View>(_ view: V, to fileURL: URL) throws {
        // Render through a real AppKit NSHostingView + offscreen NSWindow so NSVisualEffectView & NSTextField render authentically without ImageRenderer placeholders
        let root = view.environment(\.colorScheme, .dark)
        let hosting = NSHostingView(rootView: root)
        hosting.appearance = NSAppearance(named: .darkAqua)
        let size = hosting.fittingSize
        let rect = NSRect(origin: .zero, size: NSSize(width: max(size.width, 200), height: max(size.height, 200)))
        hosting.frame = rect

        let offscreenWin = NSWindow(
            contentRect: rect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        offscreenWin.appearance = NSAppearance(named: .darkAqua)
        offscreenWin.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        let pixelW = Int(rect.width * 2)
        let pixelH = Int(rect.height * 2)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelW,
            pixelsHigh: pixelH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "ChronoDeck", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate bitmap"])
        }
        rep.size = rect.size
        hosting.cacheDisplay(in: rect, to: rep)

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "ChronoDeck", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try pngData.write(to: fileURL)
    }

    // MARK: - Generate Custom 1024x1024 Horological Sci-Fi Iconset

    static func generateIconset(at iconsetDir: String) throws {
        let dirURL = URL(fileURLWithPath: iconsetDir, isDirectory: true)
        try? FileManager.default.removeItem(at: dirURL)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let iconView = ZStack {
            // Squircle dark titanium obsidian base
            RoundedRectangle(cornerRadius: 228, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.07, green: 0.10, blue: 0.17),
                            Color(red: 0.02, green: 0.03, blue: 0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Ambient cyan-violet radial core
            RadialGradient(
                colors: [
                    Color(red: 0.18, green: 0.76, blue: 0.98).opacity(0.32),
                    Color(red: 0.45, green: 0.34, blue: 0.96).opacity(0.10),
                    Color.clear
                ],
                center: .center,
                startRadius: 30,
                endRadius: 430
            )

            // Precision 60-tick dial ring
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR: CGFloat = 370
                for i in 0..<60 {
                    let angle = (Double(i) / 60.0) * 2.0 * .pi - (.pi / 2.0)
                    let major = i % 5 == 0
                    let innerR = outerR - (major ? 36 : 18)
                    let p1 = CGPoint(x: center.x + innerR * CGFloat(cos(angle)), y: center.y + innerR * CGFloat(sin(angle)))
                    let p2 = CGPoint(x: center.x + outerR * CGFloat(cos(angle)), y: center.y + outerR * CGFloat(sin(angle)))
                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)
                    let lit = i <= 42
                    let col = lit
                        ? Color(red: 0.24, green: 0.82, blue: 0.99).opacity(major ? 0.98 : 0.62)
                        : Color.white.opacity(major ? 0.22 : 0.08)
                    context.stroke(path, with: .color(col), style: StrokeStyle(lineWidth: major ? 8 : 4, lineCap: .round))
                }
            }

            // Inner glowing progress arc
            Circle()
                .trim(from: 0.005, to: 0.72)
                .stroke(
                    AngularGradient(
                        stops: [
                            .init(color: Color(red: 0.45, green: 0.36, blue: 0.98), location: 0.0),
                            .init(color: Color(red: 0.22, green: 0.84, blue: 0.99), location: 0.56),
                            .init(color: Color.white, location: 0.72),
                            .init(color: Color(red: 0.45, green: 0.36, blue: 0.98), location: 1.0)
                        ],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: 22, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 560, height: 560)
                .shadow(color: Color(red: 0.22, green: 0.82, blue: 0.99).opacity(0.75), radius: 24)

            // Center T-Minus Emblem
            VStack(spacing: 6) {
                Text("T-MINUS")
                    .font(.system(size: 46, weight: .bold, design: .monospaced))
                    .tracking(8)
                    .foregroundStyle(Color(red: 0.30, green: 0.84, blue: 0.99))
                Text("00")
                    .font(.system(size: 196, weight: .light, design: .monospaced))
                    .foregroundStyle(.white)
            }

            // Outer specular bezel
            RoundedRectangle(cornerRadius: 228, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.42),
                            Color(red: 0.22, green: 0.80, blue: 0.99).opacity(0.45),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 10
                )
        }
        .frame(width: 1024, height: 1024)

        let specs: [(String, Int)] = [
            ("icon_16x16.png", 16),
            ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32),
            ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128),
            ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256),
            ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512),
            ("icon_512x512@2x.png", 1024)
        ]

        let masterRenderer = ImageRenderer(content: iconView)
        masterRenderer.scale = 1.0
        guard let masterImage = masterRenderer.nsImage else {
            throw NSError(domain: "ChronoDeck", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to render master icon"])
        }

        for (filename, px) in specs {
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: px,
                pixelsHigh: px,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ) else { continue }
            rep.size = NSSize(width: px, height: px)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSGraphicsContext.current?.imageInterpolation = .high
            masterImage.draw(in: NSRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .copy, fraction: 1.0)
            NSGraphicsContext.restoreGraphicsState()

            if let png = rep.representation(using: .png, properties: [:]) {
                try png.write(to: dirURL.appendingPathComponent(filename))
            }
        }
    }

    // MARK: - Automated Self-Test Suite

    static func runSelfTests() -> Bool {
        let cal = Calendar(identifier: .gregorian)
        let refNow = cal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 8, minute: 0, second: 0))!

        // Test 1: Natural-language parser accuracy
        let p1 = NaturalChronoParser.parse("提交论文初稿 2027-03-31", now: refNow)
        assert(p1.cleanTitle == "提交论文初稿", "Parser title mismatch: \(p1.cleanTitle)")
        assert(p1.suggestedCategory == .manuscript, "Category inference failed")
        assert(DateFormatters.isoDay.string(from: p1.detectedDate!) == "2027-03-31", "Date mismatch")

        let p2 = NaturalChronoParser.parse("项目答辩 +45天", now: refNow)
        assert(p2.cleanTitle == "项目答辩", "Relative offset title mismatch: \(p2.cleanTitle)")
        assert(p2.suggestedCategory == .postdoc, "Postdoc category mismatch")
        let diff2 = cal.dateComponents([.day], from: cal.startOfDay(for: refNow), to: p2.detectedDate!).day
        assert(diff2 == 45, "Expected +45 days, got \(String(describing: diff2))")

        let p3 = NaturalChronoParser.parse("求职面试 2027年9月", now: refNow)
        assert(DateFormatters.isoDay.string(from: p3.detectedDate!) == "2027-09-01", "Year-month parse mismatch")
        assert(p3.suggestedCategory == .career, "Career category mismatch")

        // Test 2: Persistence & Daily Briefing state machine
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("chronodeck_test_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = ChronoStore(customDirectory: tmpDir)
        assert(store.activeMilestones.count == 3, "Expected 3 seeded milestones")
        assert(store.shouldTriggerDailyBriefing(now: refNow) == true, "First open of day must trigger briefing")

        store.markDailyBriefingShown(on: refNow)
        assert(store.shouldTriggerDailyBriefing(now: refNow) == false, "Same day second check must not re-trigger")

        let nextMorning = cal.date(byAdding: .day, value: 1, to: refNow)!
        assert(store.shouldTriggerDailyBriefing(now: nextMorning) == true, "Next day open must trigger briefing")

        // Snooze check
        store.markDailyBriefingShown(on: nextMorning)
        store.snoozeUntilTimestamp = nextMorning.addingTimeInterval(7200).timeIntervalSince1970
        assert(store.shouldTriggerDailyBriefing(now: nextMorning.addingTimeInterval(1800)) == false, "Should stay quiet during snooze")
        assert(store.shouldTriggerDailyBriefing(now: nextMorning.addingTimeInterval(7201)) == true, "Should fire after snooze expires")

        // Reload persistence check
        let newItem = MilestoneItem(title: "实验平台联调", category: .experiment, targetDate: nextMorning)
        store.upsert(newItem)
        let reloaded = ChronoStore(customDirectory: tmpDir)
        assert(reloaded.activeMilestones.contains(where: { $0.title == "实验平台联调" }), "Persistence reload failed")

        print("ALL SELF-TESTS PASSED (Parser, Countdown Math, Persistence, Daily Trigger & Snooze)")
        return true
    }
}
