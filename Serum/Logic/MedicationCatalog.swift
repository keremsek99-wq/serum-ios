import Foundation

/// Ilacin nasil alindigi. Stok birimi ve enjeksiyon bolgesi buna gore secilir.
enum MedicationRoute: String, Hashable {
    case injection
    case oral
}

/// Kurulumda ve ayarlarda sunulan hazir secenek. Marka adi da molekül de secilebilir.
/// Yarilanma omru ve basamaklar urun bilgisinden alinmistir; doz onerisi degildir.
struct MedicationPreset: Identifiable, Hashable {
    let id: String
    let title: String
    let molecule: String
    let halfLifeDays: Double?
    let intervalDays: Int
    /// Tipik kalem veya tablet basamaklari. Bos ise yalnizca serbest metin.
    let strengths: [String]
    /// Urun bilgisindeki tipik basamak. Bos ise gosterilmez. Oneri degildir.
    let scheduleHint: String
    let route: MedicationRoute
    /// Listede markanin altinda gorunen kisa satir.
    let detail: String

    var isCustom: Bool { id == "diger" }
    var stockUnit: String { route == .oral ? "tablet" : "kalem" }

    /// Yarilanma omru kaynaklari (tibbi tavsiye degil):
    /// - Semaglutid yaklasik 1 hafta. Ozempic, Wegovy ve Rybelsus ABD urun bilgisi bolum 12.3:
    ///   "elimination half-life of semaglutide is approximately 1 week".
    ///   Ozempic/Wegovy haftada bir; Rybelsus agizdan her gun (ayni terminal omur).
    ///   Doz basamaklari bolum 2: Ozempic 0,25 / 0,5 / 1 / 2 mg; Wegovy 0,25 / 0,5 / 1 / 1,7 / 2,4 mg;
    ///   Rybelsus 3 / 7 / 14 mg. Artislar genellikle en az 4 hafta (Rybelsus'ta 30 gun).
    /// - Tirzepatid yaklasik 5 gun, haftada bir. Mounjaro ve Zepbound urun bilgisi 12.3.
    ///   Basamaklar 2,5 mg'dan 15 mg'a, 2,5 mg adimlar, en az 4 hafta.
    /// - Retatrutid arastirma asamasinda, haftada bir, insan yarilanma omru yaklasik 6 gun.
    ///   Coskun et al., Cell Metabolism 2022 (LY3437943). Faz 2 idame kollari 1, 4, 8 ve 12 mg;
    ///   bazi kollar 2 mg ile baslar. Jastreboff et al., N Engl J Med 2023;389:514-526.
    /// - Liraglutid yaklasik 13 saat, her gun. Saxenda ve Victoza urun bilgisi 12.3.
    ///   Saxenda 0,6'dan 3 mg'a haftalik 0,6 mg artis. Victoza 0,6 / 1,2 / 1,8 mg.
    /// - Dulaglutid yaklasik 5 gun, haftada bir. Trulicity urun bilgisi 12.3.
    ///   Basamaklar 0,75 / 1,5 / 3 / 4,5 mg, en az 4 hafta.
    /// Gunluk ilaclar takvimde 1 gun aralik kullanir. Yarilanma omru kesirli gun olabilir
    /// (13 saat = 13/24). Hatirlatma ve halka takvim gunune bagli oldugu icin aralik kesirli degil.
    static let semaglutideHalfLifeDays = 7.0
    static let tirzepatideHalfLifeDays = 5.0
    static let liraglutideHalfLifeDays = 13.0 / 24.0
    static let dulaglutideHalfLifeDays = 5.0

    static let moleculeOrder = ["Tirzepatid", "Semaglutid", "Liraglutid", "Dulaglutid", "Diğer"]

    static let tirzepatideStrengths = ["2,5 mg", "5 mg", "7,5 mg", "10 mg", "12,5 mg", "15 mg"]

    static let all: [MedicationPreset] = [
        MedicationPreset(
            id: "tirzepatid",
            title: "Tirzepatid",
            molecule: "Tirzepatid",
            halfLifeDays: tirzepatideHalfLifeDays,
            intervalDays: 7,
            strengths: tirzepatideStrengths,
            scheduleHint: String(localized: "Jenerik tirzepatid. Tipik basamaklar 2,5 → 15 mg, 2,5 mg adımlarla, haftada bir, genellikle en az 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · jenerik")
        ),
        MedicationPreset(
            id: "mounjaro",
            title: "Mounjaro",
            molecule: "Tirzepatid",
            halfLifeDays: tirzepatideHalfLifeDays,
            intervalDays: 7,
            strengths: tirzepatideStrengths,
            scheduleHint: String(localized: "Mounjaro ürün bilgisi: 2,5 → 5 → 7,5 → 10 → 12,5 → 15 mg, haftada bir. Artışlar genellikle en az 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · 2,5–15 mg")
        ),
        MedicationPreset(
            id: "zepbound",
            title: "Zepbound",
            molecule: "Tirzepatid",
            halfLifeDays: tirzepatideHalfLifeDays,
            intervalDays: 7,
            strengths: tirzepatideStrengths,
            scheduleHint: String(localized: "Zepbound, Mounjaro ile aynı molekül. Tipik basamaklar 2,5 → 15 mg, haftada bir, genellikle en az 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · 2,5–15 mg")
        ),
        MedicationPreset(
            id: "semaglutid",
            title: "Semaglutid",
            molecule: "Semaglutid",
            halfLifeDays: semaglutideHalfLifeDays,
            intervalDays: 7,
            strengths: ["0,25 mg", "0,5 mg", "1 mg", "1,7 mg", "2 mg", "2,4 mg"],
            scheduleHint: String(localized: "Jenerik semaglutid, haftada bir. Kalem basamakları markaya göre değişir: Ozempic 0,25–2 mg, Wegovy 0,25–2,4 mg. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · jenerik")
        ),
        MedicationPreset(
            id: "ozempic",
            title: "Ozempic",
            molecule: "Semaglutid",
            halfLifeDays: semaglutideHalfLifeDays,
            intervalDays: 7,
            strengths: ["0,25 mg", "0,5 mg", "1 mg", "2 mg"],
            scheduleHint: String(localized: "Ozempic ürün bilgisi: 0,25 → 0,5 → 1 → 2 mg, haftada bir. Artışlar genellikle en az 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · 0,25–2 mg")
        ),
        MedicationPreset(
            id: "wegovy",
            title: "Wegovy",
            molecule: "Semaglutid",
            halfLifeDays: semaglutideHalfLifeDays,
            intervalDays: 7,
            strengths: ["0,25 mg", "0,5 mg", "1 mg", "1,7 mg", "2,4 mg"],
            scheduleHint: String(localized: "Wegovy ürün bilgisi: 0,25 → 0,5 → 1 → 1,7 → 2,4 mg, haftada bir, basamaklar genellikle 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · 0,25–2,4 mg")
        ),
        MedicationPreset(
            id: "rybelsus",
            title: "Rybelsus",
            molecule: "Semaglutid",
            halfLifeDays: semaglutideHalfLifeDays,
            intervalDays: 1,
            strengths: ["3 mg", "7 mg", "14 mg"],
            scheduleHint: String(localized: "Rybelsus ağızdan, her gün. Ürün bilgisinde 3 mg (30 gün), sonra 7 mg, gerekirse 14 mg. Enjeksiyon kalemi değildir. Serum doz önermez."),
            route: .oral,
            detail: String(localized: "ağızdan, her gün · 3–14 mg")
        ),
        MedicationPreset(
            id: "saxenda",
            title: "Saxenda",
            molecule: "Liraglutid",
            halfLifeDays: liraglutideHalfLifeDays,
            intervalDays: 1,
            strengths: ["0,6 mg", "1,2 mg", "1,8 mg", "2,4 mg", "3 mg"],
            scheduleHint: String(localized: "Saxenda ürün bilgisi: her gün, 0,6 mg ile başlayıp haftada 0,6 mg artış, 3 mg'a kadar. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "her gün · 0,6–3 mg")
        ),
        MedicationPreset(
            id: "victoza",
            title: "Victoza",
            molecule: "Liraglutid",
            halfLifeDays: liraglutideHalfLifeDays,
            intervalDays: 1,
            strengths: ["0,6 mg", "1,2 mg", "1,8 mg"],
            scheduleHint: String(localized: "Victoza ürün bilgisi: her gün, 0,6 mg bir hafta, sonra 1,2 mg, gerekirse 1,8 mg. Saxenda ile aynı molekül, farklı kalem. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "her gün · 0,6–1,8 mg")
        ),
        MedicationPreset(
            id: "trulicity",
            title: "Trulicity",
            molecule: "Dulaglutid",
            halfLifeDays: dulaglutideHalfLifeDays,
            intervalDays: 7,
            strengths: ["0,75 mg", "1,5 mg", "3 mg", "4,5 mg"],
            scheduleHint: String(localized: "Trulicity ürün bilgisi: 0,75 → 1,5 → 3 → 4,5 mg, haftada bir. Artışlar genellikle en az 4 hafta. Serum doz önermez."),
            route: .injection,
            detail: String(localized: "haftada bir · 0,75–4,5 mg")
        ),
        MedicationPreset(
            id: "diger",
            title: "Diğer",
            molecule: "Diğer",
            halfLifeDays: nil,
            intervalDays: 7,
            strengths: [],
            scheduleHint: "",
            route: .injection,
            detail: String(localized: "listede yoksa")
        )
    ]

    /// Kayitli ad degismez (ilac eslesmesi ve yedek buna bagli); yalnizca ekranda
    /// molekul adlari telefonun diline gore yazilir: Tirzepatid -> Tirzepatide.
    static func displayName(_ stored: String) -> String {
        switch stored {
        case "Tirzepatid": return String(localized: "Tirzepatid", comment: "Molecule name")
        case "Semaglutid": return String(localized: "Semaglutid", comment: "Molecule name")
        case "Liraglutid": return String(localized: "Liraglutid", comment: "Molecule name")
        case "Dulaglutid": return String(localized: "Dulaglutid", comment: "Molecule name")
        case "Diğer": return String(localized: "Diğer", comment: "Other medicine")
        default: return stored
        }
    }

    static var diger: MedicationPreset { all.first { $0.id == "diger" }! }

    static func matching(name: String) -> MedicationPreset? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return all.first {
            $0.title.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR")) == .orderedSame
                || displayName($0.title).compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    static func filtered(query: String) -> [MedicationPreset] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.title.localizedStandardContains(trimmed)
                || $0.molecule.localizedStandardContains(trimmed)
                || displayName($0.molecule).localizedStandardContains(trimmed)
                || $0.detail.localizedStandardContains(trimmed)
        }
    }

    static func grouped(matching query: String) -> [MedicationGroup] {
        let visible = Set(filtered(query: query).map(\.id))
        return moleculeOrder.compactMap { molecule in
            let presets = all.filter { $0.molecule == molecule && visible.contains($0.id) }
            guard !presets.isEmpty else { return nil }
            return MedicationGroup(molecule: molecule, presets: presets)
        }
    }
}

struct MedicationGroup: Identifiable, Equatable {
    let molecule: String
    let presets: [MedicationPreset]
    var id: String { molecule }
}

/// Kayda yazilacak ilac profili. SwiftData modelinden bagimsiz.
struct StoredMedicationProfile: Equatable {
    var name: String
    var halfLifeDays: Double?
    var intervalDays: Int
}

struct MedicationDraft: Equatable {
    var preset: MedicationPreset
    var customName: String
    var daily: Bool
}

enum MedicationEdit {
    /// Kayitli ada gore liste secimi. Bilinmeyen ad "Diger" ve ozel isim olur.
    static func resolved(storedName: String, intervalDays: Int) -> MedicationDraft {
        if let preset = MedicationPreset.matching(name: storedName), !preset.isCustom {
            return MedicationDraft(preset: preset, customName: "", daily: preset.intervalDays == 1)
        }
        return MedicationDraft(preset: .diger, customName: storedName, daily: intervalDays == 1)
    }

    /// Diger'de bos ad kaydedilmez. Yarilanma omru bos ise seviye gosterilmez.
    /// Aralik verilmezse gunluk anahtari 1, aksi halde hazir aralik kullanilir.
    static func profile(
        preset: MedicationPreset,
        customName: String,
        daily: Bool,
        intervalDays: Int? = nil,
        halfLifeDays: Double? = nil
    ) -> StoredMedicationProfile? {
        if preset.isCustom {
            let name = customName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let interval = max(1, intervalDays ?? (daily ? 1 : preset.intervalDays))
            let halfLife = (halfLifeDays ?? 0) > 0 ? halfLifeDays : nil
            return StoredMedicationProfile(name: name, halfLifeDays: halfLife, intervalDays: interval)
        }
        return StoredMedicationProfile(name: preset.title, halfLifeDays: preset.halfLifeDays, intervalDays: preset.intervalDays)
    }
}
