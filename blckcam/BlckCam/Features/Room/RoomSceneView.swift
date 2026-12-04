import SceneKit
import SwiftUI

/// Visualizador 3D: girar com um dedo, zoom com pinça, tocar para escolher a superfície ou medir.
struct RoomSceneView: UIViewRepresentable {
    let geometry: RoomGeometry
    var colors: [String: String]
    var selectedKey: String?
    var measuring: Bool
    var measurePoints: [SIMD3<Float>]
    var onTapSurface: (String) -> Void
    var onTapPoint: (SIMD3<Float>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        let scene = SceneBuilder.makeScene(geometry, colors: colors)
        view.scene = scene
        view.pointOfView = scene.rootNode.childNode(withName: SceneBuilder.cameraName, recursively: false)
        view.allowsCameraControl = true
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.inertiaEnabled = true
        view.backgroundColor = .black
        view.antialiasingMode = .multisampling4X
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        view.addGestureRecognizer(tap)
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.parent = self
        guard let scene = view.scene else { return }
        SceneBuilder.apply(colors: colors, selected: measuring ? nil : selectedKey, to: scene)
        SceneBuilder.updateMeasure(points: measurePoints, in: scene)
    }

    final class Coordinator: NSObject {
        var parent: RoomSceneView
        weak var view: SCNView?

        init(parent: RoomSceneView) { self.parent = parent }

        @objc func tap(_ g: UITapGestureRecognizer) {
            guard let view else { return }
            let hits = view.hitTest(g.location(in: view), options: nil)
            for hit in hits {
                guard let key = surfaceKey(hit.node) else { continue }
                if parent.measuring {
                    parent.onTapPoint(hit.simdWorldCoordinates)
                } else {
                    parent.onTapSurface(key)
                }
                return
            }
        }

        /// Sobe na hierarquia até achar o nó de uma superfície (ignora marcadores de medida).
        private func surfaceKey(_ node: SCNNode) -> String? {
            var n: SCNNode? = node
            while let cur = n {
                if let name = cur.name {
                    if name == SceneBuilder.measureName { return nil }
                    if name == RoomGeometry.floorKey || name.contains(":") { return name }
                }
                n = cur.parent
            }
            return nil
        }
    }
}
