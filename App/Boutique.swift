import StoreKit
import SwiftUI

struct Boutique: View {
    @EnvironmentObject private var pass: Pass
    @State private var gestion = false

    /// Conditions d'utilisation standard d'Apple
    private let conditions = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// A REMPLIR avant publication : adresse de ta politique de confidentialite
    private let confidentialite = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("Widgette Pass")
                    .font(.system(size: 40, weight: .bold, design: .rounded))

                VStack(alignment: .leading, spacing: 16) {
                    avantage("Images et GIF en widget illimités", "infinity",
                             "Version gratuite : \(Pass.limiteGratuite)")
                    avantage("Aucune publicité", "nosign", nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))

                if pass.actif {
                    Label("Abonnement actif", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    Button("Annuler l'abonnement", role: .destructive) { gestion = true }
                        .buttonStyle(.bordered)
                } else {
                    Button {
                        Task { await pass.acheter() }
                    } label: {
                        Text("S'abonner : \(pass.produit?.displayPrice ?? "1,50 €") / mois")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(pass.produit == nil)
                    if pass.produit == nil {
                        Text("Abonnement pas encore disponible.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button("Restaurer mes achats") { Task { await pass.restaurer() } }

#if MODE_TEST
                Toggle("Mode test : activer le Pass", isOn: $pass.test)
#endif

                Text("Abonnement mensuel renouvelé automatiquement. Annulable à tout moment dans les réglages de ton compte Apple, au moins 24 h avant la fin de la période en cours.")
                    .font(.caption2).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 16) {
                    Link("Conditions d'utilisation", destination: conditions)
                    if let url = URL(string: confidentialite), !confidentialite.isEmpty {
                        Link("Confidentialité", destination: url)
                    }
                }
                .font(.caption)
            }
            .padding()
        }
        .navigationTitle("Boutique")
        .navigationBarTitleDisplayMode(.inline)
        .manageSubscriptionsSheet(isPresented: $gestion)
        .onChange(of: gestion) { _, ouvert in
            if !ouvert { Task { await pass.actualiser() } }
        }
        .alert(pass.message ?? "", isPresented: Binding(get: { pass.message != nil },
                                                        set: { if !$0 { pass.message = nil } })) {}
    }

    private func avantage(_ titre: String, _ icone: String, _ detail: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icone).font(.title2).frame(width: 32).foregroundStyle(.tint)
            VStack(alignment: .leading) {
                Text(titre).font(.headline)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}
