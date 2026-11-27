import SwiftUI
import SwiftData

@main
struct SerumApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [Medication.self, DoseLog.self, DailyAnswer.self])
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
