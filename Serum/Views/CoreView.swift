import SwiftUI

/// Uygulamanin imza objesi. Parlaklik tahmini seviyeyi, halka bir sonraki doza kalan sureyi gosterir.
/// Doz gunu bir saniye basili tutularak kayit yapilir.
struct CoreView: View {
    /// 0...1. Bos ise seviye tahmini yoktur, cekirdek sabit los kalir.
    let level: Double?
    /// 0...1. Bir onceki dozdan sonraki doza kadar gecen surenin orani.
    let ringProgress: Double
    let canLog: Bool
    var colors: PhaseColors = Phase.rise.colors
    /// Dis halkanin capi. Kisa ekranlarda kucultulur.
    var size: CGFloat = 300
    let label: String
    let hint: String
    let onLog: () -> Void

    /// Kure icindeki yazi Dynamic Type ile buyur, ama kureden tasmasin diye sinirli.
    @ScaledMetric(relativeTo: .title2) private var textScale: CGFloat = 1
    @State private var charge: Double = 0
    @State private var pulse = false
    @State private var logCount = 0

    private var fill: Double {
        max(level ?? 0.15, charge)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.line, lineWidth: 6)
            Circle()
                .trim(from: 0, to: canLog ? charge : ringProgress)
                .stroke(colors.main, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))

            Circle()
                .fill(Theme.coreBase)
                .padding(size * 0.127)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [colors.highlight, colors.main, colors.shade],
                        center: UnitPoint(x: 0.36, y: 0.30),
                        startRadius: 0,
                        endRadius: size / 2
                    )
                )
                .padding(size * 0.127)
                // Dusuk seviyede de limon kalsin: taban parlakligi yuksek, seviye ustune eklenir.
                .opacity(0.55 + 0.45 * fill)
                .shadow(color: colors.main.opacity(0.4 * fill), radius: 18 + 40 * fill)

            VStack(spacing: 4) {
                Text(label)
                    .font(Theme.display(CoreView.labelSize(diameter: size, scale: textScale)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(hint)
                    .font(Theme.label(CoreView.hintSize(diameter: size, scale: textScale)))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
            }
            // Ic dairenin icinde kalir: kure capinin ~%62'si.
            .frame(maxWidth: size * 0.62)
            .foregroundStyle(fill < 0.3 ? Color.white : Theme.onAccent)
        }
        .frame(width: size, height: size)
        .scaleEffect(pulse ? 1.03 : 1)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: 1.0, maximumDistance: 60) {
            guard canLog else { return }
            logCount += 1
            charge = 0
            onLog()
        } onPressingChanged: { pressing in
            guard canLog else { return }
            withAnimation(pressing ? .linear(duration: 1.0) : .easeOut(duration: 0.25)) {
                charge = pressing ? 1 : 0
            }
        }
        .sensoryFeedback(.success, trigger: logCount)
        .onAppear {
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("core")
        .accessibilityLabel(canLog ? "Dozu kaydet" : "\(label), \(hint)")
        .accessibilityHint(canLog ? String(localized: "Kaydetmek için basılı tut") : "")
        .accessibilityAddTraits(canLog ? .isButton : [])
        .accessibilityAction {
            if canLog { onLog() }
        }
    }

    /// Buyuk yazi carpani: etiket en fazla 1,5x, ipucu en fazla 1,8x buyur.
    static let maxLabelScale: CGFloat = 1.5
    static let maxHintScale: CGFloat = 1.8

    static func labelSize(diameter: CGFloat, scale: CGFloat) -> CGFloat {
        diameter * 0.133 * min(max(scale, 1), maxLabelScale)
    }

    static func hintSize(diameter: CGFloat, scale: CGFloat) -> CGFloat {
        max(11, diameter * 0.043) * min(max(scale, 1), maxHintScale)
    }
}
