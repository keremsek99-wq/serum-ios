import SwiftUI
import SwiftData

/// Maliyet ve stok modulu. Harcama kullanicinin girdigi kutu fiyatlarindan, stok doz kayitlarindan hesaplanir.
struct CostView: View {
    let medication: Medication

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SupplyBox.date) private var boxes: [SupplyBox]
    @Query(sort: \DoseLog.date) private var doses: [DoseLog]

    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]

    @State private var saveFailed = false
    @State private var reminderStatus: Reminders.Status?
    @State private var nextReminder: Date?
    @State private var priceText = ""
    @State private var vialCount = 1
    @State private var dosesPerPen = 4
    /// Kalem veya flakon. Ilac adina gore saklanir; Turkiye'de Mounjaro icin varsayilan flakondur.
    @State private var unit = StockUnit.pen

    private var total: Double { boxes.reduce(0) { $0 + $1.pricePaid } }
    private var totalVials: Int { boxes.reduce(0) { $0 + $1.vialCount } }
    private var remaining: Int? { Stock.remaining(boxes: boxes, doses: doses) }
    private var stockUnit: String { unit }
    private var isInjection: Bool { MedicationPreset.matching(name: medication.name)?.route != .oral }
    @AppStorage(Currency.storageKey) private var currencyCode = Currency.TRY.rawValue
    private var parsedPrice: Double? { Money.parse(priceText) }

    private func reminderLine(_ status: Reminders.Status) -> String {
        guard case .on = status, let nextReminder else { return status.text }
        let when = nextReminder.formatted(.dateTime.day(.twoDigits).month(.twoDigits).hour().minute())
        return String(localized: "\(status.text) Sıradaki: \(when).")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("MALİYET VE STOK")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 32)

                Text("BUGÜNE KADAR HARCANAN")
                    .serumLabel(11)
                    .kerning(1)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 20)
                Text(Money.format(total))
                    .serumDisplay(56)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, 4)
                if totalVials > 0 {
                    Text("\(boxes.count) kutu · doz başına \(Money.format(total / Double(totalVials)))")
                        .serumText(14)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 6)
                }

                if let remaining {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("KALAN STOK")
                                .serumLabel(11)
                                .foregroundStyle(Theme.muted)
                            Spacer()
                            Text(Stock.count(remaining, unit: stockUnit))
                                .serumLabel(12)
                        }
                        HStack(spacing: 8) {
                            ForEach(0..<min(max(remaining, 4), 8), id: \.self) { index in
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(index < remaining ? Theme.accentFill : Theme.line)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(index < remaining ? Theme.accentFill : Theme.line, lineWidth: 2)
                                    )
                                    .frame(height: 52)
                            }
                        }
                        .accessibilityHidden(true)
                        Text(Stock.reminder(remaining: remaining, intervalDays: medication.intervalDays, unit: stockUnit))
                            .serumText(13)
                            .foregroundStyle(Theme.ink.opacity(0.85))
                    }
                    .padding(16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.top, 20)
                }

                if !boxes.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(Array(boxes.enumerated()), id: \.element.persistentModelID) { index, box in
                            HStack {
                                Text("\(index + 1). kutu · \(DoseAmount.display(box.doseText)) · \(Stock.count(box.vialCount, unit: stockUnit))")
                                    .foregroundStyle(Theme.muted)
                                Spacer()
                                Text(Money.format(box.pricePaid))
                                    .fontWeight(.semibold)
                            }
                            .serumText(14)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding(.top, 12)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("KUTU EKLE")
                        .serumLabel(11)
                        .foregroundStyle(Theme.muted)
                    TextField(String(localized: "Ödenen tutar (\(Currency(code: currencyCode).unit))"), text: $priceText)
                        .keyboardType(.decimalPad)
                        .serumText(16)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityLabel("Ödenen tutar")
                        .accessibilityIdentifier("priceField")
                    if isInjection {
                        // Turkiye'de Mounjaro flakon, Ozempic kalem: birimi kullanici secer.
                        Picker("Birim", selection: $unit) {
                            Text("Kalem").tag(StockUnit.pen)
                            Text("Flakon").tag(StockUnit.vial)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("stockUnitPicker")
                    }
                    Stepper(unit == StockUnit.vial ? String(localized: "Flakon sayısı \(vialCount)") : String(localized: "Kalem sayısı \(vialCount)"), value: $vialCount, in: 1...60)
                        .serumText(14, weight: .semibold)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    if unit == StockUnit.pen {
                        Stepper("Kalemde \(dosesPerPen) doz", value: $dosesPerPen, in: 1...12)
                            .serumText(14, weight: .semibold)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 56)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    Button("Kutuyu kaydet") {
                        guard let price = parsedPrice else { return }
                        let perUnit = unit == StockUnit.pen ? dosesPerPen : 1
                        context.insert(SupplyBox(doseText: medication.doseText, vialCount: vialCount, pricePaid: price, dosesPerPen: perUnit, medicationName: medication.name))
                        if context.saveReporting() {
                            priceText = ""
                            Reminders.sync(context: context)
                        } else {
                            saveFailed = true
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(parsedPrice == nil)
                    .opacity(parsedPrice == nil ? 0.4 : 1)
                }
                .padding(.top, 24)

                if let reminderStatus {
                    Text(reminderLine(reminderStatus))
                        .serumText(12)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }

                Text("Fiyatı sen girersin. Serum fiyat veya doz önermez.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 12)

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 16)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .onAppear {
            unit = StockUnit.current(for: medication.name)
            let start = StockUnit.boxDefaults(unit)
            vialCount = start.count
            dosesPerPen = start.dosesPerUnit
        }
        .onChange(of: unit) { _, newUnit in
            StockUnit.set(newUnit, for: medication.name)
            let start = StockUnit.boxDefaults(newUnit)
            vialCount = start.count
            dosesPerPen = start.dosesPerUnit
            Reminders.sync(context: context)
        }
        .task {
            reminderStatus = await Reminders.status()
            nextReminder = await Reminders.nextScheduled()
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Kutu diske yazılamadı. Tekrar dene.")
        }
    }
}
