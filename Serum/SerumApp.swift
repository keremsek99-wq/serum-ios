import SwiftUI
import SwiftData

@main
struct SerumApp: App {
    private let container: ModelContainer

    @MainActor
    init() {
        let schema = Schema([Medication.self, DoseLog.self, DailyAnswer.self, SupplyBox.self, WeightEntry.self])
        do {
            if let seed = UserDefaults.standard.string(forKey: "seedState") {
                // Ekran goruntusu ve test icin: veri bellekte tutulur, kalici depoya dokunulmaz.
                let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
                container = try ModelContainer(for: schema, configurations: config)
                PreviewSeed.apply(seed, to: container.mainContext)
            } else {
                container = try ModelContainer(for: schema)
                if UserDefaults.standard.bool(forKey: "resetStore") {
                    // Test icin: kalici depoyu bosaltir. Yalnizca "-resetStore YES" argumaniyla calisir.
                    let context = container.mainContext
                    try context.delete(model: Medication.self)
                    try context.delete(model: DoseLog.self)
                    try context.delete(model: DailyAnswer.self)
                    try context.delete(model: SupplyBox.self)
                    try context.delete(model: WeightEntry.self)
                    try context.save()
                }
            }
        } catch {
            fatalError("Model deposu acilamadi: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}

struct RootView: View {
    @Query private var medications: [Medication]

    var body: some View {
        if let medication = medications.first {
            HomeView(medication: medication)
        } else {
            OnboardingView()
        }
    }
}
