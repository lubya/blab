import SwiftUI
import UIKit

enum Taille: String, Codable, CaseIterable, Identifiable {
    case petit, moyen, grand
    var id: String { rawValue }
    var nom: String { rawValue.capitalized }
    /// Dimensions du widget en points sur iPhone 12 Pro
    var points: CGSize {
        switch self {
        case .petit: return CGSize(width: 158, height: 158)
        case .moyen: return CGSize(width: 338, height: 158)
        case .grand: return CGSize(width: 338, height: 354)
        }
    }
    var ratio: CGFloat { points.width / points.height }
}

struct Creation: Codable, Identifiable, Hashable {
    var id: UUID
    var nom: String
    var taille: Taille
    var nombreImages: Int
    var duree: Double
}

enum Store {
    /// SideStore renomme le groupe (suffixe propre a ton compte).
    /// Le vrai nom est lu dans le profil de signature installe avec l'appli.
    static var groupesDuProfil: [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let texte = String(data: data, encoding: .isoLatin1),
              let debut = texte.range(of: "<?xml"),
              let fin = texte.range(of: "</plist>", range: debut.upperBound..<texte.endIndex),
              let xml = String(texte[debut.lowerBound..<fin.upperBound]).data(using: .isoLatin1),
              let plist = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil),
              let profil = plist as? [String: Any],
              let droits = profil["Entitlements"] as? [String: Any]
        else { return [] }
        return droits["com.apple.security.application-groups"] as? [String] ?? []
    }

    static var groupe: String {
        let groupes = groupesDuProfil
        return groupes.first { $0.contains("meswidgets") }
            ?? groupes.first
            ?? "group.fr.widgette.meswidgets"
    }

    static var racine: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupe)
    }

    static func dossier(_ id: UUID) -> URL? {
        racine?.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    static func liste() -> [Creation] {
        guard let url = racine?.appendingPathComponent("liste.json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Creation].self, from: data)) ?? []
    }

    static func ecrire(_ liste: [Creation]) throws {
        guard let url = racine?.appendingPathComponent("liste.json") else { throw Erreur.groupe }
        try JSONEncoder().encode(liste).write(to: url, options: .atomic)
    }

    static func ajouter(_ creation: Creation, images: [UIImage]) throws {
        guard let dir = dossier(creation.id) else { throw Erreur.groupe }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (i, image) in images.enumerated() {
            try compresser(image)?.write(to: dir.appendingPathComponent("\(i).img"))
        }
        try ecrire(liste() + [creation])
    }

    static func supprimer(_ creation: Creation) {
        if let dir = dossier(creation.id) { try? FileManager.default.removeItem(at: dir) }
        try? ecrire(liste().filter { $0.id != creation.id })
    }

    /// JPEG (bien plus leger) si l'image est opaque, PNG si elle a de la transparence
    static func compresser(_ image: UIImage) -> Data? {
        transparente(image) ? image.pngData() : image.jpegData(compressionQuality: 0.8)
    }

    private static func transparente(_ image: UIImage) -> Bool {
        guard let cg = image.cgImage else { return true }
        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        return pixels.withUnsafeMutableBytes { tampon -> Bool in
            guard let ctx = CGContext(data: tampon.baseAddress, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return true }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return stride(from: 3, to: tampon.count, by: 4).contains { tampon[$0] < 250 }
        }
    }

    static func image(_ creation: Creation, _ index: Int) -> UIImage? {
        guard let dir = dossier(creation.id) else { return nil }
        // "png" : images enregistrees par la premiere version
        return UIImage(contentsOfFile: dir.appendingPathComponent("\(index).img").path)
            ?? UIImage(contentsOfFile: dir.appendingPathComponent("\(index).png").path)
    }

    static func images(_ creation: Creation) -> [UIImage] {
        (0..<creation.nombreImages).compactMap { image(creation, $0) }
    }

    enum Erreur: LocalizedError {
        case groupe
        var errorDescription: String? {
            "Stockage partagé inaccessible. Groupes du profil : " + (Store.groupesDuProfil.isEmpty ? "aucun" : Store.groupesDuProfil.joined(separator: ", "))
        }
    }
}
