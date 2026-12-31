import ImageIO
import UIKit

struct Media {
    var images: [UIImage]
    var duree: Double

    static let maxImages = 30

    /// Lit une photo ou un GIF. Les longs GIF sont reduits a 30 images, meme duree.
    static func lire(_ data: Data) -> Media? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let total = CGImageSourceGetCount(source)
        guard total > 0 else { return nil }

        var delais: [Double] = []
        for i in 0..<total {
            let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
            let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let d = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
            delais.append(d < 0.02 ? 0.1 : d)
        }
        let duree = delais.reduce(0, +)

        // Echantillonnage regulier dans le temps, pour respecter les delais variables
        let nombre = total == 1 ? 1 : maxImages
        var indices: [Int] = []
        var fin = delais[0]
        var courant = 0
        for k in 0..<nombre {
            let t = duree * (Double(k) + 0.5) / Double(nombre)
            while t > fin && courant < total - 1 { courant += 1; fin += delais[courant] }
            indices.append(courant)
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: total == 1 ? 2000 : 800
        ]
        var cache: [Int: UIImage] = [:]
        var images: [UIImage] = []
        for i in indices {
            if cache[i] == nil,
               let cg = CGImageSourceCreateThumbnailAtIndex(source, i, options as CFDictionary) {
                cache[i] = UIImage(cgImage: cg)
            }
            if let image = cache[i] { images.append(image) }
        }
        return images.isEmpty ? nil : Media(images: images, duree: total == 1 ? 0 : duree)
    }

    /// Recadrage : zoom >= 1, decalage exprime en fraction du cadre.
    /// La taille finale est limitee pour tenir dans la memoire du widget.
    func recadrer(taille: Taille, zoom: CGFloat, decalage: CGSize) -> [UIImage] {
        let budget: CGFloat = 16_000_000 / 4 / CGFloat(images.count)
        let largeur = min(sqrt(budget * taille.ratio), taille.points.width * 3).rounded(.down)
        let sortie = CGSize(width: largeur, height: (largeur / taille.ratio).rounded(.down))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return images.map { image in
            let echelle = max(sortie.width / image.size.width, sortie.height / image.size.height) * zoom
            let w = image.size.width * echelle
            let h = image.size.height * echelle
            let x = (sortie.width - w) / 2 + decalage.width * sortie.width
            let y = (sortie.height - h) / 2 + decalage.height * sortie.height
            return UIGraphicsImageRenderer(size: sortie, format: format).image { _ in
                image.draw(in: CGRect(x: x, y: y, width: w, height: h))
            }
        }
    }
}
