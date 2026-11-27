import SwiftUI

/// Kalem tiklamasi ve flakon birim hesabi. Sayilari kullanici girer.
struct PenCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var doseText = ""
    @State private var concentrationText = ""
    @State private var volumeText = ""
    @State private var clickText = ""
    @State private var mgPerClickText = ""

    private var dose: Double? { parse(doseText) }
    private var concentration: Double? { parse(concentrationText) }
    private var volume: Double? { parse(volumeText) }
    private var clicks: Int? { Int(clickText.trimmingCharacters(in: .whitespaces)) }
    private var mgPerClick: Double? { parse(mgPerClickText) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("HESAP")
                    .font(Theme.label())
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Kalem ve flakon")
                    .font(Theme.display(36))

                field("Doz (mg)", text: $doseText, id: "calcDose")
                field("Derişim (mg/mL)", text: $concentrationText, id: "calcConcentration")
                field("Flakonda kalan (mL)", text: $volumeText, id: "calcVolume")

                if let dose, let concentration, let units = PenMath.unitsToDraw(doseMg: dose, concentrationMgPerMl: concentration) {
                    result("Çekilecek", PenMath.format(units) + " birim")
                    if let ml = PenMath.volumeMl(doseMg: dose, concentrationMgPerMl: concentration) {
                        result("Hacim", PenMath.format(ml) + " mL")
                    }
                    if let volume, let left = PenMath.dosesRemaining(volumeMl: volume, concentrationMgPerMl: concentration, doseMg: dose) {
                        result("Kalan doz", PenMath.format(left))
                    }
                }

                Text("KALEM TIKLAMASI")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
                field("Tık sayısı", text: $clickText, id: "calcClicks")
                field("Tık başına mg", text: $mgPerClickText, id: "calcMgPerClick")
                if let clicks, let mgPerClick, let total = PenMath.doseFromClicks(clicks: clicks, mgPerClick: mgPerClick) {
                    result("Tıkların dozu", PenMath.format(total) + " mg")
                }
                if let dose, let mgPerClick, let whole = PenMath.wholeClicks(doseMg: dose, mgPerClick: mgPerClick) {
                    result("Bu doz için tık", "\(whole)")
                }

                Text("Hesap, senin yazdığın sayılardan yapılır. U-100 enjektörde 1 mL = 100 birim varsayılır. Ölçüm değildir. Serum doz önermez.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
    }

    private func field(_ title: String, text: Binding<String>, id: String) -> some View {
        TextField(title, text: text)
            .keyboardType(.decimalPad)
            .textFieldStyle(SerumFieldStyle())
            .accessibilityLabel(title)
            .accessibilityIdentifier(id)
    }

    private func result(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .serumText(14)
                .foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .semibold))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }

    private func parse(_ text: String) -> Double? {
        guard let value = Money.parse(text), value > 0 else { return nil }
        return value
    }
}

extension PenMath {
    static func format(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "tr_TR")).precision(.fractionLength(0...2)))
    }
}
