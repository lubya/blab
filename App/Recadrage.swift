import SwiftUI

struct Recadrage: View {
    @State var media: Media
    /// Position du curseur : a droite = plus fluide
    @State private var cran = Double(Media.boucles.count - 1)
    let nomParDefaut: String
    let termine: () -> Void

    @Environment(\.dismiss) private var fermer
    @State private var nom = ""
    @State private var taille = Taille.petit
    @State private var zoom: CGFloat = 1
    @State private var zoomDebut: CGFloat = 1
    @State private var decalage = CGSize.zero
    @State private var decalageDebut = CGSize.zero
    @State private var erreur: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Taille", selection: $taille) {
                    ForEach(Taille.allCases) { Text($0.nom).tag($0) }
                }
                .pickerStyle(.segmented)

                cadre
                    .frame(width: taille.points.width, height: taille.points.height)

                Text("Glisse pour déplacer, pince pour zoomer")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Recentrer") { recentrer() }
                if media.estAnime { reglageFPS }
                TextField(nomParDefaut, text: $nom).textFieldStyle(.roundedBorder)
                if let erreur { Text(erreur).foregroundStyle(.red) }
                Spacer()
            }
            .padding()
            .onChange(of: taille) { _, _ in recentrer() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { enregistrer() } }
            }
        }
    }

    private var boucle: Int { Media.boucles[Media.boucles.count - 1 - Int(cran)] }

    private var reglageFPS: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Fluidité : \(String(format: "%g", Double(Media.nombreImages) / Double(boucle))) FPS")
                Spacer()
                Text("Boucle de \(boucle) s · GIF : \(String(format: "%.1f", media.dureeTotale)) s")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            Slider(value: $cran, in: 0...Double(Media.boucles.count - 1), step: 1) { enCours in
                if !enCours { media.generer(boucle: boucle) }
            }
            Text("Moins de FPS = une partie plus longue du GIF")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var cadre: some View {
        TimelineView(.animation) { contexte in
            let image = imageA(contexte.date)
            let w = taille.points.width
            let h = taille.points.height
            let echelle = max(w / image.size.width, h / image.size.height) * zoom
            Image(uiImage: image)
                .resizable()
                .frame(width: image.size.width * echelle, height: image.size.height * echelle)
                .offset(x: decalage.width * w, y: decalage.height * h)
                .frame(width: w, height: h)
                .clipShape(RoundedRectangle(cornerRadius: 22))
        }
        .background(Color.gray.opacity(0.2), in: RoundedRectangle(cornerRadius: 22))
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { g in
                    decalage = CGSize(
                        width: decalageDebut.width + g.translation.width / taille.points.width,
                        height: decalageDebut.height + g.translation.height / taille.points.height)
                }
                .onEnded { _ in decalageDebut = decalage }
                .simultaneously(with:
                    MagnifyGesture()
                        .onChanged { g in zoom = min(max(zoomDebut * g.magnification, 0.3), 8) }
                        .onEnded { _ in zoomDebut = zoom })
        )
    }

    private func imageA(_ date: Date) -> UIImage {
        guard media.duree > 0 else { return media.images[0] }
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: media.duree)
        let i = Int(t / media.duree * Double(media.images.count))
        return media.images[min(i, media.images.count - 1)]
    }

    private func recentrer() {
        zoom = 1; zoomDebut = 1; decalage = .zero; decalageDebut = .zero
    }

    private func enregistrer() {
        let images = media.recadrer(taille: taille, zoom: zoom, decalage: decalage)
        let creation = Creation(id: UUID(), nom: nom.isEmpty ? nomParDefaut : nom, taille: taille,
                                nombreImages: images.count, duree: media.duree)
        do {
            try Store.ajouter(creation, images: images)
            termine()
            fermer()
        } catch {
            erreur = error.localizedDescription
        }
    }
}
