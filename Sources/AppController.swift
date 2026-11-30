import AppKit
import CoreGraphics
import SwiftUI

// MARK: - Window Dock Presets & Native AppKit Drag Primitives

enum WindowDockCorner: String, CaseIterable {
    case topRight
    case topLeft
    case bottomRight
    case bottomLeft
    case center

    var title: String {
        switch self {
        case .topRight: return "右上角（默认黄金视区）"
        case .topLeft: return "左上角"
        case .bottomRight: return "右下角"
        case .bottomLeft: return "左下角"
        case .center: return "屏幕正中"
        }
    }
}

final class WindowDragHandleNSView: NSView {
    var isDragEnabled: Bool = true {
        didSet {
            if oldValue != isDragEnabled {
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        if isDragEnabled {
            addCursorRect(bounds, cursor: .openHand)
        }
    }

    override func mouseDown(with event: NSEvent) {
        if isDragEnabled, let win = window as? DesktopWidgetWindow {
            win.runManualDragLoop(initialMouse: NSEvent.mouseLocation, initialOrigin: win.frame.origin)
            return
        }
        super.mouseDown(with: event)
    }
}

struct WindowDragHandleOverlay: NSViewRepresentable {
    var isDragEnabled: Bool

    func makeNSView(context: Context) -> WindowDragHandleNSView {
        let view = WindowDragHandleNSView()
        view.isDragEnabled = isDragEnabled
        return view
    }

    func updateNSView(_ nsView: WindowDragHandleNSView, context: Context) {
        nsView.isDragEnabled = isDragEnabled
    }
}

final class DragExclusionNSView: NSView {
    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

struct DragExclusionOverlay: NSViewRepresentable {
    func makeNSView(context: Context) -> DragExclusionNSView {
        DragExclusionNSView()
    }

    func updateNSView(_ nsView: DragExclusionNSView, context: Context) {}
}

// MARK: - First-Mouse Hosting View (Single-Click Activation from Desktop)

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

// MARK: - Desktop Widget Window

final class DesktopWidgetWindow: NSWindow {
    var allowBackgroundDrag: Bool = true
    var onDragFinished: ((CGPoint) -> Void)?
    var contextMenuProvider: (() -> NSMenu)?

    private var isPerformingManualDrag = false
    private var pendingDragStartMouse: NSPoint?
    private var pendingDragStartOrigin: NSPoint?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // Use explicit manual AppKit drag tracking instead of WindowServer background drag
        // (avoids NSHostingView & desktop-level window drag failures on macOS)
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .utilityWindow
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            pendingDragStartMouse = nil
            pendingDragStartOrigin = nil
            if allowBackgroundDrag && !isPointInView(ofType: DragExclusionNSView.self, windowPoint: event.locationInWindow) {
                if event.modifierFlags.contains(.option) || isPointInView(ofType: WindowDragHandleNSView.self, windowPoint: event.locationInWindow) {
                    runManualDragLoop(initialMouse: NSEvent.mouseLocation, initialOrigin: frame.origin)
                    return
                }
                pendingDragStartMouse = NSEvent.mouseLocation
                pendingDragStartOrigin = frame.origin
            }
            super.sendEvent(event)

        case .leftMouseDragged:
            if allowBackgroundDrag,
               let startMouse = pendingDragStartMouse,
               let startOrigin = pendingDragStartOrigin {
                let curMouse = NSEvent.mouseLocation
                if hypot(curMouse.x - startMouse.x, curMouse.y - startMouse.y) >= 5.0 {
                    pendingDragStartMouse = nil
                    pendingDragStartOrigin = nil
                    cancelPendingSwiftUIPress(from: event)
                    runManualDragLoop(initialMouse: startMouse, initialOrigin: startOrigin)
                    return
                }
            }
            super.sendEvent(event)

        case .leftMouseUp:
            pendingDragStartMouse = nil
            pendingDragStartOrigin = nil
            super.sendEvent(event)

        case .rightMouseDown:
            if let menu = contextMenuProvider?(), let view = contentView {
                NSMenu.popUpContextMenu(menu, with: event, for: view)
                return
            }
            super.sendEvent(event)

        default:
            super.sendEvent(event)
        }
    }

    private func isPointInView<T: NSView>(ofType type: T.Type, windowPoint: NSPoint) -> Bool {
        guard let root = contentView else { return false }
        return containsPoint(windowPoint, inSubviewsOf: root, matching: type)
    }

    private func containsPoint<T: NSView>(_ windowPoint: NSPoint, inSubviewsOf view: NSView, matching type: T.Type) -> Bool {
        if view.isHidden || view.alphaValue <= 0.001 { return false }
        if view is T {
            let rectInWindow = view.convert(view.bounds, to: nil)
            if rectInWindow.contains(windowPoint) {
                return true
            }
        }
        for sub in view.subviews {
            if containsPoint(windowPoint, inSubviewsOf: sub, matching: type) {
                return true
            }
        }
        return false
    }

    private func cancelPendingSwiftUIPress(from sourceEvent: NSEvent) {
        if let cancelUp = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: NSPoint(x: -10000, y: -10000),
            modifierFlags: [],
            timestamp: sourceEvent.timestamp,
            windowNumber: windowNumber,
            context: nil,
            eventNumber: sourceEvent.eventNumber + 1,
            clickCount: 1,
            pressure: 0
        ) {
            super.sendEvent(cancelUp)
        }
    }

    func runManualDragLoop(initialMouse: NSPoint, initialOrigin: NSPoint) {
        guard allowBackgroundDrag, !isPerformingManualDrag else { return }
        isPerformingManualDrag = true
        NSCursor.closedHand.push()
        defer {
            NSCursor.pop()
            isPerformingManualDrag = false
            onDragFinished?(self.frame.origin)
        }

        applyManualDragPosition(
            currentMouse: NSEvent.mouseLocation,
            initialMouse: initialMouse,
            initialOrigin: initialOrigin,
            allowSnap: !NSEvent.modifierFlags.contains(.shift)
        )

        var finished = false
        while !finished {
            let next = NSApp.nextEvent(
                matching: [.leftMouseDragged, .leftMouseUp, .flagsChanged, .keyDown],
                until: Date(timeIntervalSinceNow: 0.15),
                inMode: .eventTracking,
                dequeue: true
            )
            guard let event = next else {
                if (NSEvent.pressedMouseButtons & 1) == 0 {
                    finished = true
                }
                continue
            }
            switch event.type {
            case .leftMouseDragged, .flagsChanged:
                applyManualDragPosition(
                    currentMouse: NSEvent.mouseLocation,
                    initialMouse: initialMouse,
                    initialOrigin: initialOrigin,
                    allowSnap: !event.modifierFlags.contains(.shift)
                )
                if (NSEvent.pressedMouseButtons & 1) == 0 {
                    finished = true
                }
            case .leftMouseUp:
                applyManualDragPosition(
                    currentMouse: NSEvent.mouseLocation,
                    initialMouse: initialMouse,
                    initialOrigin: initialOrigin,
                    allowSnap: !event.modifierFlags.contains(.shift)
                )
                finished = true
            case .keyDown where event.keyCode == 53: // Esc cancels drag
                setFrameOrigin(initialOrigin)
                finished = true
            default:
                break
            }
        }
    }

    private func applyManualDragPosition(
        currentMouse: NSPoint,
        initialMouse: NSPoint,
        initialOrigin: NSPoint,
        allowSnap: Bool
    ) {
        let dx = currentMouse.x - initialMouse.x
        let dy = currentMouse.y - initialMouse.y
        var targetX = initialOrigin.x + dx
        var targetY = initialOrigin.y + dy

        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(currentMouse) })
            ?? self.screen
            ?? NSScreen.main
            ?? NSScreen.screens.first

        if let visible = targetScreen?.visibleFrame {
            let size = self.frame.size
            let minX = visible.minX + 8
            let maxX = max(minX, visible.maxX - size.width - 8)
            let minY = visible.minY + 8
            let maxY = max(minY, visible.maxY - size.height - 8)

            targetX = min(max(targetX, minX), maxX)
            targetY = min(max(targetY, minY), maxY)

            if allowSnap {
                let edgeMargin: CGFloat = 24
                let snapRadius: CGFloat = 18
                let snapLeft = min(max(visible.minX + edgeMargin, minX), maxX)
                let snapRight = min(max(visible.maxX - size.width - edgeMargin, minX), maxX)
                let snapBottom = min(max(visible.minY + edgeMargin, minY), maxY)
                let snapTop = min(max(visible.maxY - size.height - edgeMargin, minY), maxY)

                if abs(targetX - snapLeft) <= snapRadius {
                    targetX = snapLeft
                } else if abs(targetX - snapRight) <= snapRadius {
                    targetX = snapRight
                }

                if abs(targetY - snapBottom) <= snapRadius {
                    targetY = snapBottom
                } else if abs(targetY - snapTop) <= snapRadius {
                    targetY = snapTop
                }
            }
        }

        setFrameOrigin(CGPoint(x: round(targetX), y: round(targetY)))
    }
}

// MARK: - Keyable Glass Modal Window (Supports Full Chinese IME & Shortcuts)

final class KeyableGlassWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }
}

// MARK: - Main Application Controller

@MainActor
final class ChronoAppController: NSObject, NSApplicationDelegate {
    let store = ChronoStore()

    private var desktopWindow: DesktopWidgetWindow?
    private var composerWindow: KeyableGlassWindow?
    private var briefingWindow: KeyableGlassWindow?
    private var statusItem: NSStatusItem?

    private var statusRefreshTimer: Timer?
    private var heartbeatTimer: Timer?
    private var keyMonitor: Any?
    private var moveSaveWorkItem: DispatchWorkItem?
    private var isResizingProgrammatically = false
    private var isScreenLockedFlag = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupStandardEditMenu()
        setupStatusBarItem()
        setupDesktopHUDWindow()
        setupSystemWakeAndUnlockObservers()
        setupLocalKeyMonitor()
        setupDistributedIPC()

        // Evaluate daily computer-open briefing shortly after desktop settles
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { [weak self] in
            self?.evaluateDailyBriefingTrigger(reason: "launch")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        desktopWindow?.orderFrontRegardless()
        presentDailyBriefing(markAsDailyShown: false)
        return true
    }

    // MARK: - Standard Menu (Enables ⌘C / ⌘V / ⌘A / ⌘Z / ⌘N in LSUIElement Mode)

    private func setupStandardEditMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "新建截止日…", action: #selector(menuNewMilestone), keyEquivalent: "n")
        appMenu.addItem(withTitle: "弹出今日倒计时简报", action: #selector(menuShowBriefing), keyEquivalent: "b")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 ChronoDeck", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - Menu Bar Companion Item

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item
        updateStatusBarTitle()

        let menu = NSMenu()
        let showBriefingItem = NSMenuItem(title: "⚡ 弹出「今日倒计时简报」", action: #selector(menuShowBriefing), keyEquivalent: "b")
        showBriefingItem.target = self
        menu.addItem(showBriefingItem)

        let addItem = NSMenuItem(title: "✦ 新建截止日节点…", action: #selector(menuNewMilestone), keyEquivalent: "n")
        addItem.target = self
        menu.addItem(addItem)

        menu.addItem(.separator())

        let togglePinItem = NSMenuItem(title: "切换：桌面嵌入 / 全局悬浮置顶", action: #selector(menuTogglePinMode), keyEquivalent: "")
        togglePinItem.target = self
        menu.addItem(togglePinItem)

        let toggleLockItem = NSMenuItem(title: "切换：锁定 / 解锁拖拽位置", action: #selector(menuToggleLock), keyEquivalent: "")
        toggleLockItem.target = self
        menu.addItem(toggleLockItem)

        let toggleCompactItem = NSMenuItem(title: "切换：标准矩阵 / 极简胶囊模式", action: #selector(menuToggleCompactMode), keyEquivalent: "")
        toggleCompactItem.target = self
        menu.addItem(toggleCompactItem)

        let dockParent = NSMenuItem(title: "快速停靠位置", action: nil, keyEquivalent: "")
        dockParent.submenu = buildDockSubmenu()
        menu.addItem(dockParent)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 ChronoDeck", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        item.menu = menu

        statusRefreshTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusBarTitle()
            }
        }
    }

    private func updateStatusBarTitle() {
        guard let button = statusItem?.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 12.5, weight: .semibold)
        button.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "ChronoDeck")?.withSymbolConfiguration(config)
        button.imagePosition = .imageLeading

        if let hero = store.heroMilestone {
            let d = hero.daysRemaining()
            let shortName = String(hero.title.prefix(6))
            button.title = d >= 0 ? " \(shortName) \(d)天" : " \(shortName) +\(abs(d))天"
        } else {
            button.title = " Chrono"
        }
    }

    // MARK: - Desktop HUD Window Setup & Positioning

    private func setupDesktopHUDWindow() {
        let hudView = DesktopHUDView(
            store: store,
            onOpenComposer: { [weak self] item in
                self?.presentComposer(editing: item)
            },
            onShowBriefing: { [weak self] in
                self?.presentDailyBriefing(markAsDailyShown: false)
            },
            onTogglePinMode: { [weak self] in
                guard let self else { return }
                self.store.desktopPinMode.toggle()
                self.store.save()
                self.applyDesktopWindowLevel()
            },
            onToggleLock: { [weak self] in
                self?.toggleWindowLockState()
            },
            onResizeNeeded: { [weak self] in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                    self?.resizeDesktopWindowKeepingTopRight()
                    self?.updateStatusBarTitle()
                }
            }
        )

        let hosting = FirstMouseHostingView(rootView: hudView)
        let fitting = hosting.fittingSize
        let initialSize = NSSize(width: max(fitting.width, 348), height: max(fitting.height, 90))

        let win = DesktopWidgetWindow(contentRect: NSRect(origin: .zero, size: initialSize))
        win.contentView = hosting
        win.allowBackgroundDrag = !store.isWindowLocked
        win.onDragFinished = { [weak self] origin in
            self?.store.savedWindowOrigin = origin
        }
        win.contextMenuProvider = { [weak self] in
            self?.buildWidgetContextMenu() ?? NSMenu()
        }
        self.desktopWindow = win

        applyDesktopWindowLevel()
        positionDesktopWindowInitial(size: initialSize)
        win.orderFrontRegardless()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(desktopWindowDidMove(_:)),
            name: NSWindow.didMoveNotification,
            object: win
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(desktopWindowDidChangeOcclusion(_:)),
            name: NSWindow.didChangeOcclusionStateNotification,
            object: win
        )
    }

    @objc private func desktopWindowDidChangeOcclusion(_ notification: Notification) {
        guard let win = desktopWindow else { return }
        let visible = win.occlusionState.contains(.visible)
        if store.isDesktopVisibleOnScreen != visible {
            store.isDesktopVisibleOnScreen = visible
        }
    }

    private func applyDesktopWindowLevel() {
        guard let win = desktopWindow else { return }
        if store.desktopPinMode {
            // Match macOS Notification Center Desktop Widget layer (desktopIconWindow + 2)
            let desktopIconLevel = Int(CGWindowLevelForKey(.desktopIconWindow))
            win.level = NSWindow.Level(rawValue: desktopIconLevel + 2)
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        } else {
            win.level = .floating
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        }
        win.orderFrontRegardless()
    }

    private func positionDesktopWindowInitial(size: NSSize) {
        guard let win = desktopWindow else { return }
        if let saved = store.savedWindowOrigin {
            let candidate = NSRect(origin: saved, size: size)
            if let matchedScreen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(candidate.insetBy(dx: 40, dy: 40)) }) {
                win.setFrameOrigin(clampOrigin(saved, size: size, within: matchedScreen.visibleFrame))
                return
            }
        }
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let defaultOrigin = defaultTopRightOrigin(size: size, within: visible)
        win.setFrameOrigin(defaultOrigin)
    }

    private func dockOrigin(for corner: WindowDockCorner, size: NSSize, within visible: NSRect) -> CGPoint {
        let marginX: CGFloat = 24
        let marginY: CGFloat = 24
        switch corner {
        case .topRight:
            return defaultTopRightOrigin(size: size, within: visible)
        case .topLeft:
            return clampOrigin(
                CGPoint(x: visible.minX + marginX, y: visible.maxY - size.height - marginY),
                size: size,
                within: visible
            )
        case .bottomRight:
            return clampOrigin(
                CGPoint(x: visible.maxX - size.width - marginX, y: visible.minY + marginY),
                size: size,
                within: visible
            )
        case .bottomLeft:
            return clampOrigin(
                CGPoint(x: visible.minX + marginX, y: visible.minY + marginY),
                size: size,
                within: visible
            )
        case .center:
            return clampOrigin(
                CGPoint(x: round(visible.midX - size.width / 2.0), y: round(visible.midY - size.height / 2.0)),
                size: size,
                within: visible
            )
        }
    }

    private func dockDesktopWindow(to corner: WindowDockCorner) {
        guard let win = desktopWindow else { return }
        let screen = win.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let origin = dockOrigin(for: corner, size: win.frame.size, within: visible)
        isResizingProgrammatically = true
        win.setFrame(NSRect(origin: origin, size: win.frame.size), display: true, animate: true)
        isResizingProgrammatically = false
        store.savedWindowOrigin = origin
    }

    private func toggleWindowLockState() {
        store.isWindowLocked.toggle()
        store.save()
        desktopWindow?.allowBackgroundDrag = !store.isWindowLocked
        desktopWindow?.invalidateCursorRects(for: desktopWindow?.contentView ?? NSView())
    }

    private func buildDockSubmenu() -> NSMenu {
        let submenu = NSMenu(title: "快速停靠位置")
        for corner in WindowDockCorner.allCases {
            let item = NSMenuItem(title: corner.title, action: #selector(menuDockCorner(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = corner.rawValue
            submenu.addItem(item)
        }
        return submenu
    }

    private func buildWidgetContextMenu() -> NSMenu {
        let menu = NSMenu()
        let lockTitle = store.isWindowLocked ? "🔓 解锁桌面位置（允许拖拽）" : "🔒 锁定桌面位置（防误拖）"
        let lockItem = NSMenuItem(title: lockTitle, action: #selector(menuToggleLock), keyEquivalent: "")
        lockItem.target = self
        menu.addItem(lockItem)

        let pinTitle = store.desktopPinMode ? "切换为：全局悬浮置顶 (FLOAT)" : "切换为：嵌入桌面层 (DESKTOP)"
        let pinItem = NSMenuItem(title: pinTitle, action: #selector(menuTogglePinMode), keyEquivalent: "")
        pinItem.target = self
        menu.addItem(pinItem)

        let compactTitle = store.isCompactMode ? "展开为完整矩阵面板" : "收起为极简胶囊模式"
        let compactItem = NSMenuItem(title: compactTitle, action: #selector(menuToggleCompactMode), keyEquivalent: "")
        compactItem.target = self
        menu.addItem(compactItem)

        menu.addItem(.separator())

        for corner in WindowDockCorner.allCases {
            let item = NSMenuItem(title: "停靠到：\(corner.title)", action: #selector(menuDockCorner(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = corner.rawValue
            menu.addItem(item)
        }

        return menu
    }

    private func defaultTopRightOrigin(size: NSSize, within visible: NSRect) -> CGPoint {
        // Place cleanly in the upper-right desktop zone, leaving breathing room from top menu bar and right edge
        let x = visible.maxX - size.width - 36
        let y = visible.maxY - size.height - 28
        return CGPoint(x: max(visible.minX + 16, x), y: max(visible.minY + 16, y))
    }

    private func clampOrigin(_ origin: CGPoint, size: NSSize, within visible: NSRect) -> CGPoint {
        let x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
        let y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        return CGPoint(x: x, y: y)
    }

    private func resizeDesktopWindowKeepingTopRight() {
        guard let win = desktopWindow, let hosting = win.contentView else { return }
        hosting.layoutSubtreeIfNeeded()
        let newSize = hosting.fittingSize
        guard newSize.width > 50, newSize.height > 40 else { return }

        let oldFrame = win.frame
        let screen = win.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 2560, height: 1440)

        var newOrigin = CGPoint(
            x: oldFrame.maxX - newSize.width,
            y: oldFrame.maxY - newSize.height
        )
        newOrigin = clampOrigin(newOrigin, size: newSize, within: visible)

        isResizingProgrammatically = true
        win.setFrame(NSRect(origin: newOrigin, size: newSize), display: true, animate: true)
        isResizingProgrammatically = false
    }

    @objc private func desktopWindowDidMove(_ notification: Notification) {
        guard !isResizingProgrammatically, let win = desktopWindow else { return }
        moveSaveWorkItem?.cancel()
        let origin = win.frame.origin
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.store.savedWindowOrigin = origin
            }
        }
        moveSaveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: item)
    }

    // MARK: - Luxury Composer Window Presentation

    func presentComposer(editing item: MilestoneItem? = nil) {
        composerWindow?.close()
        composerWindow = nil

        let view = ComposerView(
            store: store,
            editingItem: item,
            onSave: { [weak self] savedItem in
                guard let self else { return }
                self.store.upsert(savedItem)
                self.updateStatusBarTitle()
                self.closeComposer()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    self.resizeDesktopWindowKeepingTopRight()
                }
            },
            onDelete: item != nil ? { [weak self] id in
                guard let self else { return }
                self.store.delete(id)
                self.updateStatusBarTitle()
                self.closeComposer()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    self.resizeDesktopWindowKeepingTopRight()
                }
            } : nil,
            onCancel: { [weak self] in
                self?.closeComposer()
            }
        )

        let hosting = FirstMouseHostingView(rootView: view)
        let size = NSSize(width: 688, height: 556)
        let panel = KeyableGlassWindow(contentRect: NSRect(origin: .zero, size: size))
        panel.contentView = hosting
        centerWindowOnMainScreen(panel, size: size)
        self.composerWindow = panel

        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    private func centerWindowOnMainScreen(_ win: NSWindow, size: NSSize) {
        if let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame, visible.width > 200 {
            let x = round(visible.midX - size.width / 2.0)
            let y = round(visible.midY - size.height / 2.0 + 20.0)
            win.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        } else {
            win.setContentSize(size)
            win.center()
        }
    }

    private func closeComposer() {
        composerWindow?.orderOut(nil)
        composerWindow = nil
    }

    // MARK: - Ceremonial Daily Briefing Modal Presentation

    func presentDailyBriefing(markAsDailyShown: Bool) {
        let size = NSSize(width: 708, height: 472)
        if let existing = briefingWindow, existing.isVisible {
            if markAsDailyShown {
                store.markDailyBriefingShown()
            }
            centerWindowOnMainScreen(existing, size: size)
            NSRunningApplication.current.activate(options: [.activateAllWindows])
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            existing.orderFrontRegardless()
            return
        }

        let view = DailyBriefingView(
            store: store,
            onAcknowledge: { [weak self] in
                self?.store.markDailyBriefingShown()
                self?.closeBriefing()
            },
            onSnooze: { [weak self] in
                self?.store.snoozeDailyBriefing(hours: 2.0)
                self?.closeBriefing()
            },
            onOpenComposer: { [weak self] in
                self?.store.markDailyBriefingShown()
                self?.closeBriefing()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    self?.presentComposer(editing: nil)
                }
            }
        )

        let hosting = FirstMouseHostingView(rootView: view)
        let win = KeyableGlassWindow(contentRect: NSRect(origin: .zero, size: size))
        win.contentView = hosting
        win.level = .statusBar
        centerWindowOnMainScreen(win, size: size)
        win.alphaValue = 0.0
        self.briefingWindow = win

        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.orderFrontRegardless()

        if markAsDailyShown {
            store.markDailyBriefingShown()
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            win.animator().alphaValue = 1.0
        }
    }

    private func closeBriefing() {
        guard let win = briefingWindow else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            win.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                win.orderOut(nil)
                self?.briefingWindow = nil
            }
        })
    }

    // MARK: - Multi-Signal Daily Computer-Open Detection Engine

    private func scheduleStagedWakeEvaluation(reason: String) {
        for delay in [0.7, 1.8, 3.6] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                if let bw = self.briefingWindow, bw.isVisible {
                    self.centerWindowOnMainScreen(bw, size: NSSize(width: 708, height: 472))
                }
                self.evaluateDailyBriefingTrigger(reason: "\(reason)@\(delay)s")
            }
        }
    }

    private func setupSystemWakeAndUnlockObservers() {
        let wsNC = NSWorkspace.shared.notificationCenter

        wsNC.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusBarTitle()
                self?.scheduleStagedWakeEvaluation(reason: "didWake")
            }
        }

        wsNC.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.scheduleStagedWakeEvaluation(reason: "screensDidWake")
            }
        }

        let distNC = DistributedNotificationCenter.default()
        distNC.addObserver(
            self,
            selector: #selector(handleScreenLocked(_:)),
            name: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )

        distNC.addObserver(
            self,
            selector: #selector(handleScreenUnlocked(_:)),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if let win = self.desktopWindow {
                    self.positionDesktopWindowInitial(size: win.frame.size)
                }
                if let bw = self.briefingWindow, bw.isVisible {
                    self.centerWindowOnMainScreen(bw, size: NSSize(width: 708, height: 472))
                }
                if let cw = self.composerWindow, cw.isVisible {
                    self.centerWindowOnMainScreen(cw, size: NSSize(width: 688, height: 556))
                }
            }
        }

        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusBarTitle()
            }
        }

        // 45-second heartbeat for 24/7 awake desktop Macs & snooze expiration
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 45.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.heartbeatCheck()
            }
        }
    }

    private func heartbeatCheck() {
        updateStatusBarTitle()
        guard store.shouldTriggerDailyBriefing() else { return }
        guard !isScreenCurrentlyLockedOrAsleep() else { return }

        // Ensure the human is actively at the computer (mouse/keyboard event within last 25 seconds)
        let idleSeconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .null)
        if idleSeconds < 25.0 {
            // If crossing midnight while continuously working late (00:00–04:59), wait until morning wake/activity >= 05:00 unless snoozed
            let hour = Calendar.current.component(.hour, from: Date())
            if store.snoozeUntilTimestamp != nil || hour >= 5 {
                presentDailyBriefing(markAsDailyShown: true)
            }
        }
    }

    private func evaluateDailyBriefingTrigger(reason: String) {
        guard store.shouldTriggerDailyBriefing() else { return }
        if isScreenCurrentlyLockedOrAsleep() {
            // Wait for com.apple.screenIsUnlocked or heartbeat once unlocked
            return
        }
        presentDailyBriefing(markAsDailyShown: true)
    }

    private func isScreenCurrentlyLockedOrAsleep() -> Bool {
        if isScreenLockedFlag { return true }
        if CGDisplayIsAsleep(CGMainDisplayID()) != 0 { return true }
        if let dict = CGSessionCopyCurrentDictionary() as? [String: Any],
           let locked = dict["CGSSessionScreenIsLocked"] as? Bool,
           locked {
            return true
        }
        return false
    }

    // MARK: - Keyboard Escape / Return Handler & IPC

    private func setupLocalKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Escape
                if self.composerWindow?.isKeyWindow == true {
                    self.closeComposer()
                    return nil
                }
                if self.briefingWindow?.isKeyWindow == true {
                    self.store.markDailyBriefingShown()
                    self.closeBriefing()
                    return nil
                }
            }
            return event
        }
    }

    @objc private func handleScreenLocked(_ note: Notification) {
        isScreenLockedFlag = true
    }

    @objc private func handleScreenUnlocked(_ note: Notification) {
        isScreenLockedFlag = false
        updateStatusBarTitle()
        scheduleStagedWakeEvaluation(reason: "screenIsUnlocked")
    }

    private func setupDistributedIPC() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleDistributedIPC(_:)),
            name: NSNotification.Name("com.wang.chronodeck.command"),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    @objc private func handleDistributedIPC(_ note: Notification) {
        let cmd = (note.userInfo?["cmd"] as? String) ?? (note.object as? String) ?? "summon"
        switch cmd {
        case "briefing":
            presentDailyBriefing(markAsDailyShown: false)
        case "composer":
            presentComposer(editing: nil)
        case "editHero":
            presentComposer(editing: store.heroMilestone)
        case "reload":
            store.loadOrSeed()
            resizeDesktopWindowKeepingTopRight()
            updateStatusBarTitle()
        default:
            desktopWindow?.orderFrontRegardless()
            presentDailyBriefing(markAsDailyShown: false)
        }
    }

    // MARK: - Menu Selectors

    @objc private func menuShowBriefing() {
        presentDailyBriefing(markAsDailyShown: false)
    }

    @objc private func menuNewMilestone() {
        presentComposer(editing: nil)
    }

    @objc private func menuTogglePinMode() {
        store.desktopPinMode.toggle()
        store.save()
        applyDesktopWindowLevel()
    }

    @objc private func menuToggleLock() {
        toggleWindowLockState()
    }

    @objc private func menuToggleCompactMode() {
        store.isCompactMode.toggle()
        store.save()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            self.resizeDesktopWindowKeepingTopRight()
        }
    }

    @objc private func menuDockCorner(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let corner = WindowDockCorner(rawValue: raw) else { return }
        dockDesktopWindow(to: corner)
    }

    @objc private func menuResetWindowPosition() {
        dockDesktopWindow(to: .topRight)
    }
}
