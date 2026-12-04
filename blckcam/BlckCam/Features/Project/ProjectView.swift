import SwiftUI

struct ProjectView: View {
    let projectID: UUID
    let onNewScan: () -> Void

    @Environment(ProjectStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            if let p = store.project(projectID) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        stat("\(p.rooms.count)", p.rooms.count == 1 ? "cômodo" : "cômodos")
                        stat(Fmt.area(p.totalArea), "área total")
                    }
                    .bcCard(padding: 16, radius: 24)

                    Button(action: onNewScan) {
                        Label("Escanear cômodo", systemImage: "viewfinder")
                    }
                    .buttonStyle(AccentButtonStyle())

                    if p.rooms.isEmpty {
                        Text("Nenhum cômodo escaneado neste projeto.")
                            .font(.urb(15)).foregroundStyle(BC.mut)
                    }
                    ForEach(p.rooms) { r in
                        NavigationLink(value: Route.room(project: p.id, room: r.id)) {
                            RoomRow(room: r)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
            }
        }
        .background(BC.bg.ignoresSafeArea())
        .navigationTitle(store.project(projectID)?.name ?? "")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { newName = store.project(projectID)?.name ?? ""; renaming = true } label: {
                        Label("Renomear projeto", systemImage: "pencil")
                    }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Excluir projeto", systemImage: "trash")
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .alert("Nome do projeto", isPresented: $renaming) {
            TextField("Nome", text: $newName)
            Button("Salvar") {
                let n = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !n.isEmpty { store.renameProject(projectID, to: n) }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog("Excluir o projeto e todos os cômodos?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Excluir", role: .destructive) {
                store.deleteProject(projectID)
                dismiss()
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.urb(24, .medium))
            Text(label).font(.urb(13)).foregroundStyle(BC.mut)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RoomRow: View {
    let room: RoomScan

    var body: some View {
        HStack(spacing: 14) {
            Thumbnail(roomID: room.id).frame(width: 96, height: 76)
            VStack(alignment: .leading, spacing: 3) {
                Text(room.name).font(.urb(17, .semibold))
                Text("\(Fmt.area(room.areaM2)) · \(room.wallCount) paredes").font(.urb(13)).foregroundStyle(BC.mut)
                Text("\(room.variations.count) \(room.variations.count == 1 ? "opção de cor" : "opções de cor")")
                    .font(.urb(12)).foregroundStyle(BC.acc)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(BC.mut)
        }
        .foregroundStyle(BC.ink)
        .bcCard(padding: 10, radius: 24)
    }
}
