import PhotosUI
import SwiftUI
import WidgetKit

@main
struct MesWidgetsApp: App {
    var body: some Scene { WindowGroup { Accueil() } }
}

struct Import: Identifiable {
    let id = UUID()
    let media: Media
}

struct Accueil: View {
    @State private var creations = Store.liste()
    @State private var selection: PhotosPickerItem?
    @State private var aRecadrer: Import?
    @State private var erreur: String?

    var body: some View {
        NavigationStack {
            List {
                if Store.racine == nil {
                    Text(Store.Erreur.groupe.localizedDescription).foregroundStyle(.red)
                }
                ForEach(creations) { c in
                    HStack {
                        if let image = Store.images(c).first {
                            Image(uiImage: image).resizable().scaledToFit().frame(width: 64, height: 64)
                        }
                        VStack(alignment: .leading) {
                            Text(c.nom)
                            Text(c.taille.nom + (c.nombreImages > 1 ? " · GIF" : ""))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { index in
                    index.map { creations[$0] }.forEach(Store.supprimer)
                    rafraichir()
                }
            }
            .navigationTitle("Mes Widgets")
            .toolbar {
                PhotosPicker(selection: $selection, matching: .images,
                             preferredItemEncoding: .current) {
                    Image(systemName: "plus")
                }
            }
            .onChange(of: selection) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let media = Media.lire(data) {
                        aRecadrer = Import(media: media)
                    } else {
                        erreur = "Impossible de lire cette image."
                    }
                    selection = nil
                }
            }
            .sheet(item: $aRecadrer) { i in
                Recadrage(media: i.media, nomParDefaut: "Image \(creations.count + 1)") { rafraichir() }
            }
            .alert(erreur ?? "", isPresented: Binding(get: { erreur != nil },
                                                      set: { if !$0 { erreur = nil } })) {}
        }
    }

    private func rafraichir() {
        creations = Store.liste()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
