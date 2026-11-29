import SwiftUI

/// Dort sekme: Bugun, Takip, Gecmis, Ayarlar.
struct RootTabs: View {
    let medication: Medication
    /// "-startTab 3" baslatma argumani: ekran goruntusu icin Ayarlar ile acilir.
    @State private var tab = UserDefaults.standard.integer(forKey: "startTab")

    var body: some View {
        TabView(selection: $tab) {
            HomeView(medication: medication)
                .tabItem { Label("Bugün", systemImage: "circle.circle") }
                .tag(0)
            TrackView(medication: medication)
                .tabItem { Label("Takip", systemImage: "chart.xyaxis.line") }
                .tag(1)
            RecordsView(showsDismiss: false)
                .tabItem { Label("Geçmiş", systemImage: "list.bullet") }
                .tag(2)
            SettingsView(medication: medication)
                .tabItem { Label("Ayarlar", systemImage: "gearshape") }
                .tag(3)
        }
        .tint(Theme.accent)
    }
}
