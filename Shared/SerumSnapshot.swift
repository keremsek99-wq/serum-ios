import Foundation

/// Uygulama ile widget arasinda paylasilan hafif goruntu. SwiftData widget surecinde acilmaz.
struct SerumSnapshot: Codable, Equatable {
    var medicationName: String
    var doseText: String
    var doseMilligrams: Double
    var halfLifeDays: Double?
    var intervalDays: Int
    var recentDoseDates: [Date]
    var pendingDoseDates: [Date]
    var canLogFromWidget: Bool
    var updatedAt: Date

    static let empty = SerumSnapshot(
        medicationName: "",
        doseText: "",
        doseMilligrams: 0,
        halfLifeDays: nil,
        intervalDays: 7,
        recentDoseDates: [],
        pendingDoseDates: [],
        canLogFromWidget: false,
        updatedAt: .distantPast
    )

    var allDoseDates: [Date] { (recentDoseDates + pendingDoseDates).sorted() }

    func lastDose() -> Date? { allDoseDates.max() }

    func nextDose(calendar: Calendar = .current) -> Date? {
        guard let last = lastDose(), intervalDays > 0 else { return nil }
        return calendar.date(byAdding: .day, value: intervalDays, to: calendar.startOfDay(for: last))
    }

    /// 0...1. Yarilanma omru yoksa nil.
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

    /// Widget'tan doz kaydi. Premium degilse goruntu degismez.
    func loggingDose(at now: Date = .now) -> SerumSnapshot? {
        guard canLogFromWidget, !medicationName.isEmpty else { return nil }
        var copy = self
        copy.pendingDoseDates.append(now)
        copy.updatedAt = now
        return copy
    }
}

enum AppGroup {
    static let identifier = "group.com.keremsekerci.serum"
}

enum SnapshotStore {
    static var directoryOverride: URL?
    private static let fileName = "snapshot.json"

    static var fileURL: URL? {
        if let directoryOverride {
            return directoryOverride.appendingPathComponent(fileName)
        }
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
            .appendingPathComponent(fileName)
    }

    static func read() -> SerumSnapshot? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SerumSnapshot.self, from: data)
    }

    @discardableResult
    static func write(_ snapshot: SerumSnapshot) -> Bool {
        guard let fileURL else { return false }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(snapshot) else { return false }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
