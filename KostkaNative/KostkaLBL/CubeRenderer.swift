import SceneKit
import UIKit
import simd

/// Scena 3D z kostką (SceneKit): budowa, synchronizacja z modelem i animacja ruchów.
final class CubeRenderer {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let world = SCNNode()
    private let root = SCNNode()
    private let labelsNode = SCNNode()
    private var nodes: [Int: SCNNode] = [:]
    private(set) var size = 0
    private var pivot: SCNNode?
    private var animToken = 0

    static let background = UIColor(red: 0.059, green: 0.067, blue: 0.082, alpha: 1)

    static func uiColor(_ c: Character) -> UIColor {
        switch c {
        case "W": return UIColor(red: 0.957, green: 0.957, blue: 0.957, alpha: 1)
        case "Y": return UIColor(red: 1.0, green: 0.835, blue: 0.0, alpha: 1)
        case "G": return UIColor(red: 0.0, green: 0.651, blue: 0.318, alpha: 1)
        case "B": return UIColor(red: 0.039, green: 0.357, blue: 0.839, alpha: 1)
        case "R": return UIColor(red: 0.847, green: 0.118, blue: 0.141, alpha: 1)
        case "O": return UIColor(red: 1.0, green: 0.478, blue: 0.0, alpha: 1)
        default: return UIColor(white: 0.23, alpha: 1)
        }
    }

    init() {
        scene.background.contents = CubeRenderer.background
        scene.rootNode.addChildNode(world)
        world.addChildNode(root)
        buildLights()
        buildCubies(3)
        buildLabels()

        let cam = SCNCamera()
        cam.fieldOfView = 38
        cam.zNear = 0.1
        cam.zFar = 100
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
        placeCamera(animated: false)
    }

    // MARK: Budowa sceny

    private func buildLights() {
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light!.type = .ambient
        amb.light!.intensity = 750
        scene.rootNode.addChildNode(amb)

        let d1 = SCNNode()
        d1.light = SCNLight()
        d1.light!.type = .directional
        d1.light!.intensity = 550
        d1.position = SCNVector3(5, 8, 6)
        d1.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(d1)

        let d2 = SCNNode()
        d2.light = SCNLight()
        d2.light!.type = .directional
        d2.light!.intensity = 450
        d2.position = SCNVector3(-3, -8, 5)
        d2.look(at: SCNVector3Zero)
        scene.rootNode.addChildNode(d2)
    }

    private func buildCubies(_ n: Int) {
        cancelAnimation()
        for (_, node) in nodes { node.removeFromParentNode() }
        nodes = [:]
        size = n
        let sc = 3 / Float(n)
        root.simdScale = SIMD3(sc, sc, sc)
        let body = SCNBox(width: 0.96, height: 0.96, length: 0.96, chamferRadius: 0.07)
        let bodyMat = SCNMaterial()
        bodyMat.diffuse.contents = UIColor(white: 0.07, alpha: 1)
        bodyMat.lightingModel = .lambert
        body.materials = [bodyMat]

        var mats: [Character: SCNMaterial] = [:]
        for c in Array("WYGBRO") {
            let m = SCNMaterial()
            m.diffuse.contents = CubeRenderer.uiColor(c)
            m.lightingModel = .lambert
            m.isDoubleSided = true
            mats[c] = m
        }

        let cube0 = NCube(n)
        for q in cube0.c {
            let g = SCNNode()
            g.addChildNode(SCNNode(geometry: body))
            for s in q.st {
                let plane = SCNPlane(width: 0.84, height: 0.84)
                plane.cornerRadius = 0.12
                plane.materials = [mats[s.col]!]
                let sn = SCNNode(geometry: plane)
                sn.simdPosition = s.n0 * 0.485
                sn.eulerAngles = CubeRenderer.euler(for: s.n0)
                g.addChildNode(sn)
            }
            root.addChildNode(g)
            nodes[q.id] = g
        }
    }

    /// Obrót płaszczyzny (domyślnie skierowanej na +z) tak, by patrzyła wzdłuż normalnej.
    private static func euler(for n: SIMD3<Float>) -> SCNVector3 {
        if n.x == 1 { return SCNVector3(0, Float.pi / 2, 0) }
        if n.x == -1 { return SCNVector3(0, -Float.pi / 2, 0) }
        if n.y == 1 { return SCNVector3(-Float.pi / 2, 0, 0) }
        if n.y == -1 { return SCNVector3(Float.pi / 2, 0, 0) }
        if n.z == -1 { return SCNVector3(0, Float.pi, 0) }
        return SCNVector3(0, 0, 0)
    }

    private func buildLabels() {
        world.addChildNode(labelsNode)
        for f in FACES {
            let text = SCNText(string: String(f.name), extrusionDepth: 0)
            text.font = UIFont.systemFont(ofSize: 10, weight: .bold)
            text.flatness = 0.2
            let mat = SCNMaterial()
            mat.diffuse.contents = UIColor(white: 1, alpha: 0.85)
            mat.lightingModel = .constant
            mat.isDoubleSided = true
            text.materials = [mat]
            let tn = SCNNode(geometry: text)
            let (minB, maxB) = tn.boundingBox
            tn.pivot = SCNMatrix4MakeTranslation((minB.x + maxB.x) / 2, (minB.y + maxB.y) / 2, 0)
            tn.scale = SCNVector3(0.05, 0.05, 0.05)

            let holder = SCNNode()
            holder.simdPosition = f.n * 2.35
            holder.constraints = [SCNBillboardConstraint()]
            holder.addChildNode(tn)
            labelsNode.addChildNode(holder)
        }
    }

    // MARK: Widok

    func setLabelsVisible(_ v: Bool) {
        labelsNode.isHidden = !v
    }

    private var theta: Float = 0.62
    private var phi: Float = 1.0
    private let dist: Float = 9.6

    private func placeCamera(animated: Bool) {
        let pos = SCNVector3(dist * sin(phi) * sin(theta), dist * cos(phi), dist * sin(phi) * cos(theta))
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.8 : 0
        cameraNode.position = pos
        cameraNode.look(at: SCNVector3Zero, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        SCNTransaction.commit()
    }

    /// Ustawia wysokość kamery (np. 2.05 = widok od dołu) i przywraca domyślny obrót kostki.
    func setView(phi newPhi: Float, animated: Bool) {
        if abs(newPhi - phi) < 0.001 { return }
        phi = newPhi
        theta = 0.62
        resetWorld(animated: animated)
        placeCamera(animated: animated)
    }

    /// Swobodny obrót kostki palcem – dookoła, w każdą stronę (360°).
    func orbit(dx: Float, dy: Float) {
        let up = cameraNode.simdWorldUp, right = cameraNode.simdWorldRight
        let q = simd_quatf(angle: dx * 0.01, axis: up) * simd_quatf(angle: dy * 0.01, axis: right)
        world.simdOrientation = simd_normalize(q * world.simdOrientation)
    }

    private func resetWorld(animated: Bool) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.6 : 0
        world.simdOrientation = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        SCNTransaction.commit()
    }

    func resetCamera() {
        theta = 0.62
        resetWorld(animated: true)
        placeCamera(animated: true)
    }

    // MARK: Synchronizacja i animacja

    func sync(_ cube: NCube) {
        cancelAnimation()
        if cube.n != size { buildCubies(cube.n) }
        for q in cube.c {
            guard let n = nodes[q.id] else { continue }
            n.simdPosition = q.p
            n.simdOrientation = simd_quatf(simd_float3x3(columns: (q.m[0], q.m[1], q.m[2])))
        }
    }

    /// Animuje ruch `mv` na kostce w stanie `cube` (przed ruchem). Po zakończeniu woła `completion`.
    func animate(_ mv: String, on cube: NCube, duration: Double, completion: @escaping () -> Void) {
        cancelAnimation()
        if cube.n != size { sync(cube) }
        guard let d = moveSpec(cube.n, mv) else { completion(); return }
        let s = d.t == -1 ? -d.s : d.s
        let angle = Float(s) * Float.pi / 2 * (d.t == 2 ? 2 : 1)

        let p = SCNNode()
        root.addChildNode(p)
        for q in cube.c {
            if !cube.affected(d, q) { continue }
            if let n = nodes[q.id] { p.addChildNode(n) }
        }
        pivot = p
        animToken += 1
        let token = animToken

        let axis = SCNVector3(d.axis == 0 ? 1 : 0, d.axis == 1 ? 1 : 0, d.axis == 2 ? 1 : 0)
        let action = SCNAction.rotate(by: CGFloat(angle), around: axis, duration: duration)
        action.timingMode = .easeInEaseOut
        p.runAction(action) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, token == self.animToken else { return }
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                self.releasePivot()
                completion()
                SCNTransaction.commit()
            }
        }
    }

    /// Przerywa trwającą animację (stan wizualny trzeba potem ustawić przez `sync`).
    func cancelAnimation() {
        animToken += 1
        guard let p = pivot else { return }
        p.removeAllActions()
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        releasePivot()
        SCNTransaction.commit()
    }

    private func releasePivot() {
        guard let p = pivot else { return }
        for n in p.childNodes { root.addChildNode(n) }
        p.removeFromParentNode()
        pivot = nil
    }
}
