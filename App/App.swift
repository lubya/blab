import PhotosUI
import SwiftUI
import WidgetKit

@main
struct WidgetteApp: App {
    @StateObject private var pass = Pass()
    var body: some Scene { WindowGroup { Accueil().environmentObject(pass) } }
}

struct Import: Identifiable {
    let id = UUID()
    let media: Media
}

struct Accueil: View {
    @EnvironmentObject private var pass: Pass
    @State private var boutique = false
    @State private var limite = false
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
                        if let image = Store.image(c, 0) {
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        // Logo : App/Assets.xcassets/Logo.imageset/logo.png
                        Image("Logo").resizable().scaledToFit().frame(width: 32, height: 32)
                        Text("Widgette").font(.title2.bold())
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { barre }
            .navigationDestination(isPresented: $boutique) { Boutique() }
            .alert("Limite atteinte", isPresented: $limite) {
                Button("Voir le Widgette Pass") { boutique = true }
                Button("Plus tard", role: .cancel) {}
            } message: {
                Text("La version gratuite permet \(Pass.limiteGratuite) widgets. Supprime-en un ou passe au Widgette Pass.")
            }
            .onChange(of: selection) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let media = Media(data) {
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

    private var peutAjouter: Bool {
        pass.actif || creations.count < Pass.limiteGratuite
    }

    private var barre: some View {
        ZStack {
            if peutAjouter {
                PhotosPicker(selection: $selection, matching: .images,
                             preferredItemEncoding: .current) { boutonPlus }
            } else {
                Button { limite = true } label: { boutonPlus }
            }
            HStack {
                Spacer()
                Button { boutique = true } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "bag").font(.title2)
                        Text("Boutique").font(.caption)
                    }
                }
                .padding(.trailing, 24)
            }
        }
        .padding(.vertical, 8)
    }

    private var boutonPlus: some View {
        Image(systemName: "plus")
            .font(.system(size: 32, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 72, height: 72)
            .background(Color.accentColor, in: Circle())
            .accessibilityLabel("Ajouter une image")
    }

    private func rafraichir() {
        creations = Store.liste()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
