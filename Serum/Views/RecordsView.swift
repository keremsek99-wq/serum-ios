import SwiftUI
import SwiftData
import UIKit
import UniformTypeIdentifiers
import CoreTransferable

/// Tum kayitlar: tarih duzeltme, tek kayit silme ve tum veriyi silme.
struct RecordsView: View {
    var showsDismiss = true
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]
    @Query(sort: \SupplyBox.date, order: .reverse) private var boxes: [SupplyBox]
    @Query(sort: \DailyAnswer.date, order: .reverse) private var answers: [DailyAnswer]
    @Query(sort: \DoseSite.date, order: .reverse) private var sites: [DoseSite]
    @Query(sort: \SymptomNote.date, order: .reverse) private var symptoms: [SymptomNote]
    @Query(sort: \DailyHabit.date, order: .reverse) private var habits: [DailyHabit]
    @Query private var medications: [Medication]

    @State private var csvURL: URL?
    @State private var toast: String?
    @State private var undoDelete: (() -> Void)?

    @State private var pendingDelete: (() -> Void)?
    @State private var confirmDelete = false
    @State private var confirmEraseAll = false
    @State private var saveFailed = false
    @State private var editingDose: PersistentIdentifier?
    @State private var editingWeight: PersistentIdentifier?
    @State private var editText = ""

    private static let dayFormat = Date.FormatStyle.dateTime.day(.twoDigits).month(.twoDigits).year()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("KAYITLAR")
                    .serumLabel()
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 32)
                Text("Tarihi veya değeri düzelt, yanlış kaydı sil.")
                    .serumText(13)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 6)
                if doses.isEmpty && weights.isEmpty && symptoms.isEmpty && boxes.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "list.bullet.clipboard")
                            .serumText(36)
                            .foregroundStyle(Theme.accent)
                            .accessibilityHidden(true)
                        Text("Henüz kayıt yok. Bugün sekmesinden doz veya kilo ekle.")
                            .serumText(14)
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .accessibilityElement(children: .combine)
                }
                if let toast {
                    HStack {
                        Text(toast)
                        Spacer()
                        Button("Geri al") {
                            undoDelete?()
                            undoDelete = nil
                            self.toast = nil
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        .serumText(14, weight: .semibold)
                    }
                    .padding(12)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityElement(children: .combine)
                }

                header(String(localized: "DOZLAR"), count: doses.count)
                ForEach(Array(doses.enumerated()), id: \.element.persistentModelID) { index, dose in
                    row(id: "dose-\(index)", value: DoseAmount.display(dose.doseText), editID: "edit-dose-\(index)") {
                        VStack(alignment: .leading, spacing: 2) {
                            datePicker(Binding(get: { dose.date }, set: { dose.date = $0; save() }))
                            if let site = siteName(for: dose.date) {
                                Text(site)
                                    .serumText(12)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    } onEdit: {
                        editText = dose.doseText
                        editingWeight = nil
                        editingDose = dose.persistentModelID
                    } onDelete: {
                        let loggedAt = dose.date
                        let name = dose.medicationName
                        let text = dose.doseText
                        let mg = dose.doseMg
                        undoDelete = {
                            context.insert(DoseLog(date: loggedAt, medicationName: name, doseText: text, doseMg: mg))
                            save()
                        }
                        context.delete(dose)
                        for site in sites where abs(site.date.timeIntervalSince(loggedAt)) < 1 {
                            context.delete(site)
                        }
                    }
                    if editingDose == dose.persistentModelID {
                        editor(fieldID: "editDoseField", buttonID: "saveDoseEdit", keyboard: .default) {
                            let trimmed = editText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            dose.doseText = trimmed
                            editingDose = nil
                            save()
                        }
                    }
                }

                header(String(localized: "TARTILAR"), count: weights.count)
                ForEach(Array(weights.enumerated()), id: \.element.persistentModelID) { index, entry in
                    row(id: "weight-\(index)", value: Weight.kg(entry.kg), editID: "edit-weight-\(index)") {
                        datePicker(Binding(get: { entry.date }, set: { entry.date = $0; save() }))
                    } onEdit: {
                        editText = Weight.kg(entry.kg).replacingOccurrences(of: " kg", with: "")
                        editingDose = nil
                        editingWeight = entry.persistentModelID
                    } onDelete: {
                        let date = entry.date
                        let kg = entry.kg
                        undoDelete = {
                            context.insert(WeightEntry(date: date, kg: kg))
                            save()
                        }
                        context.delete(entry)
                    }
                    if editingWeight == entry.persistentModelID {
                        editor(fieldID: "editWeightField", buttonID: "saveWeightEdit", keyboard: .decimalPad) {
                            guard let kg = Weight.parse(editText) else { return }
                            entry.kg = kg
                            editingWeight = nil
                            save()
                        }
                    }
                }

                header(String(localized: "KUTULAR"), count: boxes.count)
                ForEach(Array(boxes.enumerated()), id: \.element.persistentModelID) { index, box in
                    row(id: "box-\(index)", value: Money.format(box.pricePaid)) {
                        Text(verbatim: "\(box.date.formatted(Self.dayFormat)) · \(Stock.count(box.vialCount, unit: StockUnit.current(for: box.medicationName))) · \(String(localized: "\(box.vialCount * max(1, box.dosesPerPen)) doz"))")
                            .serumText(14)
                            .foregroundStyle(Theme.muted)
                    } onDelete: {
                        context.delete(box)
                    }
                }

                header(String(localized: "YAN ETKİLER"), count: symptoms.count)
                ForEach(Array(symptoms.enumerated()), id: \.element.persistentModelID) { index, note in
                    row(id: "symptom-\(index)", value: note.severity) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.date.formatted(Self.dayFormat))
                                .serumText(14)
                                .foregroundStyle(Theme.muted)
                            Text(note.kind)
                                .serumText(12)
                                .foregroundStyle(Theme.muted)
                        }
                    } onDelete: {
                        context.delete(note)
                    }
                }

                header(String(localized: "GÜNLÜK CEVAPLAR"), count: answers.count)
                ForEach(Array(answers.enumerated()), id: \.element.persistentModelID) { index, answer in
                    row(id: "answer-\(index)", value: answer.answer) {
                        Text(answer.date.formatted(Self.dayFormat))
                            .serumText(14)
                            .foregroundStyle(Theme.muted)
                    } onDelete: {
                        context.delete(answer)
                    }
                }

                if let csvURL {
                    ShareLink(item: CSVFile(url: csvURL), preview: SharePreview("Serum kayıtları")) {
                        Text("CSV paylaş")
                            .serumText(16, weight: .semibold)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .padding(.top, 28)
                } else {
                    Button("CSV olarak dışa aktar") { csvURL = writeCSV() }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(medications.isEmpty && doses.isEmpty)
                        .padding(.top, 28)
                }
                Text("Dosya bu telefonda üretilir. Bir yere göndermek senin paylaşımın.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                Button("Tüm veriyi sil") { confirmEraseAll = true }
                    .serumText(16, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.danger, lineWidth: 2))
                    .foregroundStyle(Theme.danger)
                    .padding(.top, 28)
                Text("Veri yalnızca bu telefonda. Silince geri getirilemez; önce doktor dosyasını PDF olarak alabilirsin.")
                    .serumText(12)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                if showsDismiss {
                    Button("Kapat") { dismiss() }
                        .buttonStyle(SecondaryButtonStyle())
                        .padding(.top, 18)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .presentationDragIndicator(.visible)
        .confirmationDialog("Bu kayıt silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Kaydı sil", role: .destructive) {
                pendingDelete?()
                pendingDelete = nil
                save()
                toast = String(localized: "Silindi")
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
            Button("Vazgeç", role: .cancel) { pendingDelete = nil }
        }
        .confirmationDialog("Tüm kayıtlar ve kurulum silinir. Geri alınamaz.", isPresented: $confirmEraseAll, titleVisibility: .visible) {
            Button("Her şeyi sil", role: .destructive) { eraseAll() }
            Button("Vazgeç", role: .cancel) {}
        }
        .alert("Kaydedilemedi", isPresented: $saveFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Değişiklik diske yazılamadı. Tekrar dene.")
        }
    }

    private func header(_ title: String, count: Int) -> some View {
        Text("\(title) · \(count)")
            .serumLabel(11)
            .kerning(1)
            .foregroundStyle(Theme.muted)
            .padding(.top, 24)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func row<Leading: View>(
        id: String,
        value: String,
        editID: String? = nil,
        @ViewBuilder leading: () -> Leading,
        onEdit: (() -> Void)? = nil,
        onDelete: @escaping () -> Void
    ) -> some View {
        let actions = Group {
            if let editID, let onEdit {
                Button("Düzelt", action: onEdit)
                    .serumText(14, weight: .semibold)
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier(editID)
            }
            Button("Sil") {
                pendingDelete = onDelete
                confirmDelete = true
            }
            .serumText(14, weight: .semibold)
            .foregroundStyle(Theme.danger)
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("delete-\(id)")
        }
        let valueText = Text(value)
            .serumText(14, weight: .semibold)
        return Group {
            if typeSize.isAccessibilitySize {
                // Buyuk yazida tarih, deger ve dugmeler alt alta; yan yana sigmaz.
                VStack(alignment: .leading, spacing: 6) {
                    leading()
                    valueText
                    HStack(spacing: 16) { actions }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            } else {
                HStack(spacing: 10) {
                    leading()
                    Spacer(minLength: 4)
                    valueText.lineLimit(1)
                    actions
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(minHeight: 52)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .padding(.bottom, 8)
    }

    private func editor(fieldID: String, buttonID: String, keyboard: UIKeyboardType, saveEdit: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            TextField("Yeni değer", text: $editText)
                .keyboardType(keyboard)
                .serumText(16)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier(fieldID)
            Button("Kaydet", action: saveEdit)
                .serumText(14, weight: .semibold)
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier(buttonID)
        }
        .padding(.bottom, 8)
    }

    private func datePicker(_ binding: Binding<Date>) -> some View {
        DatePicker("Tarih", selection: binding, in: ...Date.now, displayedComponents: .date)
            .labelsHidden()
    }

    private func siteName(for date: Date) -> String? {
        sites.first { abs($0.date.timeIntervalSince(date)) < 1 }?.site
    }

    private func writeCSV() -> URL? {
        let ordered = medications.sorted { $0.createdAt < $1.createdAt }
        let drugs = ordered.isEmpty
            ? [SerumCSV.Drug(name: "", doseText: "", intervalDays: 0)]
            : ordered.map { SerumCSV.Drug(name: $0.name, doseText: $0.doseText, intervalDays: $0.intervalDays) }
        let text = SerumCSV.text(drugs: drugs, rows: csvRows())
        var data = Data([0xEF, 0xBB, 0xBF])
        guard let body = text.data(using: .utf8) else { return nil }
        data.append(body)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("serum-kayitlar.csv")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            saveFailed = true
            return nil
        }
    }

    private func csvRows() -> [SerumCSV.Row] {
        let doseRows = doses.map { dose in
            SerumCSV.Row(kind: "doz", date: dose.date, detail: dose.medicationName, value: dose.doseText)
        }
        // Bolge ayri satirda: doz satirinda ilac adinin yerini almasin.
        let siteRows = sites.map { SerumCSV.Row(kind: "bölge", date: $0.date, detail: $0.site, value: "") }
        let weightRows = weights.map { SerumCSV.Row(kind: "kilo", date: $0.date, detail: "", value: Weight.kg($0.kg, locale: NumberLocale.csv)) }
        let answerRows = answers.map { SerumCSV.Row(kind: "cevap", date: $0.date, detail: $0.questionID, value: $0.answer) }
        let symptomRows = symptoms.map { SerumCSV.Row(kind: "belirti", date: $0.date, detail: $0.kind, value: $0.severity) }
        let habitRows = habits.map { SerumCSV.Row(kind: "alışkanlık", date: $0.date, detail: "su \($0.waterGlasses) bardak", value: $0.proteinMarked ? "protein var" : "protein yok") }
        let boxRows = boxes.map { box in
            let perPen = box.dosesPerPen > 1 ? " · \(box.dosesPerPen) doz" : ""
            return SerumCSV.Row(kind: "kutu", date: box.date, detail: "\(box.vialCount) · \(box.doseText)\(perPen)", value: Money.csv(box.pricePaid))
        }
        return doseRows + siteRows + weightRows + answerRows + symptomRows + habitRows + boxRows
    }

    private func save() {
        if context.saveReporting() {
            Reminders.sync(context: context)
        } else {
            saveFailed = true
        }
    }

    private func eraseAll() {
        do {
            try Store.eraseAll(context)
            Reminders.cancelAll()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}

struct CSVFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            SentTransferredFile(file.url)
        }
    }
}
