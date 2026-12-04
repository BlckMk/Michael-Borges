import ModelIO
import RoomPlan
import SceneKit
import SceneKit.ModelIO
import SwiftUI

/// Gera os arquivos para compartilhar (AirDrop, WhatsApp, Arquivos, e-mail…).
@MainActor
enum Exporter {
    enum ExportError: LocalizedError {
        case failed(String)
        var errorDescription: String? {
            if case .failed(let m) = self { return m }
            return nil
        }
    }

    static func fileURL(_ name: String, _ ext: String) -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("BlckCam-export", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = dir.appendingPathComponent("\(safe).\(ext)")
        try? FileManager.default.removeItem(at: url)
        return url
    }

    /// Planta em PDF, folha A4 deitada.
    static func planPDF(project: String, room: String, geometry: RoomGeometry) throws -> URL {
        let url = fileURL("\(room) - planta", "pdf")
        let page = CGSize(width: 842, height: 595)
        let renderer = ImageRenderer(content: PlanSheet(projectName: project, roomName: room, geometry: geometry)
            .frame(width: page.width, height: page.height))
        renderer.proposedSize = ProposedViewSize(page)
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            ok = true
        }
        guard ok else { throw ExportError.failed("Não foi possível gerar o PDF.") }
        return url
    }

    /// Planta em imagem PNG de alta resolução.
    static func planPNG(project: String, room: String, geometry: RoomGeometry) throws -> URL {
        let url = fileURL("\(room) - planta", "png")
        let renderer = ImageRenderer(content: PlanSheet(projectName: project, roomName: room, geometry: geometry)
            .frame(width: 1200, height: 850))
        renderer.scale = 2
        guard let data = renderer.uiImage?.pngData() else { throw ExportError.failed("Não foi possível gerar a imagem.") }
        try data.write(to: url)
        return url
    }

    /// Modelo 3D com as cores da variação (USDZ abre direto em realidade aumentada no iPhone).
    static func coloredUSDZ(room: String, variation: String, geometry: RoomGeometry, colors: [String: String]) throws -> URL {
        let url = fileURL("\(room) - \(variation)", "usdz")
        let scene = SceneBuilder.makeScene(geometry, colors: colors)
        guard scene.write(to: url, options: nil, delegate: nil, progressHandler: nil) else {
            throw ExportError.failed("Não foi possível gerar o USDZ.")
        }
        return url
    }

    /// Modelo 3D em OBJ, para SketchUp, Blender e afins.
    static func obj(room: String, variation: String, geometry: RoomGeometry, colors: [String: String]) throws -> URL {
        let url = fileURL("\(room) - \(variation)", "obj")
        let scene = SceneBuilder.makeScene(geometry, colors: colors)
        let asset = MDLAsset(scnScene: scene)
        guard MDLAsset.canExportFileExtension("obj") else { throw ExportError.failed("OBJ não suportado neste iOS.") }
        try asset.export(to: url)
        return url
    }

    /// Modelo original do RoomPlan (paramétrico).
    static func originalUSDZ(room: String, captured: CapturedRoom) throws -> URL {
        let url = fileURL("\(room) - scan original", "usdz")
        try captured.export(to: url, exportOptions: .parametric)
        return url
    }
}

/// Folha de compartilhamento do iOS.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ExportSheet: View {
    let projectName: String
    let room: RoomScan
    let geometry: RoomGeometry
    let captured: CapturedRoom?

    @Environment(\.dismiss) private var dismiss
    @State private var share: ShareItem?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    option("Planta em PDF", "doc.richtext", "Folha A4 com medidas e área") {
                        try Exporter.planPDF(project: projectName, room: room.name, geometry: geometry)
                    }
                    option("Planta em imagem", "photo", "PNG em alta resolução") {
                        try Exporter.planPNG(project: projectName, room: room.name, geometry: geometry)
                    }
                    option("Modelo 3D com cores (USDZ)", "arkit", "Abre em realidade aumentada no iPhone · \(room.activeVariation.name)") {
                        try Exporter.coloredUSDZ(room: room.name, variation: room.activeVariation.name,
                                                 geometry: geometry, colors: room.activeVariation.colors)
                    }
                    option("Modelo 3D (OBJ)", "cube", "Para SketchUp, Blender e outros programas") {
                        try Exporter.obj(room: room.name, variation: room.activeVariation.name,
                                         geometry: geometry, colors: room.activeVariation.colors)
                    }
                    if let captured {
                        option("Scan original (USDZ)", "square.stack.3d.up", "Modelo do RoomPlan, sem cores") {
                            try Exporter.originalUSDZ(room: room.name, captured: captured)
                        }
                    }
                }
                .padding(18)
            }
            .background(BC.bg)
            .navigationTitle("Exportar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() } }
            }
            .sheet(item: $share) { item in
                ShareSheet(items: [item.url]).presentationDetents([.medium, .large])
            }
            .alert("Erro ao exportar", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
    }

    private func option(_ title: String, _ icon: String, _ subtitle: String,
                        make: @escaping @MainActor () throws -> URL) -> some View {
        Button {
            do { share = ShareItem(url: try make()) } catch { self.error = error.localizedDescription }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 44, height: 44)
                    .background(BC.s2, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.urb(16, .semibold))
                    Text(subtitle).font(.urb(13)).foregroundStyle(BC.mut)
                }
                Spacer()
                Image(systemName: "square.and.arrow.up").foregroundStyle(BC.acc)
            }
            .foregroundStyle(BC.ink)
            .bcCard(padding: 14, radius: 24)
        }
        .buttonStyle(.plain)
    }
}
