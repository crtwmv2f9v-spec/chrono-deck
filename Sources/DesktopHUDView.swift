import AppKit
import SwiftUI

struct DesktopHUDView: View {
    @ObservedObject var store: ChronoStore
    var fixedPreviewDate: Date? = nil
    var onOpenComposer: (MilestoneItem?) -> Void
    var onShowBriefing: () -> Void
    var onTogglePinMode: () -> Void
    var onToggleLock: () -> Void
    var onResizeNeeded: () -> Void

    @State private var showSettingsDrawer = false
    @State private var showCompletedArchive = false
    @State private var pendingDeleteID: UUID? = nil
    @State private var isGripHovered = false

    var body: some View {
        Group {
            if let fixedPreviewDate {
                hudBody(now: fixedPreviewDate)
            } else if !store.isDesktopVisibleOnScreen {
                // Zero-CPU hibernation when fully covered by maximized apps or display asleep
                hudBody(now: Date())
            } else {
                let tickInterval: TimeInterval = store.showSecondsTicker ? 1.0 : 30.0
                TimelineView(.periodic(from: .now, by: tickInterval)) { timeline in
                    hudBody(now: timeline.date)
                }
            }
        }
    }

    @ViewBuilder
    private func hudBody(now: Date) -> some View {
        let hero = store.heroMilestone
        let accent = hero?.effectiveAccent(at: now) ?? .cryoCyan

        if store.isCompactMode {
            compactCapsuleView(now: now, hero: hero, accent: accent)
                .frame(width: 348)
        } else {
            ObsidianGlassContainer(
                accent: accent,
                glassOpacity: store.glassOpacity,
                cornerRadius: 22,
                showCornerTicks: true
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    topDragGripBar(accent: accent)

                    headerTelemetryBar(now: now, accent: accent)

                    if let hero {
                        heroSpotlightCard(item: hero, now: now)
                    } else {
                        emptyStateCard(accent: accent)
                    }

                    if !store.secondaryMilestones.isEmpty {
                        secondaryMatrixSection(now: now)
                    }

                    if showSettingsDrawer {
                        settingsInlineDrawer(accent: accent, now: now)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    footerTelemetryBar(now: now, accent: accent)
                }
                .padding(.horizontal, 16)
                .padding(.top, 7)
                .padding(.bottom, 14)
            }
            .frame(width: 414)
            .shadow(color: Color.black.opacity(0.46), radius: 24, x: 0, y: 12)
        }
    }

    // MARK: - Compact Capsule Mode

    private func compactCapsuleView(now: Date, hero: MilestoneItem?, accent: ChronoTheme) -> some View {
        ObsidianGlassContainer(
            accent: accent,
            glassOpacity: store.glassOpacity,
            cornerRadius: 16,
            showCornerTicks: false
        ) {
            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(accent.primaryColor)
                        .frame(width: 7, height: 7)
                        .shadow(color: accent.primaryColor.opacity(0.9), radius: 5)

                    if let hero {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(hero.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(hero.formattedTargetDate) · \(hero.workdaysRemaining(from: now))工作日")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(Color.white.opacity(0.46))
                        }

                        Spacer(minLength: 4)

                        let d = hero.daysRemaining(from: now)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(d < 0 ? "+\(abs(d))" : "\(d)")
                                .font(.system(size: 22, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(accent.primaryColor)
                            Text("天")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.55))
                        }
                    } else {
                        Text("CHRONO·DECK · 点击 + 新建截止日")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.7))
                        Spacer()
                    }
                }
                .contentShape(Rectangle())
                .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))

                HUDIconButton(symbol: "plus", helpText: "新建截止日") {
                    onOpenComposer(nil)
                }
                HUDIconButton(symbol: "rectangle.expand.vertical", helpText: "展开完整面板") {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        store.isCompactMode = false
                        store.save()
                    }
                    onResizeNeeded()
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
        }
        .shadow(color: Color.black.opacity(0.42), radius: 16, x: 0, y: 8)
    }

    // MARK: - Top Drag Grip Bar

    private func topDragGripBar(accent: ChronoTheme) -> some View {
        HStack {
            Spacer()
            Capsule()
                .fill(
                    store.isWindowLocked
                        ? Color.white.opacity(0.10)
                        : (isGripHovered ? accent.primaryColor.opacity(0.75) : Color.white.opacity(0.24))
                )
                .frame(width: isGripHovered && !store.isWindowLocked ? 48 : 36, height: 3.5)
                .shadow(color: isGripHovered && !store.isWindowLocked ? accent.primaryColor.opacity(0.6) : .clear, radius: 5)
            Spacer()
        }
        .frame(height: 9)
        .contentShape(Rectangle())
        .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isGripHovered = hovering
            }
        }
        .help(
            store.isWindowLocked
                ? "位置已锁定（点击右上角锁图标或右键解锁）"
                : "按住拖动移动窗口（贴边自动磁吸 · 按住 ⇧ 自由微调 · 右键快速停靠四角）"
        )
        .padding(.bottom, -5)
    }

    // MARK: - Top Telemetry Header

    private func headerTelemetryBar(now: Date, accent: ChronoTheme) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                // Breathing telemetry beacon
                ZStack {
                    Circle()
                        .fill(accent.primaryColor.opacity(0.26))
                        .frame(width: 12, height: 12)
                    Circle()
                        .fill(accent.primaryColor)
                        .frame(width: 5.5, height: 5.5)
                }

                VStack(alignment: .leading, spacing: 0.5) {
                    HStack(spacing: 5) {
                        Text("CHRONO·DECK")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.8)
                            .foregroundStyle(Color.white.opacity(0.88))

                        Text(store.desktopPinMode ? "DESKTOP" : "FLOAT")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .tracking(1.0)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1)
                            .background(
                                Capsule()
                                    .fill(accent.primaryColor.opacity(0.16))
                            )
                            .foregroundStyle(accent.primaryColor)
                    }

                    Text(DateFormatters.fullHeaderClock.string(from: now).uppercased())
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.42))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }

                Spacer(minLength: 4)
            }
            .contentShape(Rectangle())
            .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))

            HStack(spacing: 4) {
                HUDIconButton(symbol: "plus", helpText: "新建截止日 (⌘N)") {
                    onOpenComposer(nil)
                }
                HUDIconButton(symbol: "bolt.badge.clock.fill", helpText: "弹出今日倒计时简报") {
                    onShowBriefing()
                }
                HUDIconButton(
                    symbol: store.desktopPinMode ? "pin.fill" : "square.stack.3d.up.fill",
                    helpText: store.desktopPinMode ? "当前：嵌入桌面（点击切换为全局悬浮置顶）" : "当前：全局悬浮置顶（点击切换为嵌入桌面）",
                    isActive: !store.desktopPinMode,
                    activeColor: accent.primaryColor
                ) {
                    onTogglePinMode()
                }
                HUDIconButton(
                    symbol: store.isWindowLocked ? "lock.fill" : "lock.open",
                    helpText: store.isWindowLocked ? "位置已锁定（点击解锁拖拽）" : "点击锁定桌面位置",
                    isActive: store.isWindowLocked,
                    activeColor: .orange
                ) {
                    onToggleLock()
                }
                HUDIconButton(symbol: "rectangle.compress.vertical", helpText: "切换极简胶囊模式") {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        store.isCompactMode = true
                        store.save()
                    }
                    onResizeNeeded()
                }
                HUDIconButton(
                    symbol: "slider.horizontal.3",
                    helpText: "面板与每日提醒设置",
                    isActive: showSettingsDrawer,
                    activeColor: accent.primaryColor
                ) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        showSettingsDrawer.toggle()
                    }
                    onResizeNeeded()
                }
            }
        }
    }

    // MARK: - Hero Spotlight Card

    private func heroSpotlightCard(item: MilestoneItem, now: Date) -> some View {
        let accent = item.effectiveAccent(at: now)
        let days = item.daysRemaining(from: now)
        let workdays = item.workdaysRemaining(from: now)
        let hms = item.hmsComponents(from: now)
        let progress = item.progress(at: now)
        let urgency = item.urgencyState(at: now)

        return VStack(alignment: .leading, spacing: 11) {
            // Badge row
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    HStack(spacing: 4.5) {
                        Image(systemName: item.category.symbolName)
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("\(item.category.code) · \(item.category.title)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .tracking(0.8)
                    }
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(accent.primaryColor.opacity(0.16))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(accent.primaryColor.opacity(0.38), lineWidth: 0.75)
                    )
                    .foregroundStyle(accent.primaryColor)

                    Text(urgency.badgeText)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(Color.white.opacity(0.50))

                    Spacer()
                }
                .contentShape(Rectangle())
                .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))

                Button {
                    onOpenComposer(item)
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "pencil")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("编辑")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundStyle(Color.white.opacity(0.52))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule().fill(Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 11) {
                // Title & Subtitle
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .lineLimit(1)
                    }
                }

                // Giant Horological Readout + HMS Sub-Ticker
                HStack(alignment: .bottom, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if days < 0 {
                            Text("+")
                                .font(.system(size: 28, weight: .light, design: .monospaced))
                                .foregroundStyle(accent.primaryColor)
                        }
                        Text("\(abs(days))")
                            .font(.system(size: abs(days) >= 1000 ? 42 : 50, weight: .light, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.white, accent.primaryColor.opacity(0.92)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .shadow(color: accent.primaryColor.opacity(0.32), radius: 10, x: 0, y: 2)
                            .contentTransition(.numericText())

                        VStack(alignment: .leading, spacing: 1) {
                            Text(days < 0 ? "DAYS OVER" : "DAYS")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .tracking(1.2)
                                .foregroundStyle(accent.primaryColor.opacity(0.85))
                            Text(days < 0 ? "已超期天数" : (days == 0 ? "今日截止" : "剩余天数"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.58))
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 5) {
                        if store.showSecondsTicker {
                            HStack(spacing: 3) {
                                hmsDigitBox(value: hms.hours, label: "H", accent: accent)
                                Text(":")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color.white.opacity(0.35))
                                hmsDigitBox(value: hms.minutes, label: "M", accent: accent)
                                Text(":")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color.white.opacity(0.35))
                                hmsDigitBox(value: hms.seconds, label: "S", accent: accent)
                            }
                        }

                        Text("\(item.formattedTargetDate) \(item.formattedWeekday) · \(workdays) 工作日")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.52))
                    }
                }

                // 36-Segment Telemetry Bar + Anchor stats
                VStack(spacing: 5) {
                    SegmentedTelemetryBar(progress: progress, theme: accent, segments: 36, height: 5.5)

                    HStack {
                        Text("START \(DateFormatters.dotDate.string(from: item.startDate))")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.36))
                        Spacer()
                        Text(String(format: "ELAPSED %.1f%%", progress * 100))
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(accent.primaryColor.opacity(0.88))
                    }
                }
            }
            .contentShape(Rectangle())
            .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.primaryColor.opacity(0.11),
                            Color.white.opacity(0.025)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            accent.primaryColor.opacity(0.42),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        )
    }

    private func hmsDigitBox(value: Int, label: String, accent: ChronoTheme) -> some View {
        Text(String(format: "%02d", value))
            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(Color.white.opacity(0.90))
            .padding(.horizontal, 5)
            .padding(.vertical, 2.5)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(Color.white.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .strokeBorder(accent.primaryColor.opacity(0.24), lineWidth: 0.6)
            )
    }

    // MARK: - Secondary Milestones Matrix

    private func secondaryMatrixSection(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("MILESTONE MATRIX // 关键截止序列")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.44))
                Spacer()
                Text("\(store.activeMilestones.count) ACTIVE")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.36))
            }
            .padding(.horizontal, 2)

            VStack(spacing: 6) {
                ForEach(store.secondaryMilestones) { item in
                    MilestoneMatrixRow(
                        item: item,
                        now: now,
                        isConfirmingDelete: pendingDeleteID == item.id,
                        onPromote: {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.64)) {
                                store.promoteToHero(item.id)
                            }
                        },
                        onEdit: {
                            onOpenComposer(item)
                        },
                        onComplete: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                store.toggleCompleted(item.id)
                            }
                            onResizeNeeded()
                        },
                        onDeleteTap: {
                            if pendingDeleteID == item.id {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    store.delete(item.id)
                                    pendingDeleteID = nil
                                }
                                onResizeNeeded()
                            } else {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    pendingDeleteID = item.id
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                                    if pendingDeleteID == item.id {
                                        withAnimation { pendingDeleteID = nil }
                                    }
                                }
                            }
                        }
                    )
                }
            }
        }
    }

    // MARK: - Empty State

    private func emptyStateCard(accent: ChronoTheme) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "scope")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(accent.primaryColor)
            Text("尚无进行中的截止节点")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.white)
            Button {
                onOpenComposer(nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                    Text("创建首个高级倒计时节点")
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(accent.gradient))
                .foregroundStyle(Color.black.opacity(0.88))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    // MARK: - Inline Settings Drawer

    private func settingsInlineDrawer(accent: ChronoTheme, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("SYSTEM PREFERENCES // 仪表参数")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(accent.primaryColor)
                Spacer()
                Button("收起") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        showSettingsDrawer = false
                    }
                    onResizeNeeded()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.55))
            }

            HStack(spacing: 10) {
                Text("黑曜玻璃浓度")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.76))
                Slider(
                    value: Binding(
                        get: { store.glassOpacity },
                        set: { val in
                            store.glassOpacity = val
                            store.save()
                        }
                    ),
                    in: 0.62...0.97
                )
                .tint(accent.primaryColor)
                Text("\(Int(store.glassOpacity * 100))%")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .frame(width: 34, alignment: .trailing)
            }
            .background(DragExclusionOverlay())

            HStack(spacing: 14) {
                ChronoToggleSwitch(
                    title: "秒级实时跳字",
                    isOn: Binding(
                        get: { store.showSecondsTicker },
                        set: { v in store.showSecondsTicker = v; store.save() }
                    ),
                    accent: accent
                )

                Spacer()

                ChronoToggleSwitch(
                    title: "每日开电脑弹窗",
                    isOn: Binding(
                        get: { store.dailyPopupEnabled },
                        set: { v in store.dailyPopupEnabled = v; store.save() }
                    ),
                    accent: accent
                )
            }

            HStack(spacing: 8) {
                Button {
                    onShowBriefing()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                        Text("立即预览今日弹窗")
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(accent.primaryColor.opacity(0.18)))
                    .foregroundStyle(accent.primaryColor)
                }
                .buttonStyle(.plain)

                if !store.completedMilestones.isEmpty {
                    Button {
                        withAnimation { showCompletedArchive.toggle() }
                        onResizeNeeded()
                    } label: {
                        Text(showCompletedArchive ? "隐藏已归档 (\(store.completedMilestones.count))" : "查看已归档 (\(store.completedMilestones.count))")
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.07)))
                            .foregroundStyle(Color.white.opacity(0.72))
                    }
                    .buttonStyle(.plain)
                }
            }

            if showCompletedArchive && !store.completedMilestones.isEmpty {
                VStack(spacing: 4) {
                    ForEach(store.completedMilestones) { doneItem in
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green.opacity(0.8))
                                .font(.system(size: 11))
                            Text(doneItem.title)
                                .font(.system(size: 11))
                                .strikethrough()
                                .foregroundStyle(Color.white.opacity(0.55))
                            Spacer()
                            Button("恢复") {
                                store.toggleCompleted(doneItem.id)
                                onResizeNeeded()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(accent.primaryColor)

                            Button("删除") {
                                store.delete(doneItem.id)
                                onResizeNeeded()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.red.opacity(0.8))
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
        )
    }

    // MARK: - Footer Bar

    private func footerTelemetryBar(now: Date, accent: ChronoTheme) -> some View {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        let daysInYear = cal.range(of: .day, in: .year, for: now)?.count ?? 365
        let yearPct = Double(dayOfYear) / Double(daysInYear) * 100.0
        let weekOfYear = cal.component(.weekOfYear, from: now)

        return HStack {
            HStack {
                Text(String(format: "%d · W%02d · 年度进度 %.1f%%", cal.component(.year, from: now), weekOfYear, yearPct))
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.38))

                Spacer()
            }
            .contentShape(Rectangle())
            .overlay(WindowDragHandleOverlay(isDragEnabled: !store.isWindowLocked))

            Button {
                onOpenComposer(nil)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("新增截止日")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(accent.primaryColor)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(accent.primaryColor.opacity(0.13))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(accent.primaryColor.opacity(0.30), lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 1)
    }
}

// MARK: - Secondary Milestone Matrix Row

private struct MilestoneMatrixRow: View {
    let item: MilestoneItem
    let now: Date
    let isConfirmingDelete: Bool
    let onPromote: () -> Void
    let onEdit: () -> Void
    let onComplete: () -> Void
    let onDeleteTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        let accent = item.effectiveAccent(at: now)
        let days = item.daysRemaining(from: now)
        let workdays = item.workdaysRemaining(from: now)
        let progress = item.progress(at: now)

        HStack(spacing: 10) {
            // Left vertical luminous bar
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent.gradient)
                .frame(width: 3, height: 32)
                .shadow(color: accent.primaryColor.opacity(0.55), radius: 3)

            // Category Icon Box
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(accent.primaryColor.opacity(0.14))
                    .frame(width: 30, height: 30)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(accent.primaryColor.opacity(0.30), lineWidth: 0.7)
                    )
                Image(systemName: item.category.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accent.primaryColor)
            }

            // Center Info + Micro progress bar
            VStack(alignment: .leading, spacing: 3.5) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.93))
                        .lineLimit(1)

                    if !item.subtitle.isEmpty && !isHovered {
                        Text("· \(item.subtitle)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color.white.opacity(0.42))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 6) {
                    Text("\(item.formattedTargetDate) \(item.formattedWeekday) · \(workdays)工作日")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.46))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    Spacer(minLength: 4)

                    // Sleek micro progress track
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(accent.gradient)
                                .frame(width: max(geo.size.width * progress, 3))
                        }
                    }
                    .frame(width: 40, height: 3)
                }
            }

            Spacer(minLength: 4)

            // Right: Hover controls OR crisp Days readout + always-clickable Edit button
            if isHovered || isConfirmingDelete {
                HStack(spacing: 4) {
                    if !isConfirmingDelete {
                        rowMiniAction(symbol: "star.fill", help: "设为顶部主焦点", tint: accent.primaryColor, action: onPromote)
                        rowMiniAction(symbol: "pencil", help: "编辑截止日", tint: .white, action: onEdit)
                        rowMiniAction(symbol: "checkmark", help: "标记已完成", tint: .green, action: onComplete)
                    }
                    Button(action: onDeleteTap) {
                        Text(isConfirmingDelete ? "确认删除" : "✕")
                            .font(.system(size: isConfirmingDelete ? 10 : 10.5, weight: .semibold))
                            .foregroundStyle(isConfirmingDelete ? .white : Color.red.opacity(0.85))
                            .padding(.horizontal, isConfirmingDelete ? 7 : 6)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isConfirmingDelete ? Color.red.opacity(0.85) : Color.white.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 2.5) {
                        Text(days < 0 ? "+\(abs(days))" : "\(days)")
                            .font(.system(size: 20, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(days <= 7 ? accent.primaryColor : Color.white.opacity(0.94))
                        Text("天")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.48))
                    }

                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.46))
                            .frame(width: 22, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                            )
                    }
                    .buttonStyle(.plain)
                    .help("编辑此截止日")
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8.5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(isHovered ? 0.075 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isHovered ? accent.primaryColor.opacity(0.35) : Color.white.opacity(0.065),
                    lineWidth: 0.75
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture(count: 2) {
            onEdit()
        }
        .onTapGesture(count: 1) {
            onPromote()
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }

    private func rowMiniAction(symbol: String, help: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint.opacity(0.9))
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(Color.white.opacity(0.09))
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
