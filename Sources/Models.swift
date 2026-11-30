import Foundation
import SwiftUI

// MARK: - Jewel Accent Themes

enum ChronoTheme: String, Codable, CaseIterable, Identifiable {
    case cryoCyan
    case aetherViolet
    case solarAmber
    case bioEmerald
    case crimsonPulse
    case titaniumFrost

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cryoCyan: return "冰川青"
        case .aetherViolet: return "星云紫"
        case .solarAmber: return "琥珀金"
        case .bioEmerald: return "极光翠"
        case .crimsonPulse: return "脉冲绯"
        case .titaniumFrost: return "钛银白"
        }
    }

    var codeLabel: String {
        switch self {
        case .cryoCyan: return "CRYO"
        case .aetherViolet: return "AETHER"
        case .solarAmber: return "SOLAR"
        case .bioEmerald: return "EMERALD"
        case .crimsonPulse: return "PULSE"
        case .titaniumFrost: return "FROST"
        }
    }

    var primaryColor: Color {
        switch self {
        case .cryoCyan: return Color(red: 0.22, green: 0.78, blue: 0.98)       // #38C7FA
        case .aetherViolet: return Color(red: 0.66, green: 0.54, blue: 0.99)   // #A88AFA
        case .solarAmber: return Color(red: 0.98, green: 0.75, blue: 0.20)     // #FBBF33
        case .bioEmerald: return Color(red: 0.20, green: 0.84, blue: 0.62)     // #34D69E
        case .crimsonPulse: return Color(red: 0.98, green: 0.42, blue: 0.52)   // #FA6B85
        case .titaniumFrost: return Color(red: 0.86, green: 0.90, blue: 0.96)  // #DBE6F5
        }
    }

    var secondaryColor: Color {
        switch self {
        case .cryoCyan: return Color(red: 0.12, green: 0.55, blue: 0.96)
        case .aetherViolet: return Color(red: 0.45, green: 0.36, blue: 0.95)
        case .solarAmber: return Color(red: 0.96, green: 0.52, blue: 0.12)
        case .bioEmerald: return Color(red: 0.06, green: 0.65, blue: 0.52)
        case .crimsonPulse: return Color(red: 0.90, green: 0.22, blue: 0.38)
        case .titaniumFrost: return Color(red: 0.58, green: 0.66, blue: 0.78)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(
            colors: [primaryColor, secondaryColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Milestone Categories

enum MilestoneCategory: String, Codable, CaseIterable, Identifiable {
    case manuscript
    case career
    case postdoc
    case experiment
    case conference
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manuscript: return "论文初稿"
        case .career: return "求职窗口"
        case .postdoc: return "博后出站"
        case .experiment: return "实验节点"
        case .conference: return "学术会议"
        case .custom: return "关键节点"
        }
    }

    var code: String {
        switch self {
        case .manuscript: return "PAPER"
        case .career: return "CAREER"
        case .postdoc: return "EXIT"
        case .experiment: return "LAB"
        case .conference: return "CONF"
        case .custom: return "NODE"
        }
    }

    var symbolName: String {
        switch self {
        case .manuscript: return "doc.text.fill"
        case .career: return "briefcase.fill"
        case .postdoc: return "graduationcap.fill"
        case .experiment: return "waveform.path.ecg"
        case .conference: return "globe.americas.fill"
        case .custom: return "scope"
        }
    }

    var defaultTheme: ChronoTheme {
        switch self {
        case .manuscript: return .cryoCyan
        case .career: return .aetherViolet
        case .postdoc: return .solarAmber
        case .experiment: return .bioEmerald
        case .conference: return .titaniumFrost
        case .custom: return .cryoCyan
        }
    }
}

// MARK: - Urgency State

enum UrgencyState: Equatable {
    case overdue(Int)
    case today
    case critical
    case approaching
    case steady

    var badgeText: String {
        switch self {
        case .overdue(let d): return "已超期 \(d) 天"
        case .today: return "T-ZERO · 今日截止"
        case .critical: return "CRITICAL · 冲刺窗口"
        case .approaching: return "ACTIVE · 临近窗口"
        case .steady: return "T-MINUS · 巡航推进"
        }
    }
}

// MARK: - Milestone Item

struct MilestoneItem: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var subtitle: String
    var category: MilestoneCategory
    var theme: ChronoTheme
    var startDate: Date
    var targetDate: Date
    var isPinnedHero: Bool
    var isCompleted: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        title: String,
        subtitle: String = "",
        category: MilestoneCategory = .custom,
        theme: ChronoTheme? = nil,
        startDate: Date = Date(),
        targetDate: Date,
        isPinnedHero: Bool = false,
        isCompleted: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.theme = theme ?? category.defaultTheme
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.targetDate = Calendar.current.startOfDay(for: targetDate)
        self.isPinnedHero = isPinnedHero
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
    }

    func daysRemaining(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let d0 = cal.startOfDay(for: now)
        let d1 = cal.startOfDay(for: targetDate)
        return cal.dateComponents([.day], from: d0, to: d1).day ?? 0
    }

    func workdaysRemaining(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end = cal.startOfDay(for: targetDate)
        guard end > start else { return 0 }
        var count = 0
        var cursor = start
        // Cap iteration for very distant dates using exact week math
        let totalDays = cal.dateComponents([.day], from: start, to: end).day ?? 0
        let fullWeeks = totalDays / 7
        count += fullWeeks * 5
        if let remainderStart = cal.date(byAdding: .day, value: fullWeeks * 7, to: start) {
            cursor = remainderStart
            while cursor < end {
                let wd = cal.component(.weekday, from: cursor)
                if wd != 1 && wd != 7 {
                    count += 1
                }
                guard let next = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            }
        }
        return count
    }

    /// Exact HMS remaining to 23:59:59 of targetDate (so calendar day count and HMS match continuously)
    func hmsComponents(from now: Date = Date()) -> (hours: Int, minutes: Int, seconds: Int) {
        let cal = Calendar.current
        let startOfTarget = cal.startOfDay(for: targetDate)
        guard let endOfTarget = cal.date(bySettingHour: 23, minute: 59, second: 59, of: startOfTarget) else {
            return (0, 0, 0)
        }
        let delta = Int(abs(endOfTarget.timeIntervalSince(now)))
        let subDay = delta % 86400
        let h = subDay / 3600
        let m = (subDay % 3600) / 60
        let s = subDay % 60
        return (h, m, s)
    }

    func progress(at now: Date = Date()) -> Double {
        let cal = Calendar.current
        let s = cal.startOfDay(for: startDate).timeIntervalSince1970
        let endOfTarget = (cal.date(bySettingHour: 23, minute: 59, second: 59, of: targetDate) ?? targetDate).timeIntervalSince1970
        let current = now.timeIntervalSince1970
        let span = endOfTarget - s
        if span <= 86400 {
            return current >= endOfTarget ? 1.0 : 0.15
        }
        let ratio = (current - s) / span
        return min(max(ratio, 0.02), 1.0)
    }

    func urgencyState(at now: Date = Date()) -> UrgencyState {
        let d = daysRemaining(from: now)
        if d < 0 { return .overdue(abs(d)) }
        if d == 0 { return .today }
        if d <= 7 { return .critical }
        if d <= 30 { return .approaching }
        return .steady
    }

    func effectiveAccent(at now: Date = Date()) -> ChronoTheme {
        let d = daysRemaining(from: now)
        if d <= 3 && !isCompleted {
            return .crimsonPulse
        }
        return theme
    }

    var formattedTargetDate: String {
        DateFormatters.dotDate.string(from: targetDate)
    }

    var formattedWeekday: String {
        DateFormatters.chineseWeekday.string(from: targetDate)
    }
}

// MARK: - Cached Formatters

enum DateFormatters {
    static let dotDate: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    static let isoDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let chineseWeekday: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    static let fullHeaderClock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy.MM.dd · EEE · HH:mm:ss"
        return f
    }()

    static let briefingDateStamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy 年 MM 月 dd 日 · EEEE"
        return f
    }()
}

// MARK: - Natural Language Chrono Parser ("高级感智能指令解析")

struct ParsedChronoCommand: Equatable {
    var cleanTitle: String
    var detectedDate: Date?
    var matchedToken: String?
    var suggestedCategory: MilestoneCategory?
    var suggestedTheme: ChronoTheme?
}

enum NaturalChronoParser {
    static func parse(_ raw: String, now: Date = Date()) -> ParsedChronoCommand {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ParsedChronoCommand(cleanTitle: "", detectedDate: nil, matchedToken: nil, suggestedCategory: nil, suggestedTheme: nil)
        }

        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        var workingTitle = trimmed
        var foundDate: Date? = nil
        var matchedText: String? = nil

        // 1. Explicit YYYY[-./年]MM[-./月]DD[日]?
        if foundDate == nil,
           let match = firstMatch(pattern: #"(20\d{2})\s*[-./年]\s*(\d{1,2})\s*[-./月]\s*(\d{1,2})日?"#, in: trimmed),
           match.groups.count == 3,
           let y = Int(match.groups[0]),
           let m = Int(match.groups[1]),
           let d = Int(match.groups[2]),
           let dt = makeValidDate(year: y, month: m, day: d) {
            foundDate = dt
            matchedText = match.full
            workingTitle = removeSubstring(match.range, from: trimmed)
        }

        // 2. Year-Month shorthand: YYYY[-./年]MM月? (e.g. 2027-06, 2028年2月)
        if foundDate == nil,
           let match = firstMatch(pattern: #"(20\d{2})\s*[-./年]\s*(\d{1,2})月?"#, in: trimmed),
           match.groups.count == 2,
           let y = Int(match.groups[0]),
           let m = Int(match.groups[1]),
           let dt = makeValidDate(year: y, month: m, day: 1) {
            foundDate = dt
            matchedText = match.full
            workingTitle = removeSubstring(match.range, from: trimmed)
        }

        // 3. Month-Day shorthand: M月D日 or MM.DD / MM-DD
        if foundDate == nil,
           let match = firstMatch(pattern: #"(?<!\d)(\d{1,2})\s*月\s*(\d{1,2})[日号]?"#, in: trimmed),
           match.groups.count == 2,
           let m = Int(match.groups[0]),
           let d = Int(match.groups[1]) {
            var y = cal.component(.year, from: today)
            if let candidate = makeValidDate(year: y, month: m, day: d) {
                if candidate < today { y += 1 }
                if let finalDt = makeValidDate(year: y, month: m, day: d) {
                    foundDate = finalDt
                    matchedText = match.full
                    workingTitle = removeSubstring(match.range, from: trimmed)
                }
            }
        }

        // 4. Relative day offsets: +45d, +30天, 45天后, 30日后
        if foundDate == nil,
           let match = firstMatch(pattern: #"(?:\+\s*(\d{1,4})\s*(?:d|days?|天|日)?)|(?:(\d{1,4})\s*(?:天|日|days?)\s*(?:后|之后|内))"#, in: trimmed, caseInsensitive: true) {
            let numStr = !match.groups[0].isEmpty ? match.groups[0] : match.groups[1]
            if let offset = Int(numStr), let dt = cal.date(byAdding: .day, value: offset, to: today) {
                foundDate = dt
                matchedText = match.full
                workingTitle = removeSubstring(match.range, from: trimmed)
            }
        }

        // 5. Relative weeks / months / years: N周后, N个月后, N年后
        if foundDate == nil,
           let match = firstMatch(pattern: #"(\d{1,2})\s*(周|星期|个月|月|年)\s*(?:后|之后|内)"#, in: trimmed),
           match.groups.count == 2,
           let val = Int(match.groups[0]) {
            let unit = match.groups[1]
            var dt: Date? = nil
            if unit == "周" || unit == "星期" {
                dt = cal.date(byAdding: .day, value: val * 7, to: today)
            } else if unit == "个月" || unit == "月" {
                dt = cal.date(byAdding: .month, value: val, to: today)
            } else if unit == "年" {
                dt = cal.date(byAdding: .year, value: val, to: today)
            }
            if let dt {
                foundDate = dt
                matchedText = match.full
                workingTitle = removeSubstring(match.range, from: trimmed)
            }
        }

        // 6. Natural Chinese temporal phrases: 明天 / 后天 / 大后天 / 月底 / 年底 / 半年后 / 下周X
        if foundDate == nil {
            let keywords: [(String, () -> Date?)] = [
                ("大后天", { cal.date(byAdding: .day, value: 3, to: today) }),
                ("后天", { cal.date(byAdding: .day, value: 2, to: today) }),
                ("明天", { cal.date(byAdding: .day, value: 1, to: today) }),
                ("半年后", { cal.date(byAdding: .month, value: 6, to: today) }),
                ("月底", {
                    var comps = cal.dateComponents([.year, .month], from: today)
                    comps.month = (comps.month ?? 1) + 1
                    comps.day = 0
                    return cal.date(from: comps)
                }),
                ("年底", {
                    let y = cal.component(.year, from: today)
                    return makeValidDate(year: y, month: 12, day: 31)
                })
            ]
            for (kw, builder) in keywords {
                if let range = trimmed.range(of: kw), let dt = builder() {
                    foundDate = dt
                    matchedText = kw
                    workingTitle.removeSubrange(range)
                    break
                }
            }
        }

        let cleaned = workingTitle
            .replacingOccurrences(of: #"[\s·—\-:：]+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^[\s·—\-:：]+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let (cat, theme) = inferCategory(from: trimmed)
        return ParsedChronoCommand(
            cleanTitle: cleaned.isEmpty ? trimmed : cleaned,
            detectedDate: foundDate,
            matchedToken: matchedText,
            suggestedCategory: cat,
            suggestedTheme: theme
        )
    }

    private static func inferCategory(from text: String) -> (MilestoneCategory?, ChronoTheme?) {
        let lower = text.lowercased()
        if lower.contains("出站") || lower.contains("毕业") || lower.contains("答辩") || lower.contains("博后") {
            return (.postdoc, .solarAmber)
        }
        if lower.contains("工作") || lower.contains("求职") || lower.contains("教职") || lower.contains("面试") || lower.contains("简历") || lower.contains("offer") {
            return (.career, .aetherViolet)
        }
        if lower.contains("投") || lower.contains("稿") || lower.contains("文章") || lower.contains("论文") || lower.contains("paper") || lower.contains("manuscript") || lower.contains("acs") || lower.contains("nature") || lower.contains("bhj") {
            return (.manuscript, .cryoCyan)
        }
        if lower.contains("实验") || lower.contains("测试") || lower.contains("打印") || lower.contains("oect") || lower.contains("2pp") || lower.contains("器件") {
            return (.experiment, .bioEmerald)
        }
        if lower.contains("会议") || lower.contains("报告") || lower.contains("poster") || lower.contains("组会") || lower.contains("ppt") {
            return (.conference, .titaniumFrost)
        }
        return (nil, nil)
    }

    private static func makeValidDate(year: Int, month: Int, day: Int) -> Date? {
        guard (2020...2100).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        let cal = Calendar(identifier: .gregorian)
        guard let dt = cal.date(from: comps),
              cal.component(.month, from: dt) == month,
              cal.component(.day, from: dt) == day else {
            return nil
        }
        return Calendar.current.startOfDay(for: dt)
    }

    private struct RegexResult {
        let full: String
        let range: Range<String.Index>
        let groups: [String]
    }

    private static func firstMatch(pattern: String, in text: String, caseInsensitive: Bool = false) -> RegexResult? {
        var opts: NSRegularExpression.Options = []
        if caseInsensitive { opts.insert(.caseInsensitive) }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: opts) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = regex.firstMatch(in: text, options: [], range: nsRange),
              let fullRange = Range(m.range(at: 0), in: text) else { return nil }
        var groups: [String] = []
        for idx in 1..<m.numberOfRanges {
            let r = m.range(at: idx)
            if r.location != NSNotFound, let gr = Range(r, in: text) {
                groups.append(String(text[gr]))
            } else {
                groups.append("")
            }
        }
        return RegexResult(full: String(text[fullRange]), range: fullRange, groups: groups)
    }

    private static func removeSubstring(_ range: Range<String.Index>, from text: String) -> String {
        var copy = text
        copy.removeSubrange(range)
        return copy
    }
}

// MARK: - Persistent App State & Store

struct ChronoPersistedState: Codable {
    var milestones: [MilestoneItem]
    var desktopPinMode: Bool
    var isWindowLocked: Bool
    var isCompactMode: Bool
    var glassOpacity: Double
    var showSecondsTicker: Bool
    var dailyPopupEnabled: Bool
    var lastBriefingDate: String
    var snoozeUntilTimestamp: Double?
    var savedWindowOriginX: Double?
    var savedWindowOriginY: Double?
}

@MainActor
final class ChronoStore: ObservableObject {
    @Published var milestones: [MilestoneItem] = []
    @Published var desktopPinMode: Bool = true
    @Published var isWindowLocked: Bool = false
    @Published var isCompactMode: Bool = false
    @Published var glassOpacity: Double = 0.88
    @Published var showSecondsTicker: Bool = true
    @Published var dailyPopupEnabled: Bool = true
    @Published var isDesktopVisibleOnScreen: Bool = true
    @Published var lastBriefingDate: String = ""
    @Published var snoozeUntilTimestamp: Double? = nil

    var savedWindowOrigin: CGPoint? {
        get {
            guard let x = savedOriginX, let y = savedOriginY else { return nil }
            return CGPoint(x: x, y: y)
        }
        set {
            savedOriginX = newValue.map { Double($0.x) }
            savedOriginY = newValue.map { Double($0.y) }
            save()
        }
    }

    private var savedOriginX: Double?
    private var savedOriginY: Double?
    private let storageDirectory: URL
    private let stateFileURL: URL
    private let backupFileURL: URL

    init(customDirectory: URL? = nil) {
        if let customDirectory {
            storageDirectory = customDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            storageDirectory = appSupport.appendingPathComponent("ChronoDeck", isDirectory: true)
        }
        stateFileURL = storageDirectory.appendingPathComponent("state.json")
        backupFileURL = storageDirectory.appendingPathComponent("state.backup.json")
        try? FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        loadOrSeed()
    }

    var activeMilestones: [MilestoneItem] {
        milestones
            .filter { !$0.isCompleted }
            .sorted { a, b in
                if a.isPinnedHero != b.isPinnedHero { return a.isPinnedHero && !b.isPinnedHero }
                let da = a.daysRemaining()
                let db = b.daysRemaining()
                if da != db { return da < db }
                return a.sortOrder < b.sortOrder
            }
    }

    var completedMilestones: [MilestoneItem] {
        milestones.filter { $0.isCompleted }
    }

    var heroMilestone: MilestoneItem? {
        activeMilestones.first
    }

    var secondaryMilestones: [MilestoneItem] {
        Array(activeMilestones.dropFirst())
    }

    // MARK: - Mutations

    func upsert(_ item: MilestoneItem) {
        var updated = item
        if updated.isPinnedHero {
            for idx in milestones.indices {
                milestones[idx].isPinnedHero = false
            }
        }
        if let idx = milestones.firstIndex(where: { $0.id == updated.id }) {
            milestones[idx] = updated
        } else {
            updated.sortOrder = milestones.count
            if milestones.filter({ !$0.isCompleted }).isEmpty {
                updated.isPinnedHero = true
            }
            milestones.append(updated)
        }
        ensureHeroExists()
        save()
    }

    func promoteToHero(_ id: UUID) {
        for idx in milestones.indices {
            milestones[idx].isPinnedHero = (milestones[idx].id == id)
        }
        save()
    }

    func toggleCompleted(_ id: UUID) {
        guard let idx = milestones.firstIndex(where: { $0.id == id }) else { return }
        milestones[idx].isCompleted.toggle()
        if milestones[idx].isCompleted {
            milestones[idx].isPinnedHero = false
        }
        ensureHeroExists()
        save()
    }

    func delete(_ id: UUID) {
        milestones.removeAll { $0.id == id }
        ensureHeroExists()
        save()
    }

    func markDailyBriefingShown(on date: Date = Date()) {
        lastBriefingDate = DateFormatters.isoDay.string(from: date)
        snoozeUntilTimestamp = nil
        save()
    }

    func snoozeDailyBriefing(hours: Double = 2.0) {
        snoozeUntilTimestamp = Date().addingTimeInterval(hours * 3600).timeIntervalSince1970
        save()
    }

    func shouldTriggerDailyBriefing(now: Date = Date()) -> Bool {
        guard dailyPopupEnabled, !activeMilestones.isEmpty else { return false }
        let todayStr = DateFormatters.isoDay.string(from: now)
        if let snoozeUntil = snoozeUntilTimestamp {
            if now.timeIntervalSince1970 >= snoozeUntil {
                return true
            }
            return false
        }
        return lastBriefingDate != todayStr
    }

    private func ensureHeroExists() {
        let activeIndices = milestones.indices.filter { !milestones[$0].isCompleted }
        guard !activeIndices.isEmpty else { return }
        if !activeIndices.contains(where: { milestones[$0].isPinnedHero }) {
            let nearestIdx = activeIndices.min { a, b in
                milestones[a].daysRemaining() < milestones[b].daysRemaining()
            }!
            milestones[nearestIdx].isPinnedHero = true
        }
    }

    // MARK: - Persistence

    func loadOrSeed() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = try? Data(contentsOf: stateFileURL),
           let state = try? decoder.decode(ChronoPersistedState.self, from: data) {
            applyLoadedState(state)
            return
        }
        if let data = try? Data(contentsOf: backupFileURL),
           let state = try? decoder.decode(ChronoPersistedState.self, from: data) {
            applyLoadedState(state)
            return
        }

        milestones = Self.defaultSeededMilestones()
        save()
    }

    private func applyLoadedState(_ state: ChronoPersistedState) {
        self.milestones = state.milestones
        self.desktopPinMode = state.desktopPinMode
        self.isWindowLocked = state.isWindowLocked
        self.isCompactMode = state.isCompactMode
        self.glassOpacity = state.glassOpacity
        self.showSecondsTicker = state.showSecondsTicker
        self.dailyPopupEnabled = state.dailyPopupEnabled
        self.lastBriefingDate = state.lastBriefingDate
        self.snoozeUntilTimestamp = state.snoozeUntilTimestamp
        self.savedOriginX = state.savedWindowOriginX
        self.savedOriginY = state.savedWindowOriginY
        ensureHeroExists()
    }

    func save() {
        let state = ChronoPersistedState(
            milestones: milestones,
            desktopPinMode: desktopPinMode,
            isWindowLocked: isWindowLocked,
            isCompactMode: isCompactMode,
            glassOpacity: glassOpacity,
            showSecondsTicker: showSecondsTicker,
            dailyPopupEnabled: dailyPopupEnabled,
            lastBriefingDate: lastBriefingDate,
            snoozeUntilTimestamp: snoozeUntilTimestamp,
            savedWindowOriginX: savedOriginX,
            savedWindowOriginY: savedOriginY
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        if FileManager.default.fileExists(atPath: stateFileURL.path) {
            try? FileManager.default.removeItem(at: backupFileURL)
            try? FileManager.default.copyItem(at: stateFileURL, to: backupFileURL)
        }
        try? data.write(to: stateFileURL, options: .atomic)
    }

    static func defaultSeededMilestones() -> [MilestoneItem] {
        let cal = Calendar(identifier: .gregorian)
        func d(_ y: Int, _ m: Int, _ day: Int) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: day)) ?? Date()
        }
        return [
            MilestoneItem(
                title: "提交论文初稿",
                subtitle: "稿件图版与正文收口",
                category: .manuscript,
                theme: .cryoCyan,
                startDate: d(2026, 10, 1),
                targetDate: d(2027, 1, 15),
                isPinnedHero: true,
                sortOrder: 0
            ),
            MilestoneItem(
                title: "阶段汇报节点",
                subtitle: "中期进展汇总与材料提交",
                category: .conference,
                theme: .aetherViolet,
                startDate: d(2026, 11, 1),
                targetDate: d(2027, 5, 1),
                isPinnedHero: false,
                sortOrder: 1
            ),
            MilestoneItem(
                title: "项目结题答辩",
                subtitle: "结题报告与归档交接",
                category: .postdoc,
                theme: .solarAmber,
                startDate: d(2026, 9, 1),
                targetDate: d(2027, 12, 1),
                isPinnedHero: false,
                sortOrder: 2
            )
        ]
    }
}
