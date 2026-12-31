import AppIntents
import ClockHandRotationEffect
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

/// Grand arc presque droit qui sert de masque
struct Arc: Shape {
    let debut: Double
    let fin: Double
    let rayon: Double
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: rayon,
                 startAngle: .degrees(debut), endAngle: .degrees(fin), clockwise: false)
        return p
    }
}

/// Toutes les images sont empilees ; le masque tournant n'en montre qu'une a la fois
struct GifAnime: View {
    let images: [UIImage]
    let duree: Double
    let cadre: CGSize

    var body: some View {
        let cote = max(cadre.width, cadre.height)
        let rayon = Double(cote) * 50
        let angle = 360.0 / Double(images.count)
        ZStack {
            ForEach(images.indices, id: \.self) { i in
                Image(uiImage: images[i])
                    .resizable()
                    .scaledToFill()
                    .frame(width: cadre.width, height: cadre.height)
                    .clipped()
                    .mask(
                        Arc(debut: -angle * Double(i + 1), fin: -angle * Double(i), rayon: rayon)
                            .stroke(style: StrokeStyle(lineWidth: cote * 1.5, lineCap: .butt))
                            .frame(width: cadre.width, height: cadre.height)
                            .clockHandRotationEffect(period: duree)
                            .offset(y: rayon)
                    )
            }
        }
    }
}

struct Vue: View {
    let entree: Entree
    var body: some View {
        GeometryReader { geo in
            let images = entree.creation.map(Store.images) ?? []
            if images.count > 1, let c = entree.creation {
                GifAnime(images: images, duree: c.duree, cadre: geo.size)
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
struct MesWidgets: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MesWidgets", intent: ChoixImage.self, provider: Fournisseur()) { e in
            Vue(entree: e).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Mes Widgets")
        .description("Une image ou un GIF")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
