import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CoreTransferable

/// Paylasim menusune adres degil PDF dosyasinin kendisi gitsin diye.
struct PDFFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { file in
            SentTransferredFile(file.url)
        }
    }
}

/// Doktora goturulecek tek sayfalik ozet. Yalnizca kullanicinin kendi kayitlarini gosterir.
struct DossierView: View {
    let medication: Medication

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DoseLog.date) private var doses: [DoseLog]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @Query(sort: \DailyAnswer.date) private var answers: [DailyAnswer]
    @Query(sort: \SupplyBox.date) private var boxes: [SupplyBox]

    @State private var includeCost = false
    @State private var pdfURL: URL?
    @State private var showPaywall = false
    @ObservedObject private var plus = PlusEntitlement.shared

    private var steps: [DoseStep] { Dossier.steps(doses: doses, weights: weights, answers: answers) }
    private var totalSpent: Double { boxes.reduce(0) { $0 + $1.pricePaid } }

    private var paper: DossierPaper {
        DossierPaper(
            medicationName: medication.name,
            steps: steps,
            totalChange: Weight.change(weights),
            totalSpent: includeCost && totalSpent > 0 ? totalSpent : nil,
            date: .now
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("DOSYA")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 32)

                paper
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                Toggle("Harcamayı dosyaya ekle", isOn: $includeCost)
                    .serumText(14, weight: .semibold)
                    .tint(Theme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))

                if let pdfURL {
                    ShareLink(item: PDFFile(url: pdfURL), preview: SharePreview("Serum tedavi özeti")) {
                        Text("PDF olarak paylaş")
                            .serumText(16, weight: .semibold)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(Theme.onAccent)
                    }
                } else {
                    Button("PDF hazırla") {
                        guard PlusGate.canPreparePDF(isPremium: plus.isPremium, usedThisMonth: PDFQuota.used()) else {
                            showPaywall = true
                            return
                        }
                        pdfURL = Dossier.writePDF(paper, width: 420)
                        if pdfURL != nil { PDFQuota.recordUse() }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(doses.isEmpty)
                }

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .onChange(of: includeCost) {
            pdfURL = nil
        }
        .sheet(isPresented: $showPaywall) {
            PlusPaywallView(plus: plus)
        }
    }
}

/// Beyaz kagit gorunumu. PDF de bu gorunumden uretilir.
struct DossierPaper: View {
    let medicationName: String
    let steps: [DoseStep]
    let totalChange: Double?
    let totalSpent: Double?
    let date: Date

    private let ink = Color(hex: 0x0A0A0A)
    private let soft = Color(hex: 0x4A4A4A)
    private let rule = Color(hex: 0xD4D4D4)

    private var totalDoses: Int { steps.reduce(0) { $0 + $1.doseCount } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TEDAVİ ÖZETİ")
                        .serumDisplay(28)
                    Text("\(medicationName) · \(totalDoses) doz")
                        .serumText(12)
                        .foregroundStyle(soft)
                }
                Spacer()
                Text(date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))
                    .serumText(11, weight: .semibold)
                    .foregroundStyle(soft)
            }
            .padding(.bottom, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(ink).frame(height: 2) }

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
                GridRow {
                    Text("Doz")
                    Text("Süre")
                    Text("Kilo")
                    Text("Bulantı")
                }
                .serumText(12, weight: .semibold)
                .padding(.vertical, 6)
                GridRow {
                    Rectangle().fill(ink).frame(height: 1).gridCellColumns(4)
                }

                ForEach(steps) { step in
                    GridRow {
                        Text(DoseAmount.display(step.doseText)).fontWeight(.semibold)
                        Text("\(step.doseCount) doz")
                        Text(step.weightChange.map { Weight.kg($0, signed: true) } ?? String(localized: "Kayıt yok"))
                        Text("\(step.nauseaDays) gün")
                    }
                    .serumText(12)
                    .padding(.vertical, 8)
                    GridRow {
                        Rectangle().fill(rule).frame(height: 1).gridCellColumns(4)
                    }
                }

                GridRow {
                    Text("Toplam").fontWeight(.semibold)
                    Text("\(totalDoses) doz")
                    Text(totalChange.map { Weight.kg($0, signed: true) } ?? String(localized: "Kayıt yok")).fontWeight(.semibold)
                    Text("\(steps.reduce(0) { $0 + $1.nauseaDays }) gün")
                }
                .serumText(12)
                .padding(.vertical, 8)
            }

            if let totalSpent {
                HStack {
                    Text("Hastanın ödediği toplam")
                    Spacer()
                    Text(Money.format(totalSpent)).fontWeight(.semibold)
                }
                .serumText(12)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(hex: 0xF0F0F0), in: RoundedRectangle(cornerRadius: 4))
            }

            Text("Hastanın kendi kayıtlarından üretilmiştir. Tıbbi değerlendirme içermez.")
                .serumText(10)
                .foregroundStyle(soft)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .foregroundStyle(ink)
        .environment(\.colorScheme, .light)
        // Kagit, PDF ile ayni gorunsun diye sabit boyutta kalir (yazdirma onizlemesi).
        .dynamicTypeSize(.large)
    }
}
