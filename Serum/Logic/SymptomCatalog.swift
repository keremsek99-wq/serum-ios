import Foundation

/// Kullanicinin kendi isaretledigi belirti. Uygulama bunu yorumlamaz.
enum SymptomCatalog {
    static let kinds = ["Bulantı", "Kabızlık", "İshal", "Yorgunluk", "Baş ağrısı", "İştahsızlık", "Diğer"]
    static let severities = ["Hafif", "Orta", "Şiddetli"]
}
