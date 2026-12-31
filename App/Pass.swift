import StoreKit
import Combine
import Foundation

/// Abonnement Widgette Pass (StoreKit 2)
@MainActor
final class Pass: ObservableObject {
    static let identifiant = "fr.widgette.meswidgets.pass.mensuel"
    static let limiteGratuite = 3

    @Published var produit: Product?
    @Published private(set) var abonne = false
    @Published var message: String?

#if MODE_TEST
    @Published var test = UserDefaults.standard.bool(forKey: "passTest") {
        didSet { UserDefaults.standard.set(test, forKey: "passTest") }
    }
    var actif: Bool { abonne || test }
#else
    var actif: Bool { abonne }
#endif

    private var ecoute: Task<Void, Never>?

    init() {
        ecoute = Task { [weak self] in
            for await resultat in Transaction.updates {
                if case .verified(let transaction) = resultat { await transaction.finish() }
                await self?.actualiser()
            }
        }
        Task { await charger() }
    }

    func charger() async {
        produit = try? await Product.products(for: [Pass.identifiant]).first
        await actualiser()
    }

    func actualiser() async {
        var trouve = false
        for await resultat in Transaction.currentEntitlements {
            if case .verified(let t) = resultat, t.productID == Pass.identifiant, t.revocationDate == nil {
                trouve = true
            }
        }
        abonne = trouve
    }

    func acheter() async {
        guard let produit else { return }
        do {
            if case .success(let resultat) = try await produit.purchase(),
               case .verified(let transaction) = resultat {
                await transaction.finish()
                await actualiser()
            }
        } catch {
            message = error.localizedDescription
        }
    }

    func restaurer() async {
        do {
            try await AppStore.sync()
            await actualiser()
            if !abonne { message = "Aucun abonnement actif trouvé." }
        } catch {
            message = error.localizedDescription
        }
    }
}
