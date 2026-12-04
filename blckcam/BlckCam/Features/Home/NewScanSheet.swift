import RoomPlan
import SwiftUI

/// Antes de escanear: escolher (ou criar) o projeto e dar nome ao cômodo.
/// Os dois campos são obrigatórios, porque organizam o scan.
struct NewScanSheet: View {
    let preselectedProject: UUID?
    let onStart: (ScanRequest) -> Void

    @Environment(ProjectStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProject: UUID?
    @State private var creatingNew = false
    @State private var newProjectName = ""
    @State private var roomName = ""
    @State private var triedSubmit = false

    private let suggestions = ["Sala", "Quarto", "Suíte", "Cozinha", "Banheiro", "Escritório", "Lavanderia", "Varanda"]

    private var projectValid: Bool {
        creatingNew ? !newProjectName.trimmingCharacters(in: .whitespaces).isEmpty : selectedProject != nil
    }
    private var roomValid: Bool { !roomName.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Projeto").font(.urb(17, .medium))
                        FlowChips {
                            ForEach(store.projects) { p in
                                Chip(title: p.name, selected: !creatingNew && selectedProject == p.id) {
                                    creatingNew = false
                                    selectedProject = p.id
                                }
                            }
                            Chip(title: "+ Novo projeto", selected: creatingNew) { creatingNew = true }
                        }
                        if creatingNew {
                            field("Ex.: Apartamento, Casa da praia", text: $newProjectName)
                        }
                        if triedSubmit && !projectValid {
                            WarningNote(text: "Escolha um projeto ou dê nome a um novo.")
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Nome do cômodo").font(.urb(17, .medium))
                        field("Ex.: Sala", text: $roomName)
                        FlowChips {
                            ForEach(suggestions, id: \.self) { s in
                                Chip(title: s, selected: roomName == s) { roomName = s }
                            }
                        }
                        if triedSubmit && !roomValid {
                            WarningNote(text: "Dê um nome ao cômodo.")
                        }
                    }

                    if !RoomCaptureSession.isSupported {
                        WarningNote(text: "Este aparelho não tem LiDAR: o scan não vai funcionar aqui.")
                    }

                    Button {
                        triedSubmit = true
                        guard projectValid, roomValid else { return }
                        let projectID: UUID
                        if creatingNew {
                            projectID = store.createProject(named: newProjectName).id
                        } else {
                            projectID = selectedProject!
                        }
                        onStart(ScanRequest(projectID: projectID, roomName: roomName.trimmingCharacters(in: .whitespaces)))
                    } label: {
                        Label("Começar scan", systemImage: "viewfinder")
                    }
                    .buttonStyle(AccentButtonStyle())
                }
                .padding(18)
            }
            .background(BC.bg.ignoresSafeArea())
            .navigationTitle("Novo scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancelar") { dismiss() } }
            }
        }
        .onAppear {
            if let preselectedProject {
                selectedProject = preselectedProject
            } else if let first = store.projects.first {
                selectedProject = first.id
            } else {
                creatingNew = true
            }
        }
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundStyle(Color(hex: "#5C5C63")))
            .font(.urb(17))
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .background(BC.s1, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BC.s3, lineWidth: 1))
    }
}

/// Chips que quebram linha quando não cabem.
struct FlowChips<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        FlowLayout(spacing: 8) { content }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let h = rows.last.map { $0.y + $0.height } ?? 0
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for row in rows {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row { var indices: [Int] = []; var y: CGFloat = 0; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        var y: CGFloat = 0
        for (i, sv) in subviews.enumerated() {
            let size = sv.sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].width + (rows[rows.count - 1].indices.isEmpty ? 0 : spacing) + size.width
            if needed > width && !rows[rows.count - 1].indices.isEmpty {
                y += rows[rows.count - 1].height + spacing
                rows.append(Row(y: y))
            }
            var r = rows[rows.count - 1]
            r.width += (r.indices.isEmpty ? 0 : spacing) + size.width
            r.height = max(r.height, size.height)
            r.indices.append(i)
            rows[rows.count - 1] = r
        }
        return rows
    }
}
