import RoomPlan
import SwiftUI

struct HomeView: View {
    /// Abre o fluxo de novo scan (com projeto pré-selecionado, se houver).
    let onNewScan: (UUID?) -> Void

    @Environment(ProjectStore.self) private var store
    @State private var comingSoon: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                hero
                if !RoomCaptureSession.isSupported {
                    WarningNote(text: "Este aparelho não tem LiDAR, então o scan de cômodos não vai funcionar. Use um iPhone Pro (12 Pro ou mais novo).")
                        .bcCard(padding: 16, radius: 24)
                }
                createCard
                projectsSection
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .background(BC.bg.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .alert("Em breve", isPresented: Binding(get: { comingSoon != nil }, set: { if !$0 { comingSoon = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(comingSoon ?? "")
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            Glow(size: 420).offset(x: 190, y: 120)
            VStack(alignment: .leading, spacing: 14) {
                BrandTitle()
                Spacer(minLength: 60)
                Text("Escaneie.\nPlaneje.\nTransforme.")
                    .font(.urb(46, .medium))
                    .lineSpacing(-4)
                Text("Seu ambiente em 3D, com planta e novas cores, direto do iPhone.")
                    .font(.urb(17)).foregroundStyle(Color(hex: "#C9C9CF"))
                    .frame(maxWidth: 280, alignment: .leading)
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, minHeight: 360, alignment: .leading)
        .clipped()
    }

    private var createCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "O que você quer criar?")
            HStack(spacing: 10) {
                createTile("Cômodo", "cube.transparent", primary: true) { onNewScan(nil) }
                createTile("Casa inteira", "house", badge: "em breve") {
                    comingSoon = "Por enquanto, escaneie cada cômodo dentro do mesmo projeto. A junção automática da casa vem numa próxima versão."
                }
                createTile("Objeto 3D", "shippingbox", badge: "fase 2") {
                    comingSoon = "O scan de objetos (para colocar na casa ou imprimir em 3D) é a fase 2 do BlckCam."
                }
            }
        }
        .bcCard()
    }

    private func createTile(_ title: String, _ icon: String, primary: Bool = false, badge: String? = nil,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: icon).font(.system(size: 20, weight: .medium))
                    Spacer()
                    if let badge {
                        Text(badge).font(.urb(10, .semibold))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }
                }
                Spacer()
                Text(title).font(.urb(16, .semibold)).multilineTextAlignment(.leading)
            }
            .foregroundStyle(primary ? BC.accInk : Color(hex: "#E4E4E8"))
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(primary
                          ? AnyShapeStyle(RadialGradient(colors: [Color(hex: "#DBEF90"), Color(hex: "#9BBB36"), Color(hex: "#3D5207")],
                                                         center: .bottom, startRadius: 0, endRadius: 160))
                          : AnyShapeStyle(RadialGradient(colors: [Color(hex: "#3A3A40"), Color(hex: "#1A1A1E"), Color(hex: "#121214")],
                                                         center: .bottom, startRadius: 0, endRadius: 160)))
            }
            .shadow(color: primary ? BC.acc.opacity(0.4) : .clear, radius: 16, y: 8)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var projectsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "Seus projetos")
            if store.projects.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nenhum projeto ainda").font(.urb(18, .medium))
                    Text("Toque em Cômodo para fazer seu primeiro scan. Ele vai criar um projeto (ex.: \"Apartamento\") onde ficam todos os cômodos.")
                        .font(.urb(15)).foregroundStyle(BC.mut)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .bcCard()
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(store.projects) { p in
                        NavigationLink(value: Route.project(p.id)) { ProjectCard(project: p) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ProjectCard: View {
    let project: Project
    @Environment(ProjectStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Thumbnail(roomID: project.rooms.first?.id)
                .frame(height: 120)
            VStack(alignment: .leading, spacing: 2) {
                Text(project.name).font(.urb(16, .semibold)).lineLimit(1)
                Text("\(project.rooms.count) \(project.rooms.count == 1 ? "cômodo" : "cômodos") · \(Fmt.area(project.totalArea))")
                    .font(.urb(13)).foregroundStyle(BC.mut)
            }
            .padding(.horizontal, 4)
        }
        .foregroundStyle(BC.ink)
        .bcCard(padding: 10, radius: 24)
    }
}

/// Miniatura de um cômodo (renderizada ao salvar).
struct Thumbnail: View {
    let roomID: UUID?
    @Environment(ProjectStore.self) private var store

    var body: some View {
        let _ = store.thumbnailVersion
        ZStack {
            BC.s2
            if let roomID, let img = store.thumbnail(for: roomID) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Image(systemName: "cube.transparent").font(.system(size: 28)).foregroundStyle(BC.mut)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
