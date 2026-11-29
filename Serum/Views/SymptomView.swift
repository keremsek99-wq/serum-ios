import SwiftUI
import SwiftData

/// Gunluk sorudan bagimsiz belirti notu. Yorum yok, yalnizca kayit.
struct SymptomView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SymptomNote.date) private var notes: [SymptomNote]
    @State private var kind: String?
    @State private var severity: String?
    @State private var saveFailed = false

    private var canSave: Bool { kind != nil && severity != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("YAN ETKİ")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 28)
                Text("Ne hissediyorsun?")
                    .serumDisplay(36)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)

                choiceGrid(SymptomCatalog.kinds, selected: kind) { kind = $0 }
                if kind != nil {
                    Text("ŞİDDET")
                        .serumLabel(11)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 8)
                    choiceGrid(SymptomCatalog.severities, selected: severity) { severity = $0 }
                }

                Text("Serum bunu yorumlamaz. Şiddetli bir belirti varsa doktoruna sor.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                let trend = SymptomTrend.recent(notes: notes, withinDays: 28)
                if !trend.isEmpty {
                    Text("SON 28 GÜN")
                        .serumLabel(11)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 8)
                    ForEach(trend, id: \.kind) { row in
                        HStack {
                            Text(row.kind)
                            Spacer()
                            Text("\(row.count) · son \(row.latestSeverity)")
                                .foregroundStyle(Theme.muted)
                        }
                        .serumText(14)
                        .frame(minHeight: 36)
                        .accessibilityElement(children: .combine)
                    }
                }

                Button("Kaydet") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.4)
                    .padding(.top, 8)
                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Belirti diske yazılamadı. Tekrar dene.")
        }
    }

    private func choiceGrid(_ options: [String], selected: String?, onPick: @escaping (String) -> Void) -> some View {
        VStack(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let isOn = selected == option
                Button {
                    onPick(option)
                } label: {
                    Text(option)
                        .serumText(16, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .padding(.horizontal, 16)
                        .background(isOn ? Theme.accentFill : Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func save() {
        guard let kind, let severity else { return }
        context.insert(SymptomNote(kind: kind, severity: severity))
        guard context.saveReporting() else {
            saveFailed = true
            return
        }
        dismiss()
    }
}
