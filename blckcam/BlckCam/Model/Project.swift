import Foundation

/// Uma combinação de cores de um cômodo ("Original", "Sala verde"...).
/// `colors` guarda só o que foi alterado: chave da superfície → cor hex.
struct Variation: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var colors: [String: String] = [:]
}

/// Um cômodo escaneado. O modelo do RoomPlan fica em arquivo à parte (room.json).
struct RoomScan: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var variations: [Variation] = [Variation(name: "Original")]
    var activeVariationID: UUID?
    var areaM2: Double = 0
    var wallCount = 0
    var doorCount = 0
    var windowCount = 0

    var activeIndex: Int {
        variations.firstIndex { $0.id == activeVariationID } ?? 0
    }
    var activeVariation: Variation { variations[activeIndex] }
}

/// Um projeto (ex.: "Apartamento", "Casa da praia") com seus cômodos.
struct Project: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var rooms: [RoomScan] = []

    var totalArea: Double { rooms.reduce(0) { $0 + $1.areaM2 } }
}
