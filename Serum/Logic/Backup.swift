import Foundation

/// Yedek dosyasi. JSON birincil bicimdir; disa aktarilan CSV de geri yuklenebilir.
struct SerumBackup {
    /// 1: tek ilac (`medication`). 2: tum ilaclar (`medications`); `medication` eski
    /// surumler okuyabilsin diye en eski ilacla yine yazilir.
    static let currentVersion = 2

    var version: Int = SerumBackup.currentVersion
    var medications: [MedicationRecord] = []
    /// Eski dosyalarla uyum: ilk (en eski) ilac.
    var medication: MedicationRecord? {
        get { medications.first }
        set {
            if let newValue {
                if medications.isEmpty { medications = [newValue] } else { medications[0] = newValue }
            } else {
                medications.removeAll()
            }
        }
    }
    var doses: [DoseRecord] = []
    var weights: [WeightRecord] = []
    var symptoms: [SymptomRecord] = []
    var habits: [HabitRecord] = []
    var boxes: [BoxRecord] = []
    var answers: [AnswerRecord] = []
    var sites: [SiteRecord] = []
    /// Gosterilen para birimi kodu ("TRY", "USD"...). Eski dosyalarda yok; o zaman TRY.
    /// Tutarlar bu birimde girildigi gibi saklanir, cevrilmez.
    var currencyCode: String? = nil

    struct MedicationRecord: Codable {
        var name: String
        var doseText: String
        var doseMg: Double?
        var intervalDays: Int
        var halfLifeDays: Double?
        var isMaintenance: Bool
        var priorDoseText: String
        var createdAt: Date
        var doseTextChangedAt: Date? = nil
    }

    struct DoseRecord: Codable {
        var date: Date
        var medicationName: String
        var doseText: String
        var doseMg: Double?
    }

    struct WeightRecord: Codable { var date: Date; var kg: Double }
    struct SymptomRecord: Codable { var date: Date; var kind: String; var severity: String }
    struct HabitRecord: Codable { var date: Date; var waterGlasses: Int; var proteinMarked: Bool }
    struct BoxRecord: Codable {
        var date: Date
        var doseText: String
        var vialCount: Int
        var dosesPerPen: Int
        var pricePaid: Double
        var medicationName: String

        private enum CodingKeys: String, CodingKey {
            case date, doseText, vialCount, dosesPerPen, pricePaid, medicationName
        }

        init(date: Date, doseText: String, vialCount: Int, dosesPerPen: Int, pricePaid: Double, medicationName: String = "") {
            self.date = date
            self.doseText = doseText
            self.vialCount = vialCount
            self.dosesPerPen = dosesPerPen
            self.pricePaid = pricePaid
            self.medicationName = medicationName
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            date = try values.decode(Date.self, forKey: .date)
            doseText = try values.decode(String.self, forKey: .doseText)
            vialCount = try values.decode(Int.self, forKey: .vialCount)
            dosesPerPen = try values.decodeIfPresent(Int.self, forKey: .dosesPerPen) ?? 1
            pricePaid = try values.decode(Double.self, forKey: .pricePaid)
            medicationName = try values.decodeIfPresent(String.self, forKey: .medicationName) ?? ""
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(date, forKey: .date)
            try values.encode(doseText, forKey: .doseText)
            try values.encode(vialCount, forKey: .vialCount)
            try values.encode(dosesPerPen, forKey: .dosesPerPen)
            try values.encode(pricePaid, forKey: .pricePaid)
            try values.encode(medicationName, forKey: .medicationName)
        }
    }
    struct AnswerRecord: Codable { var date: Date; var questionID: String; var answer: String }
    struct SiteRecord: Codable { var date: Date; var site: String }
}

extension SerumBackup: Codable {
    private enum CodingKeys: String, CodingKey {
        case version, medication, medications, doses, weights, symptoms, habits, boxes, answers, sites, currencyCode
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(Int.self, forKey: .version) ?? 1
        if let list = try values.decodeIfPresent([MedicationRecord].self, forKey: .medications), !list.isEmpty {
            medications = list
        } else if let single = try values.decodeIfPresent(MedicationRecord.self, forKey: .medication) {
            medications = [single]
        }
        doses = try values.decodeIfPresent([DoseRecord].self, forKey: .doses) ?? []
        weights = try values.decodeIfPresent([WeightRecord].self, forKey: .weights) ?? []
        symptoms = try values.decodeIfPresent([SymptomRecord].self, forKey: .symptoms) ?? []
        habits = try values.decodeIfPresent([HabitRecord].self, forKey: .habits) ?? []
        boxes = try values.decodeIfPresent([BoxRecord].self, forKey: .boxes) ?? []
        answers = try values.decodeIfPresent([AnswerRecord].self, forKey: .answers) ?? []
        sites = try values.decodeIfPresent([SiteRecord].self, forKey: .sites) ?? []
        currencyCode = try values.decodeIfPresent(String.self, forKey: .currencyCode)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(version, forKey: .version)
        try values.encodeIfPresent(medication, forKey: .medication)
        try values.encode(medications, forKey: .medications)
        try values.encode(doses, forKey: .doses)
        try values.encode(weights, forKey: .weights)
        try values.encode(symptoms, forKey: .symptoms)
        try values.encode(habits, forKey: .habits)
        try values.encode(boxes, forKey: .boxes)
        try values.encode(answers, forKey: .answers)
        try values.encode(sites, forKey: .sites)
        try values.encodeIfPresent(currencyCode, forKey: .currencyCode)
    }
}

enum BackupCodec {
    static func json(from backup: SerumBackup) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(backup)
    }

    static func decode(data: Data) -> SerumBackup? {
        if let text = String(data: data, encoding: .utf8), text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("tür;") || text.contains("tur;") {
            return csv(text)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SerumBackup.self, from: data)
    }

    /// Serum'un noktali virgullu CSV ciktisi. Tarih yyyy-MM-dd.
    static func csv(_ text: String) -> SerumBackup? {
        let rows = parseCSV(text).map { $0.map(SerumCSV.unescapeFormula) }
        guard rows.count > 1 else { return nil }
        var backup = SerumBackup()
        // Eski ciktilarda doz satirinin "ayrinti" sutununda ilac yerine bolge yazabiliyordu.
        let drugNames = Set(rows.dropFirst().filter { $0.count >= 4 && ($0[0] == "ilaç" || $0[0] == "ilac") }.map { $0[2] })
        let firstDrug = rows.dropFirst().first { $0.count >= 4 && ($0[0] == "ilaç" || $0[0] == "ilac") }?[2]
        for row in rows.dropFirst() {
            guard row.count >= 4 else { continue }
            let kind = row[0]
            let date = day(row[1]) ?? .now
            switch kind {
            case "ilaç", "ilac":
                let name = row[2]
                // "aralık 7 gün · 0,5 mg": noktadan sonrasi doz metnidir.
                let doseText = row[3].components(separatedBy: " · ").dropFirst().joined(separator: " · ")
                    .trimmingCharacters(in: .whitespaces)
                backup.medications.append(SerumBackup.MedicationRecord(
                    name: name,
                    doseText: doseText,
                    doseMg: DoseAmount.milligrams(from: doseText),
                    intervalDays: interval(from: row[3]),
                    // CSV yarilanma omru tasimaz; hazir ilacsa urun bilgisinden alinir (retatrutid listede yok).
                    halfLifeDays: DataMigration.isRetatrutide(name) ? nil : MedicationPreset.matching(name: name)?.halfLifeDays,
                    isMaintenance: false,
                    priorDoseText: "",
                    createdAt: date
                ))
            case "doz":
                var medicationName = row[2]
                if !drugNames.isEmpty, !drugNames.contains(medicationName), let firstDrug {
                    backup.sites.append(.init(date: date, site: medicationName))
                    medicationName = firstDrug
                }
                backup.doses.append(.init(date: date, medicationName: medicationName, doseText: row[3], doseMg: DoseAmount.milligrams(from: row[3])))
            case "bölge", "bolge":
                backup.sites.append(.init(date: date, site: row[2]))
            case "kilo":
                if let kg = Weight.parse(row[3], locale: NumberLocale.csv) {
                    backup.weights.append(.init(date: date, kg: kg))
                }
            case "belirti":
                backup.symptoms.append(.init(date: date, kind: row[2], severity: row[3]))
            case "alışkanlık", "aliskanlik":
                let glasses = Int(row[2].filter(\.isNumber)) ?? 0
                backup.habits.append(.init(date: date, waterGlasses: glasses, proteinMarked: row[3].contains("var")))
            case "kutu":
                let price = Money.parse(row[3], locale: NumberLocale.csv) ?? 0
                if backup.currencyCode == nil, let currency = Currency.fromCSVValue(row[3]) {
                    backup.currencyCode = currency.rawValue
                }
                let box = boxDetail(row[2])
                backup.boxes.append(.init(date: date, doseText: box.doseText, vialCount: box.vialCount, dosesPerPen: box.dosesPerPen, pricePaid: price))
            case "cevap":
                backup.answers.append(.init(date: date, questionID: row[2], answer: row[3]))
            default:
                break
            }
        }
        return backup.medications.isEmpty && backup.doses.isEmpty && backup.weights.isEmpty ? nil : backup
    }

    /// "4 · 5 mg" veya "4 · 5 mg · 4 doz". Eski tek parca metin: 1 kalem, metin doz.
    static func boxDetail(_ text: String) -> (vialCount: Int, doseText: String, dosesPerPen: Int) {
        let parts = text.components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 2, let count = Int(parts[0]), count > 0 else { return (1, text, 1) }
        var perPen = 1
        if parts.count >= 3, parts[2].hasSuffix("doz"), let value = Int(parts[2].filter(\.isNumber)), value > 0 {
            perPen = value
        }
        return (count, parts[1], perPen)
    }

    private static func interval(from text: String) -> Int {
        let digits = text.split(whereSeparator: { !$0.isNumber })
        return Int(digits.first ?? "7") ?? 7
    }

    private static func day(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: text)
    }

    /// Tirnak icindeki noktali virgul ve satir sonunu korur.
    static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let characters = Array(text)
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if inQuotes {
                if character == "\"" {
                    if index + 1 < characters.count, characters[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
            } else if character == "\"" {
                inQuotes = true
            } else if character == ";" {
                row.append(field)
                field = ""
            } else if character == "\n" || character == "\r" {
                if character == "\r", index + 1 < characters.count, characters[index + 1] == "\n" { index += 1 }
                row.append(field)
                if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
                row = []
                field = ""
            } else {
                field.append(character)
            }
            index += 1
        }
        row.append(field)
        if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
        return rows
    }
}
