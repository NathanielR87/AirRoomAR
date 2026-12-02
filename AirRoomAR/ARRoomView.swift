import SwiftUI
import RealityKit
import ARKit

/// Two steps.
/// 1. Scan and fix: ARKit finds the floor, walls and ceiling as you walk
///    around. Each shows as a numbered, colored surface you can tap to
///    retype, merge with others, or delete.
/// 2. Fill: the surfaces hide, a box fitted to them fills with floating
///    particles. Particles stand for CO2 above outdoor air, so the room
///    is empty at ~400 ppm and gets more crowded as ppm rises.
/// Color: green under 800 ppm, yellow 800-1000, red over 1000.
struct ARRoomView: View {
    enum DataMode: String, CaseIterable {
        case manual = "Manual"
        case live = "Live (simulated)"
    }

    @State private var room = RoomScan()
    @State private var ppm: Double
    @State private var dotSize = 0.015
    @State private var mode = DataMode.manual
    @State private var minute = 0
    @State private var fast = false

    init(ppm: Int) {
        _ppm = State(initialValue: Double(ppm))
    }

    var body: some View {
        ARViewContainer(room: room)
            .ignoresSafeArea()
            .overlay(alignment: .bottom) {
                Group {
                    if room.phase == .fill {
                        fillPanel
                    } else if room.selected != nil {
                        EditPanel(room: room)
                    } else {
                        scanPanel
                    }
                }
                .font(.callout)
                .padding()
                .background(.regularMaterial, in: .rect(cornerRadius: 16))
                .padding()
            }
            .onChange(of: ppm) { updateAir() }
            .onChange(of: dotSize) { updateAir() }
            .task(id: "\(mode)\(fast)") { await playSimulatedData() }
    }

    // Step 1
    private var scanPanel: some View {
        VStack(spacing: 10) {
            Text("Step 1 · Scan and fix the room")
                .font(.headline)
            Text(room.status)
                .multilineTextAlignment(.center)
            Button("Room looks right · Fill Room") {
                room.startFill(ppm: ppm, dotSize: Float(dotSize))
            }
            .buttonStyle(.borderedProminent)
            .disabled(!room.hasFloor)
        }
    }

    // Step 2
    private var fillPanel: some View {
        VStack(spacing: 10) {
            Text(room.status)
                .multilineTextAlignment(.center)

            Picker("Data", selection: $mode) {
                ForEach(DataMode.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            HStack {
                Text("\(Int(ppm)) ppm")
                    .bold()
                    .monospacedDigit()
                    .foregroundStyle(Color(uiColor: airColor(ppm)))
                    .frame(width: 90, alignment: .leading)
                if mode == .live {
                    Text("Minute \(minute + 1) of \(SimulatedClassroom.ppm.count)")
                        .monospacedDigit()
                    Spacer()
                    Toggle("Fast", isOn: $fast)
                        .fixedSize()
                } else {
                    Slider(value: $ppm, in: 400...2000, step: 25)
                }
            }

            Text("About \(RoomScan.rebreathedPercent(ppm: ppm), specifier: "%.1f")% of each breath here was already breathed out by someone")
                .font(.caption)
                .multilineTextAlignment(.center)

            HStack {
                Text("Dot size")
                    .frame(width: 90, alignment: .leading)
                Slider(value: $dotSize, in: 0.005...0.08)
            }

            Button("Edit Room") { room.editRoom() }
                .buttonStyle(.bordered)
        }
    }

    private func updateAir() {
        room.updateAir(ppm: ppm, dotSize: Float(dotSize))
    }

    /// Steps through the made-up series: one reading per minute, or
    /// one per second with Fast on. Loops after the last minute.
    private func playSimulatedData() async {
        guard mode == .live else { return }
        while true {
            ppm = SimulatedClassroom.ppm[minute]
            do {
                try await Task.sleep(for: fast ? .seconds(1) : .seconds(60))
            } catch {
                return // mode changed or AR closed
            }
            minute = (minute + 1) % SimulatedClassroom.ppm.count
        }
    }
}

/// Made-up 30-minute classroom CO2 series, one reading per minute
/// (the same cadence as the real monitors). NOT real data: the room
/// fills up, CO2 climbs past 1,400 ppm, then a door or air cleaner
/// brings it back down.
enum SimulatedClassroom {
    static let ppm: [Double] = [
        620, 640, 690, 750, 810, 870, 930, 985, 1040, 1090,
        1140, 1185, 1230, 1270, 1310, 1345, 1380, 1410, 1435, 1450,
        1390, 1310, 1235, 1165, 1100, 1045, 995, 950, 915, 890,
    ]
}

func airColor(_ ppm: Double) -> UIColor {
    switch ppm {
    case ..<800: return .systemGreen
    case ..<1000: return .systemYellow
    default: return .systemRed
    }
}

/// Shown while a surface is selected: retype it, merge others into it,
/// or delete it.
private struct EditPanel: View {
    let room: RoomScan

    var body: some View {
        VStack(spacing: 10) {
            if room.isMerging {
                Text("Merge into \(room.selectedName)")
                    .font(.headline)
                Text("Tap each surface to add or remove it (green). \(room.mergePicks.count) picked.")
                    .multilineTextAlignment(.center)
                HStack {
                    Button("Cancel") { room.cancelMerge() }
                        .buttonStyle(.bordered)
                    Spacer()
                    Button("Merge \(room.mergePicks.count)") { room.mergePicked() }
                        .buttonStyle(.borderedProminent)
                        .disabled(room.mergePicks.isEmpty)
                }
            } else {
                Text(room.selectedName)
                    .font(.headline)
                Picker("Type", selection: Binding(get: { room.selectedKind }, set: { room.setKind($0) })) {
                    ForEach(Surface.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                HStack {
                    Button("Merge…") { room.startMerge() }
                    Button("Delete", role: .destructive) { room.deleteSelected() }
                    Spacer()
                    Button("Done") { room.select(nil) }
                        .buttonStyle(.borderedProminent)
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

/// Wraps RealityKit's ARView (a UIKit view) for SwiftUI.
private struct ARViewContainer: UIViewRepresentable {
    let room: RoomScan

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        guard ARWorldTrackingConfiguration.isSupported else {
            room.message = "This device can't do room AR."
            return arView
        }
        room.arView = arView
        arView.addGestureRecognizer(
            UITapGestureRecognizer(target: room, action: #selector(RoomScan.handleTap(_:)))
        )
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        arView.session.delegate = room
        arView.session.run(config)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}

enum Surface: String, CaseIterable {
    case wall = "Wall"
    case floor = "Floor"
    case ceiling = "Ceiling"

    var color: UIColor {
        switch self {
        case .wall: return .systemCyan
        case .floor: return .systemOrange
        case .ceiling: return .systemPurple
        }
    }
}

/// What the user sees as one surface, like "Wall 3". Several ARKit
/// planes share one SurfaceID after a merge.
struct SurfaceID: Hashable {
    var kind: Surface
    var number: Int
    var name: String { "\(kind.rawValue) \(number)" }
}

/// One ARKit plane, its label, and the entities that draw it.
final class TrackedPlane {
    static let unitQuad = MeshResource.generatePlane(width: 1, depth: 1)

    var anchor: ARPlaneAnchor
    var id: SurfaceID
    var edited = false // user retyped or merged it: stop auto-labeling
    var labelText = ""
    let root: AnchorEntity // follows the ARKit plane as it moves
    let quad = ModelEntity(mesh: TrackedPlane.unitQuad)
    let label = Entity() // always turns to face the camera
    let text = ModelEntity()

    init(anchor: ARPlaneAnchor, id: SurfaceID) {
        self.anchor = anchor
        self.id = id
        root = AnchorEntity(anchor: anchor)
        root.addChild(quad)
        root.addChild(label)
        label.addChild(text)
        label.components.set(BillboardComponent())
    }
}

/// Keeps every surface ARKit has found, handles editing, and builds the
/// particle fill. ARKit calls the delegate methods on the main queue.
@Observable
final class RoomScan: NSObject, ARSessionDelegate {
    enum Phase { case scan, fill }

    /// Outdoor air is about 400 ppm. CO2 above that comes from people
    /// breathing out, so particles show only the excess: the particle
    /// ratio between two rooms is the real ratio of already-breathed air.
    static let outdoorPPM = 400.0
    /// CO2 in exhaled breath, about 38,000 ppm (Rudnick & Milton 2003).
    static let exhaledPPM = 38_000.0
    /// Visual scale only (not science): ppm above outdoor per
    /// (particle per cubic meter). Lower = more crowded everywhere.
    static let ppmPerParticle = 1.25
    /// Room height to use if no ceiling was found.
    static let defaultHeight: Float = 2.4

    static func particlesPerCubicMeter(ppm: Double) -> Double {
        max(ppm - outdoorPPM, 0) / ppmPerParticle
    }

    /// Rebreathed fraction (steady state): share of inhaled air that was
    /// exhaled by someone in the room, as a percent.
    static func rebreathedPercent(ppm: Double) -> Double {
        max(ppm - outdoorPPM, 0) / exhaledPPM * 100
    }

    var message: String?
    private(set) var phase = Phase.scan
    private(set) var selected: SurfaceID?
    private(set) var isMerging = false
    private(set) var mergePicks: Set<SurfaceID> = []
    private(set) var counts: [Surface: Int] = [:]
    private(set) var particleCount = 0
    private(set) var roomSize = SIMD3<Float>.zero

    @ObservationIgnored weak var arView: ARView?
    @ObservationIgnored private var planes: [UUID: TrackedPlane] = [:]
    @ObservationIgnored private var deleted: Set<UUID> = []
    @ObservationIgnored private var lastNumber: [Surface: Int] = [:]
    @ObservationIgnored private var airAnchor: AnchorEntity?
    @ObservationIgnored private var ppm = 650.0
    @ObservationIgnored private var dotSize: Float = 0.015

    var hasFloor: Bool { counts[.floor, default: 0] > 0 }
    var selectedName: String { selected?.name ?? "" }
    var selectedKind: Surface { selected?.kind ?? .wall }

    var status: String {
        if let message { return message }
        if phase == .fill {
            return String(format: "Room about %.1f × %.1f × %.1f m · %d particles",
                          roomSize.x, roomSize.z, roomSize.y, particleCount)
        }
        return "\(counts[.floor, default: 0]) floor · \(counts[.wall, default: 0]) walls · \(counts[.ceiling, default: 0]) ceiling\n"
            + "Walk slowly, point at each wall. Tap a surface to fix it."
    }

    // MARK: Steps

    func startFill(ppm: Double, dotSize: Float) {
        self.ppm = ppm
        self.dotSize = dotSize
        select(nil)
        phase = .fill
        for plane in planes.values { plane.root.isEnabled = false }
        buildFill()
    }

    func editRoom() {
        phase = .scan
        airAnchor?.isEnabled = false
        for plane in planes.values { plane.root.isEnabled = true }
    }

    // MARK: ARKit plane tracking

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        for case let anchor as ARPlaneAnchor in anchors where !deleted.contains(anchor.identifier) {
            let kind = guessKind(anchor)
            let id = matchingSurface(for: anchor, kind: kind) ?? SurfaceID(kind: kind, number: newNumber(kind))
            let plane = TrackedPlane(anchor: anchor, id: id)
            planes[anchor.identifier] = plane
            plane.root.isEnabled = phase == .scan
            arView?.scene.addAnchor(plane.root)
            place(plane)
            style(plane)
        }
        recount()
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        var relabeled = false
        for case let anchor as ARPlaneAnchor in anchors {
            guard let plane = planes[anchor.identifier] else { continue }
            plane.anchor = anchor
            // LiDAR classification (like "ceiling") can arrive after the plane does.
            let kind = guessKind(anchor)
            if !plane.edited && kind != plane.id.kind {
                plane.id = matchingSurface(for: anchor, kind: kind) ?? SurfaceID(kind: kind, number: newNumber(kind))
                style(plane)
                relabeled = true
            }
            place(plane)
        }
        if relabeled { recount() }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        for anchor in anchors {
            planes.removeValue(forKey: anchor.identifier)?.root.removeFromParent()
        }
        recount()
    }

    private func guessKind(_ anchor: ARPlaneAnchor) -> Surface {
        if anchor.alignment == .vertical { return .wall }
        if case .ceiling = anchor.classification { return .ceiling }
        return .floor // tables and seats too; the user can retype or delete them
    }

    /// ARKit often finds one real wall as several overlapping pieces
    /// (glass, mirrors and shower doors are worst). A new piece lying in
    /// the same plane as an existing surface of the same kind joins that
    /// surface instead of becoming a new "Wall 27".
    private func matchingSurface(for anchor: ARPlaneAnchor, kind: Surface) -> SurfaceID? {
        let normal = Self.normal(anchor)
        let center = Self.worldCenter(anchor)
        return planes.values.first { other in
            guard other.id.kind == kind, other.anchor.identifier != anchor.identifier else { return false }
            let otherNormal = Self.normal(other.anchor)
            let facesSameWay = abs(simd_dot(normal, otherNormal)) > 0.97 // within ~14°
            let gap = abs(simd_dot(center - Self.worldCenter(other.anchor), otherNormal))
            return facesSameWay && gap < 0.15 // within 15 cm of that plane
        }?.id
    }

    private static func normal(_ anchor: ARPlaneAnchor) -> SIMD3<Float> {
        let n = anchor.transform.columns.1
        return SIMD3(n.x, n.y, n.z)
    }

    private static func worldCenter(_ anchor: ARPlaneAnchor) -> SIMD3<Float> {
        let c = anchor.transform * SIMD4<Float>(anchor.center, 1)
        return SIMD3(c.x, c.y, c.z)
    }

    private func newNumber(_ kind: Surface) -> Int {
        lastNumber[kind, default: 0] += 1
        return lastNumber[kind]!
    }

    // Only write when the counts change: each write redraws the overlay,
    // and ARKit sends plane updates many times per second.
    private func recount() {
        var newCounts: [Surface: Int] = [:]
        for id in Set(planes.values.map(\.id)) { newCounts[id.kind, default: 0] += 1 }
        if newCounts != counts { counts = newCounts }
        refreshLabels()
    }

    /// One floating label per surface, on its biggest piece, so merged
    /// pieces don't stack "Wall 3" labels on top of each other.
    private func refreshLabels() {
        var biggest: [SurfaceID: TrackedPlane] = [:]
        for plane in planes.values {
            if let current = biggest[plane.id], area(current.anchor) >= area(plane.anchor) { continue }
            biggest[plane.id] = plane
        }
        for plane in planes.values { plane.label.isEnabled = biggest[plane.id] === plane }
    }

    // MARK: Drawing the surfaces

    /// Size and place the quad to match the plane's current extent.
    private func place(_ plane: TrackedPlane) {
        let extent = plane.anchor.planeExtent
        plane.quad.transform = Transform(
            scale: [extent.width, 1, extent.height],
            rotation: simd_quatf(angle: extent.rotationOnYAxis, axis: [0, 1, 0]),
            translation: plane.anchor.center
        )
        plane.label.position = plane.anchor.center + [0, 0.03, 0]
    }

    /// Selected = yellow, picked for merge = green, otherwise its type's color.
    private func style(_ plane: TrackedPlane) {
        let color: UIColor
        var opacity: Float = 0.55
        if plane.id == selected {
            color = .systemYellow
        } else if mergePicks.contains(plane.id) {
            color = .systemGreen
        } else {
            color = plane.id.kind.color
            opacity = 0.25
        }
        var material = UnlitMaterial(color: color)
        material.blending = .transparent(opacity: .init(floatLiteral: opacity))
        plane.quad.model?.materials = [material]

        guard plane.labelText != plane.id.name else { return }
        plane.labelText = plane.id.name
        let mesh = MeshResource.generateText(plane.labelText, extrusionDepth: 0.002,
                                             font: .boldSystemFont(ofSize: 0.12))
        plane.text.model = ModelComponent(mesh: mesh, materials: [UnlitMaterial(color: .white)])
        plane.text.position = -mesh.bounds.center
    }

    private func restyleAll() {
        for plane in planes.values { style(plane) }
    }

    // MARK: Selecting and editing (step 1 only)

    @objc func handleTap(_ tap: UITapGestureRecognizer) {
        guard phase == .scan, let arView else { return }
        let hits = arView.raycast(from: tap.location(in: arView),
                                  allowing: .existingPlaneGeometry, alignment: .any)
        let hit = hits.lazy.compactMap { $0.anchor.flatMap { self.planes[$0.identifier] } }.first
        if isMerging {
            guard let hit, hit.id != selected else { return }
            if mergePicks.contains(hit.id) { mergePicks.remove(hit.id) } else { mergePicks.insert(hit.id) }
            restyleAll()
        } else {
            select(hit?.id)
        }
    }

    func select(_ id: SurfaceID?) {
        selected = id
        isMerging = false
        mergePicks = []
        restyleAll()
    }

    func startMerge() {
        isMerging = true
    }

    func cancelMerge() {
        isMerging = false
        mergePicks = []
        restyleAll()
    }

    /// Every picked surface takes the selected surface's type and number.
    func mergePicked() {
        guard let target = selected else { return }
        for plane in planes.values where mergePicks.contains(plane.id) {
            plane.id = target
            plane.edited = true
        }
        isMerging = false
        mergePicks = []
        afterEdit()
    }

    func setKind(_ kind: Surface) {
        guard let from = selected, kind != from.kind else { return }
        let to = SurfaceID(kind: kind, number: newNumber(kind))
        for plane in planes.values where plane.id == from {
            plane.id = to
            plane.edited = true
        }
        selected = to
        afterEdit()
    }

    func deleteSelected() {
        guard let target = selected else { return }
        for (key, plane) in planes where plane.id == target {
            deleted.insert(key) // so ARKit updates don't bring it back
            plane.root.removeFromParent()
            planes[key] = nil
        }
        selected = nil
        afterEdit()
    }

    private func afterEdit() {
        restyleAll()
        recount()
    }

    // MARK: Particle fill (step 2)

    /// New ppm or dot size: update the running particles, no rescan.
    func updateAir(ppm: Double, dotSize: Float) {
        self.ppm = ppm
        self.dotSize = dotSize
        applyAir()
    }

    private func buildFill() {
        guard let arView, hasFloor else { return }

        // Line the box up with the biggest wall so it matches the room.
        let biggestWall = planes.values
            .filter { $0.id.kind == .wall }
            .max { area($0.anchor) < area($1.anchor) }
        var yaw: Float = 0
        if let normal = biggestWall?.anchor.transform.columns.1 { yaw = atan2(normal.x, normal.z) }
        let turn = simd_quatf(angle: yaw, axis: [0, 1, 0])

        // Box around every surface outline, measured in the wall-aligned
        // frame. Bottom = lowest floor, top = highest ceiling.
        // Limit: a box, not the real room shape; L-shaped rooms or planes
        // seen through a doorway make it too big (delete those surfaces).
        var lo = SIMD3<Float>(repeating: .infinity)
        var hi = -lo
        var floorY = Float.infinity
        var ceilingY = -Float.infinity
        for plane in planes.values {
            for vertex in plane.anchor.geometry.boundaryVertices {
                let world = plane.anchor.transform * SIMD4<Float>(vertex, 1)
                let p = turn.inverse.act(SIMD3<Float>(world.x, world.y, world.z))
                lo = simd_min(lo, p)
                hi = simd_max(hi, p)
                if plane.id.kind == .floor { floorY = min(floorY, p.y) }
                if plane.id.kind == .ceiling { ceilingY = max(ceilingY, p.y) }
            }
        }
        lo.y = floorY
        hi.y = ceilingY > floorY ? ceilingY : floorY + Self.defaultHeight
        roomSize = hi - lo

        var emitter = ParticleEmitterComponent()
        emitter.emitterShape = .box
        emitter.emitterShapeSize = roomSize
        emitter.birthLocation = .volume
        emitter.speed = 0
        emitter.mainEmitter.lifeSpan = 6
        emitter.mainEmitter.opacityCurve = .gradualFadeInOut
        emitter.mainEmitter.acceleration = .zero
        emitter.mainEmitter.noiseStrength = 0.03 // slow drift, like air
        emitter.mainEmitter.isLightingEnabled = false

        airAnchor?.removeFromParent()
        let anchor = AnchorEntity(world: turn.act((lo + hi) / 2))
        anchor.orientation = turn
        anchor.components.set(emitter)
        arView.scene.addAnchor(anchor)
        airAnchor = anchor
        applyAir()
    }

    /// Density, color and dot size from the current settings. Existing
    /// particles keep their look and fade out within 6 s, so changes blend in.
    private func applyAir() {
        guard let airAnchor, var emitter = airAnchor.components[ParticleEmitterComponent.self] else { return }
        let volume = Double(roomSize.x * roomSize.y * roomSize.z)
        // Limit: capped for frame rate; very big rooms at very high ppm
        // stop getting denser at the cap. Raise it if the phone keeps up.
        let count = min(Int(volume * Self.particlesPerCubicMeter(ppm: ppm)), 80_000)
        emitter.mainEmitter.birthRate = Float(Double(count) / emitter.mainEmitter.lifeSpan)
        emitter.mainEmitter.size = dotSize
        emitter.mainEmitter.color = .constant(.single(airColor(ppm)))
        airAnchor.components.set(emitter)
        if count != particleCount { particleCount = count }
    }

    private func area(_ anchor: ARPlaneAnchor) -> Float {
        anchor.planeExtent.width * anchor.planeExtent.height
    }
}
