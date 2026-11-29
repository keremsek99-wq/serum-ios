import AppIntents
import Foundation
import WidgetKit

/// Kilit ve ana ekrandan doz kaydi. Uygulamayi acmaz; bekleyen doz anlik goruntuye yazilir.
struct LogDoseIntent: AppIntent {
    static var title: LocalizedStringResource = "Dozu kaydet"
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        guard let snapshot = SnapshotStore.read(), let updated = snapshot.loggingDose() else {
            return .result()
        }
        SnapshotStore.write(updated)
        await MainActor.run { WidgetCenter.shared.reloadAllTimelines() }
        return .result()
    }
}
