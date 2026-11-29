import Foundation
@preconcurrency import HealthKit

/// Kilo okuma ve yazma. Tahmini seviye veya baska turetilmis veri yazilmaz. iCloud kullanilmaz.
enum HealthBridge {
    static let enabledKey = "serum.health.enabled"
    private static let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledKey)
    }

    static func setEnabled(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: enabledKey)
    }

    private static var bodyMass: HKQuantityType? {
        HKQuantityType.quantityType(forIdentifier: .bodyMass)
    }

    static func requestAccess() async -> Bool {
        guard isAvailable, let bodyMass else { return false }
        do {
            try await store.requestAuthorization(toShare: [bodyMass], read: [bodyMass])
            return store.authorizationStatus(for: bodyMass) != .sharingDenied
        } catch {
            return false
        }
    }

    static func importWeights(since: Date) async -> [(date: Date, kg: Double)] {
        guard isAvailable, isEnabled, let bodyMass else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: nil)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: bodyMass, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                let rows: [(date: Date, kg: Double)] = (samples as? [HKQuantitySample] ?? []).map { sample in
                    let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                    return (sample.startDate, kg)
                }
                continuation.resume(returning: rows)
            }
            store.execute(query)
        }
    }

    static func writeWeight(kg: Double, date: Date) async {
        guard isAvailable, isEnabled, let bodyMass, (20...400).contains(kg) else { return }
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg)
        let sample = HKQuantitySample(type: bodyMass, quantity: quantity, start: date, end: date)
        try? await store.save(sample)
    }
}
