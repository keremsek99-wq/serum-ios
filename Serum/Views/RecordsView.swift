import SwiftUI
import SwiftData
import UIKit

/// Tum kayitlar: tarih duzeltme, tek kayit silme ve tum veriyi silme.
struct RecordsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DoseLog.date, order: .reverse) private var doses: [DoseLog]
    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]
    @Query(sort: \SupplyBox.date, order: .reverse) private var boxes: [SupplyBox]
    @Query(sort: \DailyAnswer.date, order: .reverse) private var answers: [DailyAnswer]

    @State private var pendingDelete: (() -> Void)?
    @State private var confirmDelete = false
    @State private var confirmEraseAll = false
    @State private var saveFailed = false
    @State private var editingDose: PersistentIdentifier?
    @State private var editingWeight: PersistentIdentifier?
    @State private var editText = ""

    private static let dayFormat = Date.FormatStyle.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "tr_TR"))

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("KAYITLAR")
                    .font(Theme.label())
                    .kerning(2)
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 32)
                Text("Tarihi veya değeri düzelt, yanlış kaydı sil.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 6)

                header("DOZLAR", count: doses.count)
                ForEach(Array(doses.enumerated()), id: \.element.persistentModelID) { index, dose in
                    row(id: "dose-\(index)", value: dose.doseText, editID: "edit-dose-\(index)") {
                        datePicker(Binding(get: { dose.date }, set: { dose.date = $0; save() }))
                    } onEdit: {
                        editText = dose.doseText
                        editingWeight = nil
                        editingDose = dose.persistentModelID
                    } onDelete: {
                        context.delete(dose)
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

                header("TARTILAR", count: weights.count)
                ForEach(Array(weights.enumerated()), id: \.element.persistentModelID) { index, entry in
                    row(id: "weight-\(index)", value: Weight.kg(entry.kg), editID: "edit-weight-\(index)") {
                        datePicker(Binding(get: { entry.date }, set: { entry.date = $0; save() }))
                    } onEdit: {
                        editText = Weight.kg(entry.kg).replacingOccurrences(of: " kg", with: "")
                        editingDose = nil
                        editingWeight = entry.persistentModelID
                    } onDelete: {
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

                header("KUTULAR", count: boxes.count)
                ForEach(Array(boxes.enumerated()), id: \.element.persistentModelID) { index, box in
                    row(id: "box-\(index)", value: Money.tl(box.pricePaid)) {
                        Text("\(box.date.formatted(Self.dayFormat)) · \(box.vialCount) flakon")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    } onDelete: {
                        context.delete(box)
                    }
                }

                header("GÜNLÜK CEVAPLAR", count: answers.count)
                ForEach(Array(answers.enumerated()), id: \.element.persistentModelID) { index, answer in
                    row(id: "answer-\(index)", value: answer.answer) {
                        Text(answer.date.formatted(Self.dayFormat))
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    } onDelete: {
                        context.delete(answer)
                    }
                }

                Button("Tüm veriyi sil") { confirmEraseAll = true }
                    .font(.system(size: 16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0xFF6B5E), lineWidth: 2))
                    .foregroundStyle(Color(hex: 0xFF6B5E))
                    .padding(.top, 28)
                Text("Veri yalnızca bu telefonda. Silince geri getirilemez; önce doktor dosyasını PDF olarak alabilirsin.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)

                Button("Kapat") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 18)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
        .confirmationDialog("Bu kayıt silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Kaydı sil", role: .destructive) {
                pendingDelete?()
                pendingDelete = nil
                save()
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
            .font(Theme.label(11))
            .kerning(1)
            .foregroundStyle(Theme.muted)
            .padding(.top, 24)
            .padding(.bottom, 8)
    }

    private func row<Leading: View>(
        id: String,
        value: String,
        editID: String? = nil,
        @ViewBuilder leading: () -> Leading,
        onEdit: (() -> Void)? = nil,
        onDelete: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            leading()
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            if let editID, let onEdit {
                Button("Düzelt", action: onEdit)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier(editID)
            }
            Button("Sil") {
                pendingDelete = onDelete
                confirmDelete = true
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color(hex: 0xFF6B5E))
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("delete-\(id)")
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
                .font(.system(size: 16))
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier(fieldID)
            Button("Kaydet", action: saveEdit)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ground)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier(buttonID)
        }
        .padding(.bottom, 8)
    }

    private func datePicker(_ binding: Binding<Date>) -> some View {
        DatePicker("Tarih", selection: binding, in: ...Date.now, displayedComponents: .date)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "tr_TR"))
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
