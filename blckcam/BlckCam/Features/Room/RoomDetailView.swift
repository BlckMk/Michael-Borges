import RoomPlan
import simd
import SwiftUI

/// Tela do cômodo: modelo 3D ou planta, troca de cores por superfície, variações, medição e exportação.
struct RoomDetailView: View {
    let projectID: UUID
    let roomID: UUID

    @Environment(ProjectStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum ViewMode { case model3D, plan }
    private enum Tool { case paint, measure }

    @State private var captured: CapturedRoom?
    @State private var geometry: RoomGeometry?
    @State private var loadFailed = false
    @State private var mode: ViewMode = .model3D
    @State private var tool: Tool = .paint
    @State private var selectedKey: String?
    @State private var measurePoints: [SIMD3<Float>] = []
    @State private var showExport = false
    @State private var renameTarget: RenameTarget?
    @State private var renameText = ""
    @State private var confirmDelete = false
    @State private var colorsChanged = false

    private enum RenameTarget: Identifiable {
        case room, variation(UUID)
        var id: String {
            switch self {
            case .room: return "room"
            case .variation(let v): return v.uuidString
            }
        }
    }

    private var room: RoomScan? { store.room(roomID, in: projectID) }
    private var colors: [String: String] { room?.activeVariation.colors ?? [:] }

    var body: some View {
        ZStack {
            BC.bg.ignoresSafeArea()
            if let room, let geometry {
                content(room, geometry)
            } else if loadFailed {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle").font(.system(size: 30))
                    Text("Não foi possível abrir este scan.").font(.urb(17, .medium))
                }
                .foregroundStyle(BC.mut)
            } else {
                ProgressView().tint(BC.acc)
            }
        }
        .navigationTitle(room?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showExport = true } label: { Label("Exportar", systemImage: "square.and.arrow.up") }
                    Button { renameText = room?.name ?? ""; renameTarget = .room } label: { Label("Renomear cômodo", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Excluir cômodo", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task { load() }
        .onDisappear { refreshThumbnailIfNeeded() }
        .sheet(isPresented: $showExport) {
            if let room, let geometry {
                ExportSheet(projectName: store.project(projectID)?.name ?? "", room: room,
                            geometry: geometry, captured: captured)
                    .presentationDetents([.large])
            }
        }
        .alert("Nome", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField("Nome", text: $renameText)
            Button("Salvar") { applyRename() }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog("Excluir este cômodo? O scan será apagado do iPhone.", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Excluir", role: .destructive) {
                store.deleteRoom(roomID, in: projectID)
                dismiss()
            }
        }
    }

    // MARK: - Conteúdo

    @ViewBuilder
    private func content(_ room: RoomScan, _ g: RoomGeometry) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Chip(title: "3D", selected: mode == .model3D) { mode = .model3D }
                Chip(title: "Planta", selected: mode == .plan) { mode = .plan; selectedKey = nil }
                Spacer()
                Text(Fmt.area(room.areaM2)).font(.urb(15, .semibold)).foregroundStyle(BC.acc)
            }
            .padding(.horizontal, 18)

            ZStack(alignment: .topTrailing) {
                Group {
                    switch mode {
                    case .model3D:
                        RoomSceneView(geometry: g, colors: colors, selectedKey: selectedKey,
                                      measuring: tool == .measure, measurePoints: measurePoints,
                                      onTapSurface: { key in selectedKey = (selectedKey == key) ? nil : key },
                                      onTapPoint: addMeasurePoint)
                    case .plan:
                        FloorPlanView(geometry: g, style: .dark)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(BC.line, lineWidth: 1))

                if mode == .model3D {
                    VStack(spacing: 8) {
                        toolButton("paintbrush.pointed", active: tool == .paint) { tool = .paint; measurePoints = [] }
                        toolButton("ruler", active: tool == .measure) { tool = .measure; selectedKey = nil }
                    }
                    .padding(12)
                }
            }
            .padding(.horizontal, 18)

            variationBar(room)

            bottomPanel(room, g)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
        }
        .padding(.top, 6)
    }

    private func toolButton(_ icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(active ? BC.accInk : BC.ink)
                .frame(width: 44, height: 44)
                .background {
                    if active { Circle().fill(BC.grad) } else { Circle().fill(.ultraThinMaterial) }
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Variações

    private func variationBar(_ room: RoomScan) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(room.variations) { v in
                    Chip(title: v.name, selected: v.id == room.activeVariation.id) {
                        store.updateRoom(roomID, in: projectID) { $0.activeVariationID = v.id }
                        colorsChanged = true
                    }
                    .contextMenu {
                        Button { renameText = v.name; renameTarget = .variation(v.id) } label: { Label("Renomear", systemImage: "pencil") }
                        Button { duplicate(v) } label: { Label("Duplicar", systemImage: "plus.square.on.square") }
                        if room.variations.count > 1 {
                            Button(role: .destructive) { deleteVariation(v.id) } label: { Label("Excluir", systemImage: "trash") }
                        }
                    }
                }
                Button { duplicate(room.activeVariation, name: "Opção \(room.variations.count + 1)") } label: {
                    Label("Nova opção", systemImage: "plus")
                }
                .buttonStyle(GhostButtonStyle(compact: true))
            }
            .padding(.horizontal, 18)
        }
    }

    private func duplicate(_ v: Variation, name: String? = nil) {
        let copy = Variation(name: name ?? "\(v.name) (cópia)", colors: v.colors)
        store.updateRoom(roomID, in: projectID) {
            $0.variations.append(copy)
            $0.activeVariationID = copy.id
        }
    }

    private func deleteVariation(_ id: UUID) {
        store.updateRoom(roomID, in: projectID) { r in
            guard r.variations.count > 1 else { return }
            r.variations.removeAll { $0.id == id }
            if r.activeVariationID == id { r.activeVariationID = r.variations.first?.id }
        }
        colorsChanged = true
    }

    private func applyRename() {
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let target = renameTarget else { return }
        store.updateRoom(roomID, in: projectID) { r in
            switch target {
            case .room: r.name = name
            case .variation(let id):
                if let i = r.variations.firstIndex(where: { $0.id == id }) { r.variations[i].name = name }
            }
        }
    }

    // MARK: - Painel inferior

    @ViewBuilder
    private func bottomPanel(_ room: RoomScan, _ g: RoomGeometry) -> some View {
        if mode == .plan {
            HStack(spacing: 16) {
                stat("\(room.wallCount)", "paredes")
                stat("\(room.doorCount)", "portas")
                stat("\(room.windowCount)", "janelas")
                stat(Fmt.meters(g.wallHeight), "pé-direito")
            }
            .frame(maxWidth: .infinity)
            .bcCard(padding: 16, radius: 24)
        } else if tool == .measure {
            VStack(alignment: .leading, spacing: 6) {
                if measurePoints.count == 2 {
                    Text(Fmt.meters(simd_distance(measurePoints[0], measurePoints[1])))
                        .font(.urb(30, .medium)).foregroundStyle(BC.acc)
                    Text("Toque de novo para começar outra medida.").font(.urb(14)).foregroundStyle(BC.mut)
                } else {
                    Text("Medir").font(.urb(18, .semibold))
                    Text(measurePoints.isEmpty ? "Toque no primeiro ponto do modelo." : "Agora toque no segundo ponto.")
                        .font(.urb(14)).foregroundStyle(BC.mut)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bcCard(padding: 16, radius: 24)
        } else if let key = selectedKey {
            let current = colors[key] ?? SceneBuilder.defaultHex(for: key)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.labels[key] ?? "Superfície").font(.urb(18, .semibold))
                        Text(Palette.name(for: colors[key]) ?? (colors[key] == nil ? "Cor original" : current))
                            .font(.urb(13)).foregroundStyle(BC.mut)
                    }
                    Spacer()
                    if colors[key] != nil {
                        Button("Restaurar") { setColor(nil, for: [key]) }
                            .buttonStyle(GhostButtonStyle(compact: true))
                    }
                }
                PaletteRow(current: current) { hex in setColor(hex, for: [key]) }
                if key.hasPrefix("wall:") {
                    Button("Aplicar em todas as paredes") {
                        setColor(current, for: g.walls.map(\.key))
                    }
                    .buttonStyle(GhostButtonStyle(compact: true))
                }
            }
            .bcCard(padding: 16, radius: 24)
        } else {
            HStack(spacing: 12) {
                Image(systemName: "hand.tap").font(.system(size: 20)).foregroundStyle(BC.acc)
                Text("Toque numa parede, no piso ou num móvel para trocar a cor. Gire com um dedo e use pinça para zoom.")
                    .font(.urb(14)).foregroundStyle(Color(hex: "#C9C9CF"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bcCard(padding: 16, radius: 24)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.urb(18, .semibold))
            Text(label).font(.urb(12)).foregroundStyle(BC.mut)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Ações

    private func setColor(_ hex: String?, for keys: [String]) {
        store.updateRoom(roomID, in: projectID) { r in
            let i = r.activeIndex
            for k in keys { r.variations[i].colors[k] = hex }
        }
        colorsChanged = true
    }

    private func addMeasurePoint(_ p: SIMD3<Float>) {
        if measurePoints.count >= 2 { measurePoints = [p] } else { measurePoints.append(p) }
    }

    private func load() {
        guard geometry == nil else { return }
        if let c = store.loadCapturedRoom(roomID) {
            captured = c
            geometry = RoomGeometry(room: c)
        } else {
            loadFailed = true
        }
    }

    private func refreshThumbnailIfNeeded() {
        guard colorsChanged, let geometry, room != nil else { return }
        store.writeThumbnail(roomID: roomID, geometry: geometry, colors: colors)
        colorsChanged = false
    }
}
