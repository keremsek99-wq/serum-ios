import Foundation
import SwiftUI

/// Ayni dozda gecen donem. Doktor dosyasindaki tablonun bir satiri.
struct DoseStep: Identifiable {
    let id: Int
    let doseText: String
    let doseCount: Int
    let weightChange: Double?
    let nauseaDays: Int
}

enum Dossier {
    /// Doz kayitlarini ardisik ayni dozlara gore basamaklara ayirir.
    static func steps(doses: [DoseLog], weights: [WeightEntry], answers: [DailyAnswer]) -> [DoseStep] {
        let sortedDoses = doses.sorted { $0.date < $1.date }
        let sortedWeights = weights.sorted { $0.date < $1.date }

        var groups: [(doseText: String, start: Date, count: Int)] = []
        for dose in sortedDoses {
            if let last = groups.last, last.doseText == dose.doseText {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((dose.doseText, dose.date, 1))
            }
        }

        return groups.enumerated().map { index, group in
            let end = index + 1 < groups.count ? groups[index + 1].start : Date.distantFuture
            // Baslangic: basamak baslamadan onceki son tarti, yoksa basamak icindeki ilk tarti.
            let baseline = sortedWeights.last { $0.date <= group.start }
                ?? sortedWeights.first { $0.date > group.start && $0.date < end }
            let latest = sortedWeights.last { $0.date < end }
            var change: Double?
            if let baseline, let latest, latest.date > baseline.date {
                change = latest.kg - baseline.kg
            }
            let nausea = answers.filter {
                $0.questionID == "bulanti" && $0.answer != "Yok" && $0.date >= group.start && $0.date < end
            }.count
            return DoseStep(id: index, doseText: group.doseText, doseCount: group.count, weightChange: change, nauseaDays: nausea)
        }
    }

    /// Verilen gorunumu tek sayfalik PDF olarak gecici klasore yazar.
    @MainActor
    static func writePDF(_ view: some View, width: CGFloat) -> URL? {
        let renderer = ImageRenderer(content: view.frame(width: width))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("serum-tedavi-ozeti.pdf")
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}
