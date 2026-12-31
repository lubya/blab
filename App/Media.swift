import ImageIO
import UIKit

struct Media {
    /// Images de l'apercu et du widget
    var images: [UIImage] = []
    /// Duree de la boucle en secondes (0 pour une image fixe)
    var duree: Double = 0
    /// Duree du GIF d'origine
    private(set) var dureeTotale: Double = 0

    var estAnime: Bool { fins.count > 1 }

    private let source: CGImageSource
    /// Instant de fin de chaque image du GIF
    private var fins: [Double] = []

    static let nombreImages = 48
    /// Durees de boucle possibles : 2 s = 24 FPS ... 6 s = 8 FPS
    static let boucles = [2, 3, 4, 5, 6]

    init?(_ data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        self.source = source
        let total = CGImageSourceGetCount(source)
        guard total > 0 else { return nil }

        if CGImageSourceGetType(source) as String? == "com.compuserve.gif", total > 1 {
            var temps = 0.0
            for i in 0..<total {
                let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
                let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
                let d = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                    ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
                temps += d < 0.02 ? 0.1 : d
                fins.append(temps)
            }
            dureeTotale = temps
        }
        generer(boucle: Media.boucles[0])
        if images.isEmpty { return nil }
    }

    /// 48 images par boucle : une boucle plus longue = moins de FPS
    mutating func generer(boucle: Int) {
        guard estAnime else {
            images = [decoder(0, taille: 1600)].compactMap { $0 }
            duree = 0
            return
        }
        duree = Double(boucle)
        // Un GIF court est repete un nombre entier de fois pour boucler sans saut.
        // Un GIF long est coupe a la duree de la boucle.
        let lu = dureeTotale <= duree
            ? max(1, (duree / dureeTotale).rounded()) * dureeTotale
            : duree
        var cache: [Int: UIImage] = [:]
        var resultat: [UIImage] = []
        for k in 0..<Media.nombreImages {
            let t = (lu * (Double(k) + 0.5) / Double(Media.nombreImages))
                .truncatingRemainder(dividingBy: dureeTotale)
            let i = fins.firstIndex { t < $0 } ?? fins.count - 1
            if cache[i] == nil { cache[i] = decoder(i, taille: 600) }
            if let image = cache[i] { resultat.append(image) }
        }
        images = resultat
    }

    /// Reduit l'image des la lecture pour limiter la memoire
    private func decoder(_ index: Int, taille: Int) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: taille
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
            .map { UIImage(cgImage: $0) }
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
