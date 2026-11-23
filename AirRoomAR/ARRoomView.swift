import SwiftUI
import RealityKit
import ARKit

/// RealityKit view backed by an ARKit session.
/// The session looks for a horizontal floor plane. When the user
/// taps Place Air (auto-placed on first stable plane), colored
/// spheres are anchored in the real room. Color comes from CO2:
/// green under 800 ppm, yellow 800-1000, red over 1000.
struct ARRoomView: UIViewRepresentable {
    let ppm: Int

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        guard ARWorldTrackingConfiguration.isSupported else {
            return arView
        }

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        arView.session.run(config)

        context.coordinator.arView = arView
        context.coordinator.ppm = ppm

        // Wait for the first floor plane, then place the air once.
        context.coordinator.onPlaneFound = { [weak arView] transform in
            guard let arView else { return }
            context.coordinator.placeAir(in: arView, at: transform)
        }
        arView.session.delegate = context.coordinator

        // Tap anywhere to move the air cloud to a new spot.
        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tap)

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        // Keep it simple for a first build: changing the slider
        // means going back and opening AR again. The cloud is
        // only rebuilt when the AR view opens or on a tap.
        context.coordinator.ppm = ppm
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        weak var arView: ARView?
        var ppm: Int = 650
        var onPlaneFound: ((simd_float4x4) -> Void)?
        private var placed = false
        private var airAnchor: AnchorEntity?

        // First horizontal plane wins. Called on a background
        // queue by ARKit, so hop to main before touching views.
        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            guard !placed,
                  let plane = anchors.compactMap({ $0 as? ARPlaneAnchor }).first
            else { return }
            placed = true
            let transform = plane.transform
            DispatchQueue.main.async { [weak self] in
                self?.onPlaneFound?(transform)
            }
        }

        @objc func handleTap(_ sender: UITapGestureRecognizer) {
            guard let arView,
                  let result = arView.raycast(
                      from: sender.location(in: arView),
                      allowing: .existingPlaneGeometry,
                      alignment: .horizontal
                  ).first
            else { return }
            placeAir(in: arView, at: result.worldTransform)
        }

        func placeAir(in arView: ARView, at transform: simd_float4x4) {
            // Clear any old cloud so taps move it, not stack it.
            airAnchor?.removeFromParent()

            let anchor = AnchorEntity(world: transform)
            let color = colorForPPM(ppm)
            let count = min(ppm / 25, 60)

            // Simple grid of small spheres floating at mixed
            // heights, like particles spread through the room.
            let mesh = MeshResource.generateSphere(radius: 0.03)
            let material = SimpleMaterial(color: color, roughness: 0.4, isMetallic: false)

            let columns = 6
            for i in 0..<count {
                let ball = ModelEntity(mesh: mesh, materials: [material])
                let row = i / columns
                let col = i % columns
                ball.position = SIMD3<Float>(
                    Float(col) * 0.18 - 0.45,
                    0.4 + Float(row % 4) * 0.22,
                    Float(row / 4) * 0.18 - 0.3
                )
                anchor.addChild(ball)
            }

            arView.scene.addAnchor(anchor)
            airAnchor = anchor
        }

        private func colorForPPM(_ ppm: Int) -> UIColor {
            switch ppm {
            case ..<800: return .systemGreen
            case ..<1000: return .systemYellow
            default: return .systemRed
            }
        }
    }
}
