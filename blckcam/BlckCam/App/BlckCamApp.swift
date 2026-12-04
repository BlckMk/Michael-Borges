import RoomPlan
import SwiftUI
import UIKit

@main
struct BlckCamApp: App {
    @State private var store = ProjectStore()

    init() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = .black
        nav.shadowColor = .clear
        nav.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont(name: "Urbanist-SemiBold", size: 17) ?? .systemFont(ofSize: 17, weight: .semibold),
        ]
        nav.largeTitleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont(name: "Urbanist-Medium", size: 34) ?? .systemFont(ofSize: 34, weight: .medium),
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(BC.acc)
        }
    }
}

enum Route: Hashable {
    case project(UUID)
    case room(project: UUID, room: UUID)
}

/// Pedido de scan: em qual projeto e com que nome.
struct ScanRequest: Identifiable {
    let id = UUID()
    let projectID: UUID
    let roomName: String
}

/// Raiz: navegação + fluxo "novo scan → captura → salvar → abrir o cômodo".
struct RootView: View {
    @Environment(ProjectStore.self) private var store
    @State private var path: [Route] = []
    @State private var newScanFor: NewScanContext?
    @State private var scan: ScanRequest?
    @State private var saveError: String?

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(onNewScan: { newScanFor = NewScanContext(projectID: $0) })
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .project(let id):
                        ProjectView(projectID: id, onNewScan: { newScanFor = NewScanContext(projectID: id) })
                    case .room(let p, let r):
                        RoomDetailView(projectID: p, roomID: r)
                    }
                }
        }
        .sheet(item: $newScanFor) { ctx in
            NewScanSheet(preselectedProject: ctx.projectID) { request in
                newScanFor = nil
                // Pequena espera para a folha fechar antes de abrir a câmera.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { scan = request }
            }
            .presentationDetents([.large])
        }
        .fullScreenCover(item: $scan) { request in
            CaptureScreen(roomName: request.roomName) { captured in
                scan = nil
                guard let captured else { return }
                do {
                    let saved = try store.addRoom(captured, name: request.roomName, to: request.projectID)
                    path = [.project(request.projectID), .room(project: request.projectID, room: saved.id)]
                } catch {
                    saveError = error.localizedDescription
                }
            }
        }
        .alert("Não foi possível salvar o scan", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }
}

struct NewScanContext: Identifiable {
    let id = UUID()
    let projectID: UUID?
}
