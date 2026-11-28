import Foundation

/// Doz metninden miligram. "5 mg", "2,5 mg", "0.25" kabul edilir.
enum DoseAmount {
    static func milligrams(from text: String) -> Double? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "mg", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let value = Money.parse(trimmed), value > 0, value < 100 else { return nil }
        return value
    }

    static func text(milligrams: Double) -> String {
        let number = milligrams.formatted(.number.locale(Locale(identifier: "tr_TR")).precision(.fractionLength(0...2)))
        return number + " mg"
    }
}
