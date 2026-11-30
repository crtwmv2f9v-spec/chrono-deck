import AppKit
import SwiftUI

struct ComposerView: View {
    @ObservedObject var store: ChronoStore
    var editingItem: MilestoneItem?
    var fixedPreviewDate: Date? = nil
    var onSave: (MilestoneItem) -> Void
    var onDelete: ((UUID) -> Void)?
    var onCancel: () -> Void

    @State private var rawInput: String
    @State private var subtitle: String
    @State private var category: MilestoneCategory
    @State private var theme: ChronoTheme
    @State private var hasCustomTheme: Bool
    @State private var startDate: Date
    @State private var targetDate: Date
    @State private var isPinnedHero: Bool

    @State private var displayedYear: Int
    @State private var displayedMonth: Int
    @FocusState private var focusedField: ComposerField?
    @Namespace private var dropletNS

    private enum ComposerField: Hashable {
        case titleCommand
        case subtitle
    }

    init(
        store: ChronoStore,
        editingItem: MilestoneItem? = nil,
        fixedPreviewDate: Date? = nil,
        onSave: @escaping (MilestoneItem) -> Void,
        onDelete: ((UUID) -> Void)? = nil,
        onCancel: @escaping () -> Void
    ) {
        self.store = store
        self.editingItem = editingItem
        self.fixedPreviewDate = fixedPreviewDate
        self.onSave = onSave
        self.onDelete = onDelete
        self.onCancel = onCancel

        let now = fixedPreviewDate ?? Date()
        let cal = Calendar.current
        let defaultTarget = cal.date(byAdding: .day, value: 30, to: cal.startOfDay(for: now)) ?? now

        let initialTitle = editingItem?.title ?? ""
        let initialSub = editingItem?.subtitle ?? ""
        let initialCat = editingItem?.category ?? .manuscript
        let initialTheme = editingItem?.theme ?? .cryoCyan
        let initialStart = editingItem?.startDate ?? cal.startOfDay(for: now)
        let initialTarget = editingItem?.targetDate ?? defaultTarget
        let initialHero = editingItem?.isPinnedHero ?? false

        _rawInput = State(initialValue: initialTitle)
        _subtitle = State(initialValue: initialSub)
        _category = State(initialValue: initialCat)
        _theme = State(initialValue: initialTheme)
        _hasCustomTheme = State(initialValue: editingItem != nil)
        _startDate = State(initialValue: initialStart)
        _targetDate = State(initialValue: initialTarget)
        _isPinnedHero = State(initialValue: initialHero)
        _displayedYear = State(initialValue: cal.component(.year, from: initialTarget))
        _displayedMonth = State(initialValue: cal.component(.month, from: initialTarget))
    }

    private var nowDate: Date {
        fixedPreviewDate ?? Date()
    }

    private var parsedCommand: ParsedChronoCommand {
        NaturalChronoParser.parse(rawInput, now: nowDate)
    }

    var body: some View {
        ObsidianGlassContainer(
            accent: theme,
            glassOpacity: 0.94,
            cornerRadius: 24,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: 15) {
                headerBar
                luxuryCommandInputBar
                HStack(alignment: .top, spacing: 16) {
                    leftStudioColumn
                        .frame(width: 298)
                    rightMatrixCalendarColumn
                        .frame(maxWidth: .infinity)
                }
                footerActionStrip
            }
            .padding(20)
        }
        .frame(width: 688, height: 556)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                focusedField = .titleCommand
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(theme.primaryColor.opacity(0.18))
                        .frame(width: 24, height: 24)
                    Image(systemName: "sparkles")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(theme.primaryColor)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(editingItem == nil ? "CHRONO COMPOSER // 新建高级倒计时" : "CHRONO COMPOSER // 精密校准截止节点")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(Color.white.opacity(0.90))
                    Text("支持自然语言智能识期（如「提交论文初稿 2027-03-15」「答辩 +60天」）或右侧矩阵点选")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.white.opacity(0.46))
                }
            }

            Spacer()

            Button(action: onCancel) {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: - Luxury Smart Command Input Bar

    private var luxuryCommandInputBar: some View {
        let parsed = parsedCommand
        let isFocused = (focusedField == .titleCommand)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                Image(systemName: "command")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.primaryColor)

                TextField("输入事项标题，如：提交论文初稿 2027-03-15 / 阶段答辩 +60天", text: $rawInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(.white)
                    .focused($focusedField, equals: .titleCommand)
                    .onChange(of: rawInput) { _, newValue in
                        let result = NaturalChronoParser.parse(newValue, now: nowDate)
                        if !hasCustomTheme, let suggestedCat = result.suggestedCategory {
                            category = suggestedCat
                            if let suggestedTheme = result.suggestedTheme {
                                theme = suggestedTheme
                            }
                        }
                    }
                    .onSubmit {
                        if parsed.detectedDate != nil {
                            applyParsedCommand()
                        } else {
                            commitSave()
                        }
                    }

                if let detected = parsed.detectedDate {
                    let delta = Calendar.current.dateComponents(
                        [.day],
                        from: Calendar.current.startOfDay(for: nowDate),
                        to: Calendar.current.startOfDay(for: detected)
                    ).day ?? 0

                    Button(action: applyParsedCommand) {
                        HStack(spacing: 5) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("识期 \(DateFormatters.dotDate.string(from: detected)) (\(delta >= 0 ? "\(delta)天" : "超\(-delta)天")) · 套用")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        }
                        .padding(.horizontal, 9.5)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(theme.gradient)
                        )
                        .foregroundStyle(Color.black.opacity(0.88))
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(isFocused ? 0.08 : 0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isFocused ? theme.primaryColor.opacity(0.68) : Color.white.opacity(0.14),
                        lineWidth: isFocused ? 1.2 : 0.85
                    )
            )
            .shadow(color: isFocused ? theme.primaryColor.opacity(0.20) : .clear, radius: 10)
        }
    }

    private func applyParsedCommand() {
        let parsed = parsedCommand
        guard let dt = parsed.detectedDate else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            targetDate = dt
            displayedYear = Calendar.current.component(.year, from: dt)
            displayedMonth = Calendar.current.component(.month, from: dt)
            if !parsed.cleanTitle.isEmpty {
                rawInput = parsed.cleanTitle
            }
            if let cat = parsed.suggestedCategory {
                category = cat
                if !hasCustomTheme, let st = parsed.suggestedTheme {
                    theme = st
                }
            }
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
    }

    // MARK: - Left Studio Column

    private var leftStudioColumn: some View {
        let previewItem = buildDraftItem()
        let previewDays = previewItem.daysRemaining(from: nowDate)
        let previewWorkdays = previewItem.workdaysRemaining(from: nowDate)

        return VStack(alignment: .leading, spacing: 13) {
            // Subtitle field
            VStack(alignment: .leading, spacing: 5) {
                sectionMicroLabel("DELIVERABLE // 关键目标备注")
                TextField("选填：如 ACS Nano 初稿 / 教职简历投递", text: $subtitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white)
                    .focused($focusedField, equals: .subtitle)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
                    )
            }

            // Category 3x2 Matrix
            VStack(alignment: .leading, spacing: 6) {
                sectionMicroLabel("CATEGORY // 节点属性")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(MilestoneCategory.allCases) { cat in
                        let selected = (category == cat)
                        Button {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.60)) {
                                category = cat
                                if !hasCustomTheme {
                                    theme = cat.defaultTheme
                                }
                            }
                            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
                        } label: {
                            HStack(spacing: 4.5) {
                                Image(systemName: cat.symbolName)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(cat.title)
                                    .font(.system(size: 11, weight: selected ? .semibold : .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background {
                                if selected {
                                    LiquidDropletLens(color: theme.primaryColor, cornerRadius: 9)
                                        .matchedGeometryEffect(id: "catDroplet", in: dropletNS)
                                } else {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(Color.white.opacity(0.04))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
                                        )
                                }
                            }
                            .foregroundStyle(selected ? theme.primaryColor : Color.white.opacity(0.70))
                        }
                        .buttonStyle(LiquidDropletButtonStyle(pressScaleX: 1.05, pressScaleY: 0.92))
                    }
                }
            }

            // Jewel Theme Palette
            VStack(alignment: .leading, spacing: 6) {
                sectionMicroLabel("AURA SPECTRUM // 光感色域")
                HStack(spacing: 8) {
                    ForEach(ChronoTheme.allCases) { candidate in
                        let active = (theme == candidate)
                        Button {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.58)) {
                                theme = candidate
                                hasCustomTheme = true
                            }
                            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
                        } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    Circle()
                                        .fill(candidate.gradient)
                                        .overlay(
                                            Circle()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [Color.white.opacity(0.52), .clear],
                                                        startPoint: .top,
                                                        endPoint: .center
                                                    )
                                                )
                                                .padding(2)
                                        )
                                        .frame(width: 22, height: 22)
                                        .scaleEffect(active ? 1.08 : 1.0)
                                        .shadow(color: active ? candidate.primaryColor.opacity(0.72) : .clear, radius: 7)
                                    if active {
                                        Circle()
                                            .strokeBorder(Color.white.opacity(0.92), lineWidth: 1.7)
                                            .frame(width: 28, height: 28)
                                            .matchedGeometryEffect(id: "themeDroplet", in: dropletNS)
                                    }
                                }
                                Text(candidate.displayName)
                                    .font(.system(size: 9.5, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Color.white : Color.white.opacity(0.48))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(LiquidDropletButtonStyle(pressScaleX: 1.08, pressScaleY: 0.90))
                    }
                }
            }

            // Start Anchor & Hero Pin
            VStack(alignment: .leading, spacing: 6) {
                sectionMicroLabel("PROGRESS ANCHOR // 进度起点与主焦点")
                HStack(spacing: 5) {
                    startPresetButton("今日", date: Calendar.current.startOfDay(for: nowDate))
                    startPresetButton("月初", date: startOfCurrentMonth())
                    startPresetButton("年初", date: startOfCurrentYear())
                    Spacer(minLength: 6)
                    ChronoToggleSwitch(title: "设为焦点", isOn: $isPinnedHero, accent: theme)
                }
            }

            Spacer(minLength: 2)

            // Real-Time Horological Telemetry Preview Card
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(theme.gradient)
                    .frame(width: 3.5, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(previewItem.title.isEmpty ? "待命名截止节点" : previewItem.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(previewItem.formattedTargetDate) \(previewItem.formattedWeekday) · \(previewWorkdays)工作日")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.52))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(previewDays < 0 ? "+\(abs(previewDays))" : "\(previewDays)")
                        .font(.system(size: 24, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryColor)
                        .contentTransition(.numericText())
                    Text("天")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.58))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.primaryColor.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(theme.primaryColor.opacity(0.35), lineWidth: 0.85)
            )
        }
    }

    private func startPresetButton(_ label: String, date: Date) -> some View {
        let isSame = Calendar.current.isDate(startDate, inSameDayAs: date)
        return Button {
            startDate = date
        } label: {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 7.5)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSame ? theme.primaryColor.opacity(0.22) : Color.white.opacity(0.05))
                )
                .foregroundStyle(isSame ? theme.primaryColor : Color.white.opacity(0.62))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Right Bespoke Sci-Fi Matrix Calendar

    private var rightMatrixCalendarColumn: some View {
        let baseYear = Calendar.current.component(.year, from: nowDate)
        let quickYears = (0...4).map { baseYear + $0 }

        return VStack(alignment: .leading, spacing: 9) {
            // Year selector strip
            HStack(spacing: 4) {
                Button {
                    displayedYear -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)

                ForEach(quickYears, id: \.self) { yr in
                    let active = (displayedYear == yr)
                    Button {
                        withAnimation(.easeOut(duration: 0.14)) {
                            displayedYear = yr
                        }
                    } label: {
                        Text(String(yr))
                            .font(.system(size: 11, weight: active ? .bold : .medium, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(active ? theme.primaryColor.opacity(0.24) : Color.white.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(active ? theme.primaryColor.opacity(0.55) : Color.clear, lineWidth: 0.75)
                            )
                            .foregroundStyle(active ? theme.primaryColor : Color.white.opacity(0.62))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    displayedYear += 1
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)
            }

            // 12-Month tactile 6x2 grid
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 4) {
                ForEach(1...12, id: \.self) { m in
                    let active = (displayedMonth == m)
                    Button {
                        withAnimation(.easeOut(duration: 0.14)) {
                            displayedMonth = m
                        }
                    } label: {
                        Text("\(m)月")
                            .font(.system(size: 10.5, weight: active ? .semibold : .regular, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 3.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .fill(active ? Color.white.opacity(0.16) : Color.white.opacity(0.03))
                            )
                            .foregroundStyle(active ? Color.white : Color.white.opacity(0.54))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Weekday header (Mon -> Sun)
            let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
            HStack(spacing: 2) {
                ForEach(weekdays, id: \.self) { wd in
                    Text(wd)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.38))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 2)

            // Day Matrix (42 slots = 6 rows x 7 cols)
            let cells = buildCalendarCells(year: displayedYear, month: displayedMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, cellDate in
                    if let dt = cellDate {
                        dayCellButton(for: dt)
                    } else {
                        Color.clear.frame(height: 27)
                    }
                }
            }

            // Quick Horizon Offset Chips
            HStack(spacing: 4) {
                ForEach([("7天", 7), ("14天", 14), ("30天", 30), ("60天", 60), ("90天", 90), ("半年", 182), ("1年", 365)], id: \.0) { label, days in
                    Button {
                        jumpHorizon(days: days)
                    } label: {
                        Text("+\(label)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.white.opacity(0.055))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.65)
                            )
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color.white.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.8)
        )
    }

    private func dayCellButton(for dt: Date) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: nowDate)
        let isSelected = cal.isDate(dt, inSameDayAs: targetDate)
        let isToday = cal.isDate(dt, inSameDayAs: today)
        let isInCorridor = dt > today && dt < targetDate
        let isPast = dt < today
        let dayNum = cal.component(.day, from: dt)

        return Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.60)) {
                targetDate = dt
            }
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
        } label: {
            ZStack(alignment: .bottom) {
                if isSelected {
                    LiquidDropletLens(color: theme.primaryColor, cornerRadius: 8, filled: true)
                        .matchedGeometryEffect(id: "dayDroplet", in: dropletNS)
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            isInCorridor
                                ? AnyShapeStyle(theme.primaryColor.opacity(0.09))
                                : AnyShapeStyle(Color.white.opacity(isToday ? 0.09 : 0.0))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    isToday ? theme.primaryColor.opacity(0.55) : Color.clear,
                                    lineWidth: 0.8
                                )
                        )
                }

                Text("\(dayNum)")
                    .font(.system(size: 11.5, weight: isSelected ? .bold : (isToday ? .semibold : .regular), design: .monospaced))
                    .foregroundStyle(
                        isSelected
                            ? Color.black.opacity(0.92)
                            : (isPast ? Color.white.opacity(0.26) : Color.white.opacity(0.88))
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if isToday && !isSelected {
                    Circle()
                        .fill(theme.primaryColor)
                        .frame(width: 3.5, height: 3.5)
                        .padding(.bottom, 2.5)
                }
            }
            .frame(height: 27)
        }
        .buttonStyle(LiquidDropletButtonStyle(pressScaleX: 1.07, pressScaleY: 0.90))
    }

    // MARK: - Footer Action Strip

    private var footerActionStrip: some View {
        HStack {
            if let editingItem, let onDelete {
                Button {
                    onDelete(editingItem.id)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                        Text("删除此截止节点")
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.red.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.12)))
                }
                .buttonStyle(.plain)
            } else {
                Text("快捷键：ESC 取消  ·  ⌘↩ 锁定并写入桌面")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.38))
            }

            Spacer()

            Button("取消", action: onCancel)
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.66))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                )

            Button(action: commitSave) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(editingItem == nil ? "锁定截止日 · LOCK IN" : "保存节点变更 · UPDATE")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundStyle(Color.black.opacity(0.90))
                .padding(.horizontal, 18)
                .padding(.vertical, 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(theme.gradient)
                )
                .shadow(color: theme.primaryColor.opacity(0.45), radius: 10, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: [.command])
        }
    }

    // MARK: - Helpers

    private func sectionMicroLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(1.1)
            .foregroundStyle(Color.white.opacity(0.44))
    }

    private func jumpHorizon(days: Int) {
        let cal = Calendar.current
        guard let dt = cal.date(byAdding: .day, value: days, to: cal.startOfDay(for: nowDate)) else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            targetDate = dt
            displayedYear = cal.component(.year, from: dt)
            displayedMonth = cal.component(.month, from: dt)
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
    }

    private func buildCalendarCells(year: Int, month: Int) -> [Date?] {
        let cal = Calendar(identifier: .gregorian)
        guard let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let dayRange = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return Array(repeating: nil, count: 42)
        }
        // Gregorian weekday: 1 = Sun, 2 = Mon ... 7 = Sat -> convert to Mon=0 ... Sun=6
        let rawWeekday = cal.component(.weekday, from: firstOfMonth)
        let leadingEmpty = (rawWeekday + 5) % 7

        var cells: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for day in dayRange {
            if let dt = cal.date(from: DateComponents(year: year, month: month, day: day)) {
                cells.append(Calendar.current.startOfDay(for: dt))
            }
        }
        while cells.count < 42 {
            cells.append(nil)
        }
        return cells
    }

    private func startOfCurrentMonth() -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: nowDate)
        return cal.date(from: comps) ?? cal.startOfDay(for: nowDate)
    }

    private func startOfCurrentYear() -> Date {
        let cal = Calendar.current
        let yr = cal.component(.year, from: nowDate)
        return cal.date(from: DateComponents(year: yr, month: 1, day: 1)) ?? cal.startOfDay(for: nowDate)
    }

    private func buildDraftItem() -> MilestoneItem {
        let parsed = parsedCommand
        let finalTitle: String
        if !parsed.cleanTitle.isEmpty && parsed.detectedDate != nil {
            finalTitle = parsed.cleanTitle
        } else {
            finalTitle = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return MilestoneItem(
            id: editingItem?.id ?? UUID(),
            title: finalTitle,
            subtitle: subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            theme: theme,
            startDate: startDate,
            targetDate: targetDate,
            isPinnedHero: isPinnedHero,
            isCompleted: editingItem?.isCompleted ?? false,
            sortOrder: editingItem?.sortOrder ?? store.milestones.count
        )
    }

    private func commitSave() {
        var finalTarget = targetDate
        var finalTitle = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = parsedCommand
        if let autoDate = parsed.detectedDate {
            if editingItem == nil {
                let default30 = Calendar.current.date(byAdding: .day, value: 30, to: Calendar.current.startOfDay(for: nowDate))
                if let default30, Calendar.current.isDate(targetDate, inSameDayAs: default30) {
                    finalTarget = autoDate
                    if !parsed.cleanTitle.isEmpty {
                        finalTitle = parsed.cleanTitle
                    }
                }
            } else if let orig = editingItem, orig.title != finalTitle, Calendar.current.isDate(targetDate, inSameDayAs: orig.targetDate) {
                finalTarget = autoDate
                if !parsed.cleanTitle.isEmpty {
                    finalTitle = parsed.cleanTitle
                }
            }
        }
        if finalTitle.isEmpty {
            finalTitle = category.title
        }
        let item = MilestoneItem(
            id: editingItem?.id ?? UUID(),
            title: finalTitle,
            subtitle: subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            theme: theme,
            startDate: min(startDate, finalTarget),
            targetDate: finalTarget,
            isPinnedHero: isPinnedHero,
            isCompleted: editingItem?.isCompleted ?? false,
            sortOrder: editingItem?.sortOrder ?? store.milestones.count
        )
        onSave(item)
    }
}
