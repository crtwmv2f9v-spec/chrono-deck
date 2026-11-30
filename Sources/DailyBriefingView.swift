import AppKit
import SwiftUI

struct DailyBriefingView: View {
    @ObservedObject var store: ChronoStore
    var fixedPreviewDate: Date? = nil
    var onAcknowledge: () -> Void
    var onSnooze: () -> Void
    var onOpenComposer: () -> Void

    private var nowDate: Date {
        fixedPreviewDate ?? Date()
    }

    var body: some View {
        let hero = store.heroMilestone
        let accent = hero?.effectiveAccent(at: nowDate) ?? .cryoCyan

        ObsidianGlassContainer(
            accent: accent,
            glassOpacity: 0.94,
            cornerRadius: 26,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: 18) {
                topBanner(accent: accent)

                HStack(alignment: .center, spacing: 22) {
                    if let hero {
                        leftHeroDialPanel(hero: hero, accent: accent)
                            .frame(width: 228)
                    }

                    rightTimelineMatrix(accent: accent)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                bottomCommandBar(accent: accent)
            }
            .padding(24)
        }
        .frame(width: 708, height: 472)
    }

    // MARK: - Top Banner

    private func topBanner(accent: ChronoTheme) -> some View {
        let hour = Calendar.current.component(.hour, from: nowDate)
        let greeting: String = {
            if hour < 12 { return "早安 · 今日关键里程碑已校准" }
            if hour < 18 { return "午安 · 今日关键里程碑已校准" }
            return "晚安 · 今日关键里程碑已校准"
        }()

        return HStack(alignment: .center) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(accent.primaryColor.opacity(0.18))
                        .frame(width: 34, height: 34)
                    Image(systemName: "bolt.badge.clock.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(accent.primaryColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("DAILY CHRONO BRIEFING // 今日开启电脑倒计时提醒")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(accent.primaryColor)

                    Text(greeting)
                        .font(.system(size: 17.5, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }

            Spacer()

            Text(DateFormatters.briefingDateStamp.string(from: nowDate))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.75))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.06))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.75)
                )
        }
    }

    // MARK: - Left Orbital Hero Panel

    private func leftHeroDialPanel(hero: MilestoneItem, accent: ChronoTheme) -> some View {
        let days = hero.daysRemaining(from: nowDate)
        let workdays = hero.workdaysRemaining(from: nowDate)
        let progress = hero.progress(at: nowDate)

        return VStack(spacing: 12) {
            HorologicalOrbitalDial(
                days: days,
                progress: progress,
                theme: accent,
                workdays: workdays,
                size: 186
            )

            VStack(spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: hero.category.symbolName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accent.primaryColor)
                    Text(hero.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Text("目标日 \(hero.formattedTargetDate) \(hero.formattedWeekday)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.50))

                if !hero.subtitle.isEmpty {
                    Text(hero.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.white.opacity(0.42))
                        .lineLimit(1)
                        .padding(.top, 1)
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.primaryColor.opacity(0.10),
                            Color.white.opacity(0.02)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(accent.primaryColor.opacity(0.32), lineWidth: 0.85)
        )
    }

    // MARK: - Right Full Timeline Matrix

    private func rightTimelineMatrix(accent: ChronoTheme) -> some View {
        let items = store.activeMilestones

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DEADLINE TELEMETRY // 全序列倒计时总览")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(Color.white.opacity(0.46))
                Spacer()
                Text("共 \(items.count) 项追踪中")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.42))
            }

            if items.count <= 4 {
                VStack(spacing: 9) {
                    ForEach(items) { item in
                        briefingRow(item: item)
                    }
                }
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(items) { item in
                            briefingRow(item: item)
                        }
                    }
                }
            }

            if let nearest = items.min(by: { $0.daysRemaining(from: nowDate) < $1.daysRemaining(from: nowDate) }) {
                let d = nearest.daysRemaining(from: nowDate)
                let wd = nearest.workdaysRemaining(from: nowDate)
                HStack(spacing: 7) {
                    Image(systemName: "scope")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(accent.primaryColor)
                    Text(
                        d > 0
                            ? "最近节点「\(nearest.title)」距今还有 \(d) 天（约 \(wd) 个工作日）"
                            : (d == 0 ? "「\(nearest.title)」今日到期，请优先收口核心交付" : "「\(nearest.title)」已越过原定截止日 \(abs(d)) 天")
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.80))
                    .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accent.primaryColor.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(accent.primaryColor.opacity(0.26), lineWidth: 0.7)
                )
            }
        }
    }

    private func briefingRow(item: MilestoneItem) -> some View {
        let rowAccent = item.effectiveAccent(at: nowDate)
        let days = item.daysRemaining(from: nowDate)
        let workdays = item.workdaysRemaining(from: nowDate)
        let progress = item.progress(at: nowDate)

        return HStack(spacing: 11) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(rowAccent.gradient)
                .frame(width: 3.5, height: 36)

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(rowAccent.primaryColor.opacity(0.15))
                    .frame(width: 32, height: 32)
                Image(systemName: item.category.symbolName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(rowAccent.primaryColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if item.isPinnedHero {
                        Text("HERO")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(rowAccent.primaryColor.opacity(0.2)))
                            .foregroundStyle(rowAccent.primaryColor)
                    }
                }

                HStack(spacing: 8) {
                    Text("\(item.formattedTargetDate) \(item.formattedWeekday) · \(workdays)工作日")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.48))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    Spacer(minLength: 4)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(rowAccent.gradient)
                                .frame(width: max(geo.size.width * progress, 4))
                        }
                    }
                    .frame(width: 54, height: 3.5)
                }
            }

            Spacer()

            HStack(alignment: .firstTextBaseline, spacing: 2.5) {
                Text(days < 0 ? "+\(abs(days))" : "\(days)")
                    .font(.system(size: 22, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(rowAccent.primaryColor)
                Text("天")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.55))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9.5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.75)
        )
    }

    // MARK: - Bottom Command Bar

    private func bottomCommandBar(accent: ChronoTheme) -> some View {
        HStack(spacing: 10) {
            Button(action: onOpenComposer) {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle")
                    Text("新增 / 调整截止日")
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.78))
                .padding(.horizontal, 13)
                .padding(.vertical, 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                )
            }
            .buttonStyle(.plain)

            Button(action: onSnooze) {
                HStack(spacing: 5) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text("2 小时后再提醒")
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.68))
                .padding(.horizontal, 13)
                .padding(.vertical, 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                )
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: onAcknowledge) {
                HStack(spacing: 7) {
                    Text("知悉，开启今日推进")
                        .font(.system(size: 13, weight: .bold))
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.90))
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(accent.gradient)
                )
                .shadow(color: accent.primaryColor.opacity(0.48), radius: 12, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
    }
}
