import Foundation
import RoomPlan
import simd

/// Segmento na planta (vista de cima): coordenadas (x, z) do mundo, em metros.
struct PlanSegment {
    let key: String
    let a: SIMD2<Float>
    let b: SIMD2<Float>
    var length: Float { simd_distance(a, b) }
    var mid: SIMD2<Float> { (a + b) / 2 }
}

struct PlanObject {
    let key: String
    let label: String
    let corners: [SIMD2<Float>]
    var center: SIMD2<Float> { corners.reduce(.zero, +) / Float(max(corners.count, 1)) }
}

/// Tudo que o app precisa de um `CapturedRoom`, em estruturas simples:
/// caixas 3D (paredes, portas, janelas, móveis), segmentos da planta e o contorno do piso.
struct RoomGeometry {
    enum Kind { case wall, door, window, opening, object }

    struct Box {
        let key: String
        let kind: Kind
        let dimensions: SIMD3<Float>
        let transform: simd_float4x4
    }

    static let floorKey = "floor"

    var boxes: [Box] = []
    var walls: [PlanSegment] = []
    var doors: [PlanSegment] = []
    var windows: [PlanSegment] = []
    var openings: [PlanSegment] = []
    var objects: [PlanObject] = []
    var floorPolygon: [SIMD2<Float>] = []
    var floorY: Float = 0
    var wallHeight: Float = 2.6
    var area: Double = 0
    /// Nome amigável de cada superfície tocável ("Parede 2", "Sofá"...).
    var labels: [String: String] = [:]

    init(room: CapturedRoom) {
        for (i, s) in room.walls.enumerated() {
            let key = "wall:\(s.identifier.uuidString)"
            boxes.append(Box(key: key, kind: .wall, dimensions: s.dimensions, transform: s.transform))
            walls.append(Self.segment(s, key: key))
            labels[key] = "Parede \(i + 1)"
        }
        for s in room.doors {
            let key = "door:\(s.identifier.uuidString)"
            boxes.append(Box(key: key, kind: .door, dimensions: s.dimensions, transform: s.transform))
            doors.append(Self.segment(s, key: key))
            labels[key] = "Porta"
        }
        for s in room.windows {
            let key = "window:\(s.identifier.uuidString)"
            boxes.append(Box(key: key, kind: .window, dimensions: s.dimensions, transform: s.transform))
            windows.append(Self.segment(s, key: key))
            labels[key] = "Janela"
        }
        for s in room.openings {
            let key = "opening:\(s.identifier.uuidString)"
            openings.append(Self.segment(s, key: key))
        }
        for o in room.objects {
            let key = "object:\(o.identifier.uuidString)"
            let label = Self.label(o.category)
            boxes.append(Box(key: key, kind: .object, dimensions: o.dimensions, transform: o.transform))
            objects.append(PlanObject(key: key, label: label, corners: Self.footprint(o.transform, o.dimensions)))
            labels[key] = label
        }
        labels[Self.floorKey] = "Piso"

        // Altura do piso e pé-direito a partir das paredes.
        if !room.walls.isEmpty {
            floorY = room.walls.map { $0.transform.columns.3.y - $0.dimensions.y / 2 }.min() ?? 0
            wallHeight = room.walls.map { $0.dimensions.y }.max() ?? 2.6
        }

        // Contorno do piso: 1) piso detectado pelo RoomPlan; 2) paredes encadeadas; 3) retângulo envolvente.
        if let p = Self.floorFromRoomPlan(room), Self.polygonArea(p) > 0.5 {
            floorPolygon = p
        } else if let p = Self.chain(walls), Self.polygonArea(p) > 0.5 {
            floorPolygon = p
        } else {
            floorPolygon = Self.boundingBox(walls.flatMap { [$0.a, $0.b] })
        }
        area = Double(Self.polygonArea(floorPolygon))
    }

    // MARK: - Limites

    /// Retângulo (min, max) que contém piso e paredes.
    var bounds: (min: SIMD2<Float>, max: SIMD2<Float>) {
        let pts = floorPolygon + walls.flatMap { [$0.a, $0.b] }
        guard let first = pts.first else { return (SIMD2(-1, -1), SIMD2(1, 1)) }
        var lo = first, hi = first
        for p in pts { lo = simd_min(lo, p); hi = simd_max(hi, p) }
        return (lo, hi)
    }

    var centroid: SIMD2<Float> {
        guard !floorPolygon.isEmpty else { return .zero }
        return floorPolygon.reduce(.zero, +) / Float(floorPolygon.count)
    }

    // MARK: - Auxiliares

    static func xz(_ v: SIMD3<Float>) -> SIMD2<Float> { SIMD2(v.x, v.z) }
    static func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }

    /// Uma superfície do RoomPlan é um retângulo: largura em x local, altura em y local.
    static func segment(_ s: CapturedRoom.Surface, key: String) -> PlanSegment {
        let c = xyz(s.transform.columns.3)
        var ax = xyz(s.transform.columns.0)
        ax.y = 0
        if simd_length(ax) < 1e-4 { ax = SIMD3(1, 0, 0) }
        ax = simd_normalize(ax)
        let h = s.dimensions.x / 2
        return PlanSegment(key: key, a: xz(c - ax * h), b: xz(c + ax * h))
    }

    static func footprint(_ t: simd_float4x4, _ d: SIMD3<Float>) -> [SIMD2<Float>] {
        let c = xyz(t.columns.3)
        let ax = xyz(t.columns.0) * (d.x / 2)
        let az = xyz(t.columns.2) * (d.z / 2)
        return [c - ax - az, c + ax - az, c + ax + az, c - ax + az].map(xz)
    }

    static func floorFromRoomPlan(_ room: CapturedRoom) -> [SIMD2<Float>]? {
        guard let floor = room.floors.first, floor.polygonCorners.count >= 3 else { return nil }
        let world = floor.polygonCorners.map { p -> SIMD3<Float> in
            xyz(floor.transform * SIMD4<Float>(p.x, p.y, p.z, 1))
        }
        // Confere se os pontos ficaram de fato num plano horizontal.
        let ys = world.map(\.y)
        guard let lo = ys.min(), let hi = ys.max(), hi - lo < 0.2 else { return nil }
        return world.map(xz)
    }

    /// Liga as paredes pelas pontas mais próximas para formar o contorno (funciona em cômodos em L).
    static func chain(_ segs: [PlanSegment]) -> [SIMD2<Float>]? {
        guard segs.count >= 3 else { return nil }
        var remaining = segs
        let first = remaining.removeFirst()
        let start = first.a
        var end = first.b
        var vertices: [SIMD2<Float>] = []
        let tolerance: Float = 0.5
        while !remaining.isEmpty {
            var best = -1
            var flip = false
            var bestD = Float.greatestFiniteMagnitude
            for (i, s) in remaining.enumerated() {
                let da = simd_distance(s.a, end), db = simd_distance(s.b, end)
                if da < bestD { bestD = da; best = i; flip = false }
                if db < bestD { bestD = db; best = i; flip = true }
            }
            guard best >= 0, bestD <= tolerance else { return nil }
            let s = remaining.remove(at: best)
            let (s0, s1) = flip ? (s.b, s.a) : (s.a, s.b)
            vertices.append((end + s0) / 2)
            end = s1
        }
        guard simd_distance(end, start) <= tolerance else { return nil }
        vertices.insert((end + start) / 2, at: 0)
        return vertices
    }

    static func boundingBox(_ pts: [SIMD2<Float>]) -> [SIMD2<Float>] {
        guard var lo = pts.first else { return [] }
        var hi = lo
        for p in pts { lo = simd_min(lo, p); hi = simd_max(hi, p) }
        return [lo, SIMD2(hi.x, lo.y), hi, SIMD2(lo.x, hi.y)]
    }

    static func polygonArea(_ p: [SIMD2<Float>]) -> Float {
        guard p.count >= 3 else { return 0 }
        var sum: Float = 0
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) / 2
    }

    static func label(_ c: CapturedRoom.Object.Category) -> String {
        switch c {
        case .storage: return "Armário"
        case .refrigerator: return "Geladeira"
        case .stove: return "Fogão"
        case .bed: return "Cama"
        case .sink: return "Pia"
        case .washerDryer: return "Lavadora"
        case .toilet: return "Vaso sanitário"
        case .bathtub: return "Banheira"
        case .oven: return "Forno"
        case .dishwasher: return "Lava-louças"
        case .table: return "Mesa"
        case .sofa: return "Sofá"
        case .chair: return "Cadeira"
        case .fireplace: return "Lareira"
        case .television: return "TV"
        case .stairs: return "Escada"
        default: return "Objeto"
        }
    }
}
