import Foundation
import Observation
import RoomPlan
import UIKit

/// Guarda tudo no próprio iPhone (Fase 1: sem servidor nem conta).
/// Documentos/BlckCam/projetos.json        → lista de projetos e cômodos
/// Documentos/BlckCam/rooms/<id>/room.json → modelo do RoomPlan
/// Documentos/BlckCam/rooms/<id>/thumb.png → miniatura
@Observable
final class ProjectStore {
    private(set) var projects: [Project] = []
    var lastError: String?

    private let root: URL
    private var indexURL: URL { root.appendingPathComponent("projetos.json") }

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("BlckCam", isDirectory: true)
        try? FileManager.default.createDirectory(at: root.appendingPathComponent("rooms", isDirectory: true),
                                                 withIntermediateDirectories: true)
        load()
    }

    // MARK: - Arquivos

    func roomFolder(_ id: UUID) -> URL {
        root.appendingPathComponent("rooms/\(id.uuidString)", isDirectory: true)
    }
    func capturedRoomURL(_ id: UUID) -> URL { roomFolder(id).appendingPathComponent("room.json") }
    func thumbnailURL(_ id: UUID) -> URL { roomFolder(id).appendingPathComponent("thumb.png") }

    func thumbnail(for roomID: UUID) -> UIImage? {
        UIImage(contentsOfFile: thumbnailURL(roomID).path)
    }

    func loadCapturedRoom(_ id: UUID) -> CapturedRoom? {
        guard let data = try? Data(contentsOf: capturedRoomURL(id)) else { return nil }
        return try? JSONDecoder().decode(CapturedRoom.self, from: data)
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else { return }
        projects = (try? JSONDecoder().decode([Project].self, from: data)) ?? []
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(projects)
            try data.write(to: indexURL, options: .atomic)
        } catch {
            lastError = "Não foi possível salvar: \(error.localizedDescription)"
        }
    }

    // MARK: - Projetos

    func project(_ id: UUID) -> Project? { projects.first { $0.id == id } }

    @discardableResult
    func createProject(named name: String) -> Project {
        let p = Project(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        projects.insert(p, at: 0)
        save()
        return p
    }

    func renameProject(_ id: UUID, to name: String) {
        guard let i = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[i].name = name
        save()
    }

    func deleteProject(_ id: UUID) {
        guard let p = project(id) else { return }
        for r in p.rooms { try? FileManager.default.removeItem(at: roomFolder(r.id)) }
        projects.removeAll { $0.id == id }
        save()
    }

    // MARK: - Cômodos

    func room(_ roomID: UUID, in projectID: UUID) -> RoomScan? {
        project(projectID)?.rooms.first { $0.id == roomID }
    }

    /// Salva um cômodo recém-escaneado e devolve o registro criado.
    @discardableResult
    func addRoom(_ captured: CapturedRoom, name: String, to projectID: UUID) throws -> RoomScan {
        guard let pi = projects.firstIndex(where: { $0.id == projectID }) else {
            throw NSError(domain: "BlckCam", code: 1, userInfo: [NSLocalizedDescriptionKey: "Projeto não encontrado."])
        }
        let geo = RoomGeometry(room: captured)
        var scan = RoomScan(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        scan.areaM2 = geo.area
        scan.wallCount = captured.walls.count
        scan.doorCount = captured.doors.count
        scan.windowCount = captured.windows.count
        scan.activeVariationID = scan.variations.first?.id

        let folder = roomFolder(scan.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(captured).write(to: capturedRoomURL(scan.id), options: .atomic)
        writeThumbnail(roomID: scan.id, geometry: geo, colors: [:])

        projects[pi].rooms.append(scan)
        save()
        return scan
    }

    /// Altera um cômodo e salva. Ex.: `store.updateRoom(r, in: p) { $0.name = "Sala" }`
    func updateRoom(_ roomID: UUID, in projectID: UUID, _ change: (inout RoomScan) -> Void) {
        guard let pi = projects.firstIndex(where: { $0.id == projectID }),
              let ri = projects[pi].rooms.firstIndex(where: { $0.id == roomID }) else { return }
        change(&projects[pi].rooms[ri])
        save()
    }

    func deleteRoom(_ roomID: UUID, in projectID: UUID) {
        guard let pi = projects.firstIndex(where: { $0.id == projectID }) else { return }
        projects[pi].rooms.removeAll { $0.id == roomID }
        try? FileManager.default.removeItem(at: roomFolder(roomID))
        save()
    }

    func writeThumbnail(roomID: UUID, geometry: RoomGeometry, colors: [String: String]) {
        let img = SceneBuilder.snapshot(geometry, colors: colors, size: CGSize(width: 640, height: 480))
        if let png = img.pngData() {
            try? png.write(to: thumbnailURL(roomID), options: .atomic)
        }
        thumbnailVersion += 1
    }

    /// Muda quando uma miniatura é regravada, para as telas recarregarem a imagem.
    private(set) var thumbnailVersion = 0
}
