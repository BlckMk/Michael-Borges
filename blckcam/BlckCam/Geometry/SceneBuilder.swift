import Metal
import SceneKit
import UIKit

/// Monta a cena 3D (SceneKit) do cômodo. Cada superfície é um nó com `name` = chave,
/// o que permite tocar numa parede e trocar só a cor dela.
enum SceneBuilder {
    static let contentName = "content"
    static let cameraName = "camera"
    static let measureName = "measure"

    static func defaultHex(for key: String) -> String {
        if key.hasPrefix("wall:") { return "#EEEDE8" }
        if key == RoomGeometry.floorKey { return "#BFB3A2" }
        if key.hasPrefix("door:") { return "#7A5A40" }
        if key.hasPrefix("window:") { return "#A9C6DA" }
        return "#8E8E95"
    }

    static func makeScene(_ g: RoomGeometry, colors: [String: String], background: UIColor = .black) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = background

        let content = SCNNode()
        content.name = contentName
        scene.rootNode.addChildNode(content)

        for box in g.boxes {
            let d = box.dimensions
            let geometry: SCNGeometry
            switch box.kind {
            case .wall:
                geometry = SCNBox(width: CGFloat(d.x), height: CGFloat(d.y), length: 0.1, chamferRadius: 0)
            case .door, .window:
                geometry = SCNBox(width: CGFloat(d.x), height: CGFloat(d.y), length: 0.14, chamferRadius: 0)
            case .object:
                geometry = SCNBox(width: CGFloat(max(d.x, 0.05)), height: CGFloat(max(d.y, 0.05)),
                                  length: CGFloat(max(d.z, 0.05)), chamferRadius: 0.02)
            case .opening:
                continue
            }
            let node = SCNNode(geometry: geometry)
            node.simdTransform = box.transform
            node.name = box.key
            content.addChildNode(node)
        }

        if g.floorPolygon.count >= 3 {
            let path = UIBezierPath()
            for (i, p) in g.floorPolygon.enumerated() {
                // Desenha no plano XY com y = -z; a rotação de -90° em X leva para o plano do piso.
                let pt = CGPoint(x: CGFloat(p.x), y: CGFloat(-p.y))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.close()
            let shape = SCNShape(path: path, extrusionDepth: 0.04)
            let floor = SCNNode(geometry: shape)
            floor.eulerAngles.x = -.pi / 2
            floor.position.y = g.floorY - 0.02
            floor.name = RoomGeometry.floorKey
            content.addChildNode(floor)
        }

        apply(colors: colors, selected: nil, to: scene)
        addLights(scene)
        addCamera(scene, g)
        return scene
    }

    /// Aplica as cores da variação ativa e destaca a superfície selecionada.
    static func apply(colors: [String: String], selected: String?, to scene: SCNScene) {
        guard let content = scene.rootNode.childNode(withName: contentName, recursively: false) else { return }
        for node in content.childNodes {
            guard let key = node.name, let geometry = node.geometry else { continue }
            let m = SCNMaterial()
            m.lightingModel = .lambert
            m.diffuse.contents = UIColor(hex: colors[key] ?? defaultHex(for: key))
            m.isDoubleSided = true
            if key.hasPrefix("window:") && colors[key] == nil { m.transparency = 0.55 }
            m.emission.contents = key == selected ? UIColor(hex: "#DBEF90").withAlphaComponent(0.35) : UIColor.black
            geometry.materials = [m]
        }
    }

    static func addLights(_ scene: SCNScene) {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 550
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 650
        sun.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 6, 0)
        scene.rootNode.addChildNode(sun)
    }

    /// Câmera em vista "casa de bonecas": de cima, inclinada, enquadrando o cômodo todo.
    static func addCamera(_ scene: SCNScene, _ g: RoomGeometry) {
        let b = g.bounds
        let center2 = (b.min + b.max) / 2
        let span = max(b.max.x - b.min.x, b.max.y - b.min.y, 2)
        let target = SCNVector3(center2.x, g.floorY + g.wallHeight * 0.3, center2.y)

        let cam = SCNNode()
        cam.name = cameraName
        cam.camera = SCNCamera()
        cam.camera?.fieldOfView = 50
        cam.camera?.zNear = 0.05
        cam.camera?.zFar = 200
        cam.position = SCNVector3(center2.x + span * 0.35, g.floorY + span * 1.25 + 1.5, center2.y + span * 1.0 + 0.5)
        cam.look(at: target)
        scene.rootNode.addChildNode(cam)
    }

    /// Miniatura renderizada fora da tela.
    static func snapshot(_ g: RoomGeometry, colors: [String: String], size: CGSize) -> UIImage {
        let scene = makeScene(g, colors: colors, background: UIColor(hex: "#0E0E10"))
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.rootNode.childNode(withName: cameraName, recursively: false)
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }

    // MARK: - Medição

    static func updateMeasure(points: [SIMD3<Float>], in scene: SCNScene) {
        scene.rootNode.childNode(withName: measureName, recursively: false)?.removeFromParentNode()
        guard !points.isEmpty else { return }
        let group = SCNNode()
        group.name = measureName
        let lime = UIColor(hex: "#DBEF90")
        for p in points {
            let s = SCNNode(geometry: SCNSphere(radius: 0.035))
            s.geometry?.firstMaterial?.diffuse.contents = lime
            s.geometry?.firstMaterial?.lightingModel = .constant
            s.simdPosition = p
            group.addChildNode(s)
        }
        if points.count == 2 {
            let a = points[0], b = points[1]
            let dist = simd_distance(a, b)
            let cyl = SCNCylinder(radius: 0.012, height: CGFloat(dist))
            cyl.firstMaterial?.diffuse.contents = lime
            cyl.firstMaterial?.lightingModel = .constant
            let line = SCNNode(geometry: cyl)
            line.simdPosition = (a + b) / 2
            let dir = simd_normalize(b - a)
            let up: SIMD3<Float> = abs(dir.y) > 0.95 ? SIMD3(1, 0, 0) : SIMD3(0, 1, 0)
            line.simdLook(at: b, up: up, localFront: SIMD3(0, 1, 0))
            group.addChildNode(line)
        }
        scene.rootNode.addChildNode(group)
    }
}
