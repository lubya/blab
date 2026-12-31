import AppIntents
import SwiftUI
import WidgetKit

struct CreationEntity: AppEntity {
    let id: UUID
    let nom: String
    let detail: String
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Image"
    static var defaultQuery = CreationQuery()
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(nom)", subtitle: "\(detail)")
    }
    init(_ c: Creation) { id = c.id; nom = c.nom; detail = c.taille.nom }
}

struct CreationQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [CreationEntity] {
        Store.liste().filter { identifiers.contains($0.id) }.map(CreationEntity.init)
    }
    func suggestedEntities() async throws -> [CreationEntity] {
        Store.liste().map(CreationEntity.init)
    }
}

struct ChoixImage: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choisir une image"
    @Parameter(title: "Image") var image: CreationEntity?
}

struct Entree: TimelineEntry {
    let date: Date
    let creation: Creation?
}

struct Fournisseur: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entree { Entree(date: .now, creation: nil) }

    func snapshot(for configuration: ChoixImage, in context: Context) async -> Entree {
        entree(configuration, context.family)
    }

    func timeline(for configuration: ChoixImage, in context: Context) async -> Timeline<Entree> {
        Timeline(entries: [entree(configuration, context.family)], policy: .never)
    }

    private func entree(_ config: ChoixImage, _ famille: WidgetFamily) -> Entree {
        let taille: Taille = famille == .systemSmall ? .petit : famille == .systemMedium ? .moyen : .grand
        let liste = Store.liste()
        let choisie = liste.first { $0.id == config.image?.id }
        return Entree(date: .now, creation: choisie ?? liste.last { $0.taille == taille })
    }
}

/// Texte minuteur affiche avec une police speciale : carre plein pendant 1 s
/// toutes les "boucle" secondes, invisible le reste du temps. iOS le met a jour seul.
struct Clignotant: View {
    let depart: Date
    let boucle: Int
    let cote: CGFloat

    var body: some View {
        Text(depart, style: .timer)
            .font(.custom("ClignoteP\(boucle)", fixedSize: cote))
            .lineLimit(1)
            // on garde seulement le dernier caractere (les secondes), au centre
            .frame(width: cote * 9, height: cote)
            .multilineTextAlignment(.trailing)
            .offset(x: -cote * 4)
            .frame(width: cote, height: cote)
            .clipped()
    }
}

/// Toutes les images sont empilees ; deux masques clignotants decales
/// ne laissent voir chacune que pendant sa part de la boucle
struct GifAnime: View {
    let images: [UIImage]
    let boucle: Int
    let date: Date
    let cadre: CGSize

    var body: some View {
        let cote = max(cadre.width, cadre.height)
        let pas = Double(boucle) / Double(images.count)
        // dans le passe, pour que tous les minuteurs soient deja lances
        let base = Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.rounded(.down) - 120)
        ZStack {
            ForEach(images.indices, id: \.self) { i in
                Image(uiImage: images[i])
                    .resizable()
                    .scaledToFill()
                    .frame(width: cadre.width, height: cadre.height)
                    .clipped()
                    .mask(Clignotant(depart: base.addingTimeInterval(Double(i) * pas),
                                     boucle: boucle, cote: cote))
                    // 5 ms de recouvrement pour eviter un clignotement entre deux images
                    .mask(Clignotant(depart: base.addingTimeInterval(Double(i + 1) * pas - 1 + 0.005),
                                     boucle: boucle, cote: cote))
            }
        }
        .frame(width: cadre.width, height: cadre.height)
    }
}

struct Vue: View {
    let entree: Entree
    var body: some View {
        GeometryReader { geo in
            let images = entree.creation.map(Store.images) ?? []
            if images.count > 1, let c = entree.creation {
                GifAnime(images: images, boucle: min(max(Int(c.duree.rounded()), 2), 6),
                         date: entree.date, cadre: geo.size)
            } else if let image = images.first {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            } else {
                Text("Ajoute une image dans l'appli, puis modifie ce widget")
                    .font(.caption).multilineTextAlignment(.center).padding()
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }
}

@main
struct Widgette: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MesWidgets", intent: ChoixImage.self, provider: Fournisseur()) { e in
            Vue(entree: e).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Widgette")
        .description("Une image ou un GIF")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
