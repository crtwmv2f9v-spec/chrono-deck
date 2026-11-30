import AppKit
import SwiftUI

// MARK: - AppKit VisualEffect Backdrop

struct VisualEffectSurface: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        v.appearance = NSAppearance(named: .darkAqua)
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

// MARK: - Obsidian Liquid Glass Container

struct ObsidianGlassContainer<Content: View>: View {
    var accent: ChronoTheme
    var glassOpacity: Double = 0.88
    var cornerRadius: CGFloat = 22
    var showCornerTicks: Bool = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            // 1. Native macOS behind-window Gaussian refraction
            VisualEffectSurface(material: .hudWindow, blendingMode: .behindWindow)

            // 2. Deep carbon-obsidian base layer (stays high-contrast even over white/light wallpapers)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.045, green: 0.058, blue: 0.095).opacity(glassOpacity),
                            Color(red: 0.028, green: 0.036, blue: 0.062).opacity(min(glassOpacity + 0.06, 0.98))
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // 3. Subtle GPU Mesh / Radial luminous aura in top-right quadrant
            GeometryReader { geo in
                RadialGradient(
                    colors: [
                        accent.primaryColor.opacity(0.16),
                        accent.secondaryColor.opacity(0.05),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.85, y: 0.12),
                    startRadius: 8,
                    endRadius: max(geo.size.width * 0.78, 220)
                )
                .blendMode(.plusLighter)
            }

            // 4. Etched sapphire micro-dot reticle matrix (Retina crisp)
            EtchedReticlePattern()
                .opacity(0.035)
                .allowsHitTesting(false)

            // 5. Foreground content
            content()

            // 6. Specular chamfered hairline rim + subtle top edge sheen
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.32), location: 0.0),
                            .init(color: accent.primaryColor.opacity(0.38), location: 0.22),
                            .init(color: Color.white.opacity(0.09), location: 0.58),
                            .init(color: Color.white.opacity(0.05), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
                .allowsHitTesting(false)

            // 7. Precision aerospace corner brackets
            if showCornerTicks {
                PrecisionCornerBrackets(color: accent.primaryColor.opacity(0.45), inset: 8, arm: 7)
                    .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Etched Micro-Dot Reticle Canvas

struct EtchedReticlePattern: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 16
            let dotSize: CGFloat = 1.1
            var y: CGFloat = 10
            while y < size.height {
                var x: CGFloat = 10
                while x < size.width {
                    let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(.white))
                    x += spacing
                }
                y += spacing
            }
        }
    }
}

// MARK: - Precision Aerospace Corner Brackets

struct PrecisionCornerBrackets: View {
    var color: Color
    var inset: CGFloat = 8
    var arm: CGFloat = 7

    var body: some View {
        Canvas { context, size in
            var path = Path()
            let minX = inset
            let minY = inset
            let maxX = size.width - inset
            let maxY = size.height - inset

            // Top-left
            path.move(to: CGPoint(x: minX, y: minY + arm))
            path.addLine(to: CGPoint(x: minX, y: minY))
            path.addLine(to: CGPoint(x: minX + arm, y: minY))

            // Top-right
            path.move(to: CGPoint(x: maxX - arm, y: minY))
            path.addLine(to: CGPoint(x: maxX, y: minY))
            path.addLine(to: CGPoint(x: maxX, y: minY + arm))

            // Bottom-left
            path.move(to: CGPoint(x: minX, y: maxY - arm))
            path.addLine(to: CGPoint(x: minX, y: maxY))
            path.addLine(to: CGPoint(x: minX + arm, y: maxY))

            // Bottom-right
            path.move(to: CGPoint(x: maxX - arm, y: maxY))
            path.addLine(to: CGPoint(x: maxX, y: maxY))
            path.addLine(to: CGPoint(x: maxX, y: maxY - arm))

            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.0, lineCap: .square))
        }
    }
}

// MARK: - 36-Segment Precision Telemetry Progress Array

struct SegmentedTelemetryBar: View {
    var progress: Double
    var theme: ChronoTheme
    var segments: Int = 36
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 2.2
            let totalSpacing = spacing * CGFloat(segments - 1)
            let segWidth = max((geo.size.width - totalSpacing) / CGFloat(segments), 1.5)
            let activeCount = Int((min(max(progress, 0), 1.0) * Double(segments)).rounded())

            HStack(spacing: spacing) {
                ForEach(0..<segments, id: \.self) { idx in
                    let isLit = idx < activeCount
                    let isTip = idx == max(activeCount - 1, 0) && activeCount > 0
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(
                            isLit
                                ? (isTip ? Color.white : theme.primaryColor.opacity(0.45 + 0.55 * (Double(idx) / Double(max(segments - 1, 1)))))
                                : Color.white.opacity(0.08)
                        )
                        .frame(width: segWidth, height: height)
                        .shadow(color: isTip ? theme.primaryColor.opacity(0.85) : .clear, radius: 4, x: 0, y: 0)
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - 60-Tick Horological Orbital Dial (Used in Daily Briefing & Hero)

struct HorologicalOrbitalDial: View {
    var days: Int
    var progress: Double
    var theme: ChronoTheme
    var workdays: Int
    var size: CGFloat = 188

    var body: some View {
        ZStack {
            // Outer 60 fine horological ticks
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerR = min(canvasSize.width, canvasSize.height) / 2 - 4
                let totalTicks = 60
                let litTicks = Int((min(max(progress, 0), 1.0) * Double(totalTicks)).rounded())

                for i in 0..<totalTicks {
                    let angle = (Double(i) / Double(totalTicks)) * 2.0 * .pi - (.pi / 2.0)
                    let isMajor = i % 5 == 0
                    let tickLen: CGFloat = isMajor ? 8.5 : 4.5
                    let innerR = outerR - tickLen

                    let p1 = CGPoint(
                        x: center.x + innerR * CGFloat(cos(angle)),
                        y: center.y + innerR * CGFloat(sin(angle))
                    )
                    let p2 = CGPoint(
                        x: center.x + outerR * CGFloat(cos(angle)),
                        y: center.y + outerR * CGFloat(sin(angle))
                    )

                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)

                    let isLit = i <= litTicks
                    let strokeColor = isLit
                        ? theme.primaryColor.opacity(isMajor ? 0.95 : 0.65)
                        : Color.white.opacity(isMajor ? 0.20 : 0.08)

                    context.stroke(
                        path,
                        with: .color(strokeColor),
                        style: StrokeStyle(lineWidth: isMajor ? 1.5 : 1.0, lineCap: .round)
                    )
                }
            }

            // Inner glowing orbital track
            Circle()
                .stroke(Color.white.opacity(0.07), lineWidth: 3.5)
                .padding(20)

            let clampedProg = min(max(progress, 0.03), 1.0)
            Circle()
                .trim(from: 0.004, to: clampedProg)
                .stroke(
                    AngularGradient(
                        stops: [
                            .init(color: theme.secondaryColor.opacity(0.45), location: 0.0),
                            .init(color: theme.primaryColor, location: max(clampedProg * 0.78, 0.02)),
                            .init(color: Color.white, location: min(clampedProg, 0.995)),
                            .init(color: theme.secondaryColor.opacity(0.45), location: 1.0)
                        ],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: 3.8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(20)
                .shadow(color: theme.primaryColor.opacity(0.55), radius: 6)

            // Center readout
            VStack(spacing: 2) {
                Text(days < 0 ? "T + OVERDUE" : (days == 0 ? "T - ZERO" : "T - MINUS"))
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(theme.primaryColor.opacity(0.9))

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(abs(days))")
                        .font(.system(size: abs(days) >= 1000 ? 36 : 44, weight: .light, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.white, Color.white.opacity(0.84)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .contentTransition(.numericText())
                    Text("天")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.6))
                }

                Text(days > 0 ? "含 \(workdays) 工作日" : (days == 0 ? "今日收口节点" : "已越过截止日"))
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.48))
                    .padding(.top, 2)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Optical Liquid Glass Water-Droplet Primitives

struct LiquidDropletButtonStyle: ButtonStyle {
    var pressScaleX: CGFloat = 1.055
    var pressScaleY: CGFloat = 0.925

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(
                x: configuration.isPressed ? pressScaleX : 1.0,
                y: configuration.isPressed ? pressScaleY : 1.0
            )
            .brightness(configuration.isPressed ? 0.06 : 0.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.54), value: configuration.isPressed)
    }
}

struct LiquidDropletLens: View {
    var color: Color
    var cornerRadius: CGFloat = 9
    var filled: Bool = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: filled
                            ? [color.opacity(0.95), color.opacity(0.76)]
                            : [color.opacity(0.28), color.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            // Convex upper specular meniscus dome
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(filled ? 0.50 : 0.34), Color.white.opacity(0.05), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
                .padding(.horizontal, 2)
                .padding(.top, 1)
            // Lower caustic bounce + crisp refractive rim
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(filled ? 0.85 : 0.62),
                            color.opacity(filled ? 0.72 : 0.55),
                            color.opacity(0.32)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: filled ? 1.15 : 0.95
                )
        }
        .shadow(color: color.opacity(filled ? 0.45 : 0.30), radius: filled ? 8 : 6, y: 2)
    }
}

// MARK: - Subtle Glass Icon Button

struct HUDIconButton: View {
    var symbol: String
    var helpText: String
    var isActive: Bool = false
    var activeColor: Color = .cyan
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(
                    isActive
                        ? activeColor
                        : (isHovered ? Color.white : Color.white.opacity(0.58))
                )
                .frame(width: 24, height: 24)
                .background {
                    if isActive {
                        LiquidDropletLens(color: activeColor, cornerRadius: 7)
                    } else {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isHovered ? Color.white.opacity(0.12) : Color.white.opacity(0.03))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(Color.white.opacity(isHovered ? 0.24 : 0.06), lineWidth: 0.75)
                            )
                    }
                }
        }
        .buttonStyle(LiquidDropletButtonStyle(pressScaleX: 1.07, pressScaleY: 0.91))
        .help(helpText)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Bespoke Sci-Fi Liquid-Droplet Capsule Switch

struct ChronoToggleSwitch: View {
    var title: String
    @Binding var isOn: Bool
    var accent: ChronoTheme = .cryoCyan

    @State private var stretchKnob = false

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.09)) {
                stretchKnob = true
            }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.54)) {
                isOn.toggle()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.50)) {
                    stretchKnob = false
                }
            }
        } label: {
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.80))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? accent.primaryColor.opacity(0.30) : Color.white.opacity(0.09))
                        .frame(width: 31, height: 17)
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isOn ? accent.primaryColor.opacity(0.70) : Color.white.opacity(0.20),
                                    lineWidth: 0.85
                                )
                        )

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: isOn
                                    ? [Color.white.opacity(0.92), accent.primaryColor]
                                    : [Color.white.opacity(0.80), Color.white.opacity(0.48)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: stretchKnob ? 16 : 12, height: stretchKnob ? 9.5 : 12)
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.65), lineWidth: 0.6)
                        )
                        .padding(.horizontal, 2.4)
                        .shadow(color: isOn ? accent.primaryColor.opacity(0.82) : .clear, radius: 5)
                }
            }
        }
        .buttonStyle(LiquidDropletButtonStyle(pressScaleX: 1.04, pressScaleY: 0.94))
    }
}

