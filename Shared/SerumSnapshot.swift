import Foundation
import Security

/// Bir ilacin widget satiri. Her ilacin kendi takvimi ve seviyesi vardir.
struct DrugSnapshot: Codable, Equatable {
    var name: String
    var doseText: String
    var doseMilligrams: Double
    var halfLifeDays: Double?
    var intervalDays: Int
    var recentDoseDates: [Date]
    var pendingDoseDates: [Date]

    var allDoseDates: [Date] { (recentDoseDates + pendingDoseDates).sorted() }

    func lastDose() -> Date? { allDoseDates.max() }

    func nextDose(calendar: Calendar = .current) -> Date? {
        guard let last = lastDose(), intervalDays > 0 else { return nil }
        return calendar.date(byAdding: .day, value: intervalDays, to: calendar.startOfDay(for: last))
    }

    func estimatedLevel(at now: Date = .now) -> Double? {
        guard let halfLifeDays, halfLifeDays > 0, doseMilligrams > 0, intervalDays > 0 else { return nil }
        let entries = allDoseDates.map { (date: $0, milligrams: doseMilligrams) }
        return LevelEstimator.level(
            entries: entries,
            halfLifeDays: halfLifeDays,
            intervalDays: Double(intervalDays),
            referenceMilligrams: doseMilligrams,
            at: now
        )
    }

    func loggingDose(at now: Date = .now) -> DrugSnapshot {
        var copy = self
        copy.pendingDoseDates.append(now)
        return copy
    }
}

/// Uygulama ile widget arasinda paylasilan hafif goruntu. SwiftData widget surecinde acilmaz.
struct SerumSnapshot: Codable, Equatable {
    var drugs: [DrugSnapshot]
    var canLogFromWidget: Bool
    var updatedAt: Date

    static let empty = SerumSnapshot(drugs: [], canLogFromWidget: false, updatedAt: .distantPast)

    var primary: DrugSnapshot? { drugs.first }

    func loggingDose(at now: Date = .now) -> SerumSnapshot? {
        guard canLogFromWidget, !drugs.isEmpty else { return nil }
        var copy = self
        copy.drugs[0] = copy.drugs[0].loggingDose(at: now)
        copy.updatedAt = now
        return copy
    }
}

/// Uygulama ile widget arasindaki paylasim. App Group yerine paylasilan bir Anahtar Zinciri
/// erisim grubu kullanilir: bu grup gelistirici portalinda ayri bir kayit gerektirmez,
/// takim onekiyle (Y2QMC43SDB) her profilde zaten izinlidir.
enum SharedKeychain {
    static let accessGroup = "Y2QMC43SDB.com.keremsekerci.serum.shared"
    static let service = "com.keremsekerci.serum.snapshot"
    static let account = "snapshot.json"
}

enum SnapshotStore {
    /// Testler dosyaya yazar; ayarlandiginda Anahtar Zinciri kullanilmaz.
    static var directoryOverride: URL?
    private static let fileName = "snapshot.json"

    static var fileURL: URL? {
        directoryOverride?.appendingPathComponent(fileName)
    }

    static func read() -> SerumSnapshot? {
        guard let data = readData() else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SerumSnapshot.self, from: data)
    }

    @discardableResult
    static func write(_ snapshot: SerumSnapshot) -> Bool {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(snapshot) else { return false }
        return writeData(data)
    }

    private static func readData() -> Data? {
        if let fileURL { return try? Data(contentsOf: fileURL) }
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func writeData(_ data: Data) -> Bool {
        if let fileURL {
            do {
                try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: fileURL, options: .atomic)
                return true
            } catch {
                return false
            }
        }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var add = baseQuery
        add.merge(attributes) { _, new in new }
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    /// Goruntuyu siler (tum veriyi silme, yedekten donme, yeniden kurulum).
    static func clear() {
        if let fileURL {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        SecItemDelete(baseQuery as CFDictionary)
    }

    static let installMarkerKey = "serum.snapshot.installMarker"

    /// UserDefaults uygulama silinince gider, Anahtar Zinciri gitmez. Isaret yoksa bu
    /// kurulumda ilk acilistir: onceki kurulumdan kalan goruntu silinir.
    static func clearIfFreshInstall(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: installMarkerKey) else { return }
        clear()
        defaults.set(true, forKey: installMarkerKey)
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: SharedKeychain.service,
            kSecAttrAccount as String: SharedKeychain.account,
            kSecAttrAccessGroup as String: SharedKeychain.accessGroup,
            kSecUseDataProtectionKeychain as String: true,
        ]
    }
}
