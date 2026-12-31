import AVFoundation
import SceneKit
import SwiftUI
import UIKit

// MARK: - Screen

struct CowbellScreen: View {
    @State private var ringToken = 0
    @State private var showHint = true
    @State private var lastRingAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ZStack {
                background

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 8)

                    CowbellSceneView(ringToken: ringToken, reduceMotion: reduceMotion)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, 8)

                    controls
                        .padding(20)
                }

                ShakeDetectorView {
                    ring(reason: "shake")
                }
                .frame(width: 0, height: 0)
            }
            .navigationTitle("Cowbell")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .onAppear {
                CowbellAudio.shared.prepare()
            }
            .onReceive(NotificationCenter.default.publisher(for: .cowbellTapped)) { _ in
                ring(reason: "tap")
            }
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark ? [
                    Color(red: 0.16, green: 0.05, blue: 0.08),
                    Color(red: 0.08, green: 0.04, blue: 0.05),
                    Color(red: 0.03, green: 0.03, blue: 0.035)
                ] : [
                    Color(red: 0.98, green: 0.97, blue: 0.96),
                    Color(red: 0.94, green: 0.92, blue: 0.91),
                    Color(red: 0.86, green: 0.83, blue: 0.83)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            // Soft spotlight behind the bell.
            RadialGradient(
                colors: colorScheme == .dark ? [
                    Color(red: 0.55, green: 0.10, blue: 0.18).opacity(0.55),
                    Color(red: 0.55, green: 0.10, blue: 0.18).opacity(0.0)
                ] : [
                    Color.white.opacity(0.95),
                    Color.white.opacity(0.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.46),
                startRadius: 10,
                endRadius: 330
            )
        }
        .ignoresSafeArea()
    }

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(uiColor: DarkAccentPalette.color(DarkAccentPalette.current.secondary))
            : Color(red: 0.33, green: 0.30, blue: 0.31)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("HAIL STATE")
                .font(.caption.weight(.heavy))
                .tracking(3)
                .foregroundStyle(colorScheme == .dark ? Color.msMaroonAccent : Color.msMaroon)
            Text("The Cowbell")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(colorScheme == .dark ? Color.white : Color(red: 0.15, green: 0.12, blue: 0.12))
            Text(showHint ? "Shake your phone — or tap RING IT" : "Maroon steel · wood handle · official State script")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(secondaryText)
                .multilineTextAlignment(.center)
                .animation(.easeInOut, value: showHint)
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        VStack(spacing: 14) {
            Button {
                ring(reason: "tap")
            } label: {
                Label("RING IT", systemImage: "bell.fill")
                    .font(.title3.weight(.black))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color.msMaroon, Color(red: 0.55, green: 0.08, blue: 0.16)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .foregroundStyle(.white)
                    .shadow(color: Color.msMaroon.opacity(0.45), radius: 12, y: 4)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(flexibility: .solid, intensity: 1.0), trigger: ringToken)

            Text("Shake hard · volume up · Hail State")
                .font(.caption.weight(.semibold))
                .foregroundStyle(secondaryText)
        }
    }

    private func ring(reason: String) {
        if let last = lastRingAt, Date().timeIntervalSince(last) < 0.12 { return }
        lastRingAt = Date()
        ringToken &+= 1
        showHint = false
        CowbellAudio.shared.playLoud()
        if !reduceMotion {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1.0)
        }
    }
}

// MARK: - 3D Scene

struct CowbellSceneView: UIViewRepresentable {
    var ringToken: Int
    var reduceMotion: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = CowbellFittingSCNView()
        view.scene = CowbellSceneBuilder.makeScene()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.isPlaying = true
        view.preferredFramesPerSecond = 60
        context.coordinator.sceneView = view

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.reduceMotion = reduceMotion
        if context.coordinator.lastRingToken != ringToken {
            context.coordinator.lastRingToken = ringToken
            CowbellSceneBuilder.animateRing(in: uiView.scene, reduceMotion: reduceMotion)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject {
        var sceneView: SCNView?
        var lastRingToken = 0
        var reduceMotion = false

        /// Tapping the bell itself rings it, same as the RING IT button.
        @objc func handleTap() {
            NotificationCenter.default.post(name: .cowbellTapped, object: nil)
        }
    }
}

extension Notification.Name {
    static let cowbellTapped = Notification.Name("FormerDawgsCowbellTapped")
}

/// SCNView that keeps the whole cowbell in frame at every size: small and large
/// iPhones, and iPhone Duo folded or unfolded. Each layout pass it measures the
/// bell's extent (including the extremes of the ring swing) in camera space and
/// dollies the camera so that extent fits inside the viewport with a margin.
final class CowbellFittingSCNView: SCNView {
    private var lastFittedSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }
        if bounds.size != lastFittedSize {
            lastFittedSize = bounds.size
            fitCamera()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        fitCamera()
    }

    func fitCamera() {
        guard let scene,
              let cameraNode = pointOfView ?? scene.rootNode.childNodes.first(where: { $0.camera != nil }),
              let camera = cameraNode.camera else { return }
        camera.projectionDirection = .vertical
        let aspect = Float(bounds.width / max(bounds.height, 1))
        let vHalf = Float(camera.fieldOfView) * .pi / 180 / 2
        let hHalf = atan(tan(vHalf) * aspect)

        // Camera basis: fixed viewing direction.
        let dir = CowbellSceneBuilder.viewDirection
        let target = CowbellSceneBuilder.viewTarget
        cameraNode.eulerAngles = SCNVector3Zero
        cameraNode.position = SCNVector3(target + dir * 5)
        cameraNode.look(at: SCNVector3(target))

        let transform = cameraNode.simdWorldTransform
        let inv = simd_inverse(transform)
        let right = SIMD3<Float>(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z)
        let up = SIMD3<Float>(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z)
        let back = SIMD3<Float>(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)

        var needed: Float = 0.5
        for p in CowbellSceneBuilder.framingPoints {
            let c = inv * SIMD4<Float>(p.x, p.y, p.z, 1)
            let local = SIMD3<Float>(c.x, c.y, c.z) // camera at origin looking down -z
            let depthFromTarget = -local.z // distance in front of camera
            _ = depthFromTarget
            // Point relative to the look-at target, in camera axes.
            let rel = p - target
            let x = abs(simd_dot(rel, right))
            let y = abs(simd_dot(rel, up))
            let toward = simd_dot(rel, back) // positive if closer to camera than target
            let dH = x / tan(hHalf) - toward
            let dV = y / tan(vHalf) - toward
            needed = max(needed, max(dH, dV))
        }
        let distance = needed * 1.05
        cameraNode.position = SCNVector3(target + back * distance)
        camera.zNear = 0.05
        camera.zFar = Double(distance * 4 + 20)
    }
}

/// Mississippi State cowbell: maroon powder-coated folded-sheet body with a
/// rolled steel mouth rim, steel strap handle, visible steel clapper, and the
/// official State script in white on the front face.
enum CowbellSceneBuilder {
    static let bellName = "cowbell"
    static let clapperName = "clapper"
    static let swingName = "swingPivot"

    /// Direction from the look-at target toward the camera (three-quarter view, slightly above).
    static let viewDirection: SIMD3<Float> = simd_normalize(SIMD3<Float>(0.42, 0.30, 1.0))
    static let viewTarget = SIMD3<Float>(0, -1.28, 0)

    // Bell body dimensions (model units).
    static let bodyTop: Float = -1.02
    static let bodyBottom: Float = -2.22
    static let topHalfW: Float = 0.36
    static let topHalfD: Float = 0.22
    static let botHalfW: Float = 0.66
    static let botHalfD: Float = 0.40
    static let wall: Float = 0.028

    /// Points (world space) that must stay inside the frame, sampled at rest
    /// and at both extremes of the swing.
    static var framingPoints: [SIMD3<Float>] {
        let base: [SIMD3<Float>] = [
            SIMD3(0, 0.06, 0), SIMD3(0.12, 0, 0.1), SIMD3(-0.12, 0, -0.1),
            SIMD3(botHalfW + 0.05, bodyBottom - 0.05, botHalfD + 0.05),
            SIMD3(-(botHalfW + 0.05), bodyBottom - 0.05, botHalfD + 0.05),
            SIMD3(botHalfW + 0.05, bodyBottom - 0.05, -(botHalfD + 0.05)),
            SIMD3(-(botHalfW + 0.05), bodyBottom - 0.05, -(botHalfD + 0.05)),
            SIMD3(botHalfW + 0.05, bodyBottom - 0.05, 0),
            SIMD3(-(botHalfW + 0.05), bodyBottom - 0.05, 0),
            SIMD3(0, bodyBottom - 0.40, 0), // clapper tip
            SIMD3(topHalfW, bodyTop, topHalfD), SIMD3(-topHalfW, bodyTop, -topHalfD)
        ]
        var out: [SIMD3<Float>] = []
        for angle: Float in [0, 0.27, -0.27] {
            let c = cos(angle), s = sin(angle)
            for p in base {
                // Rotation about Z through the pivot at the origin.
                out.append(SIMD3(p.x * c - p.y * s, p.x * s + p.y * c, p.z))
            }
        }
        return out
    }

    // MARK: Scene

    static func makeScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = false
        camera.exposureOffset = 0
        camera.bloomIntensity = 0.25
        camera.bloomThreshold = 0.9
        camera.bloomBlurRadius = 6
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(viewTarget + viewDirection * 5)
        cameraNode.look(at: SCNVector3(viewTarget))
        scene.rootNode.addChildNode(cameraNode)

        scene.lightingEnvironment.contents = studioEnvironment()
        scene.lightingEnvironment.intensity = 1.15

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 850
        key.light?.color = UIColor(red: 1.0, green: 0.98, blue: 0.95, alpha: 1)
        key.light?.castsShadow = false
        key.eulerAngles = SCNVector3(-0.9, 0.6, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 260
        fill.light?.color = UIColor(red: 0.92, green: 0.94, blue: 1.0, alpha: 1)
        fill.eulerAngles = SCNVector3(-0.2, -0.9, 0)
        scene.rootNode.addChildNode(fill)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 520
        rim.light?.color = UIColor(white: 1, alpha: 1)
        rim.eulerAngles = SCNVector3(-0.5, .pi - 0.5, 0)
        scene.rootNode.addChildNode(rim)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 120
        ambient.light?.color = UIColor(white: 1, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        // Soft contact shadow that fades out well before its edges, so there is
        // no visible box or floor line against the screen background.
        let shadow = SCNPlane(width: 3.4, height: 1.7)
        let shadowMat = SCNMaterial()
        shadowMat.lightingModel = .constant
        shadowMat.diffuse.contents = shadowTexture()
        shadowMat.writesToDepthBuffer = false
        shadowMat.readsFromDepthBuffer = true
        // Fade only the floor shadow before it reaches any edge of the view.
        // The bell, handle and clapper use separate materials and stay unchanged.
        shadowMat.shaderModifiers = [
            .geometry: """
            #pragma varyings
            float4 shadowClipPosition;
            #pragma body
            out.shadowClipPosition = scn_node.modelViewProjectionTransform * float4(_geometry.position.xyz, 1.0);
            """,
            .surface: """
            #pragma varyings
            float4 shadowClipPosition;
            #pragma body
            float2 shadowNDC = in.shadowClipPosition.xy / max(in.shadowClipPosition.w, 0.0001);
            float2 shadowScreen = float2(shadowNDC.x * 0.5 + 0.5, 0.5 - shadowNDC.y * 0.5);
            float bottomFade = 1.0 - smoothstep(0.86, 0.99, shadowScreen.y);
            float topFade = smoothstep(0.01, 0.08, shadowScreen.y);
            float leftFade = smoothstep(0.01, 0.08, shadowScreen.x);
            float rightFade = 1.0 - smoothstep(0.92, 0.99, shadowScreen.x);
            _surface.diffuse *= bottomFade * topFade * leftFade * rightFade;
            """
        ]
        shadow.materials = [shadowMat]
        let shadowNode = SCNNode(geometry: shadow)
        shadowNode.eulerAngles.x = -.pi / 2
        shadowNode.position = SCNVector3(0, bodyBottom - 0.34, 0.05)
        shadowNode.renderingOrder = -10
        scene.rootNode.addChildNode(shadowNode)

        let bellRoot = makeCowbellNode()
        bellRoot.name = bellName
        scene.rootNode.addChildNode(bellRoot)

        return scene
    }

    // MARK: Materials

    static func pbr(_ color: UIColor, metal: CGFloat, rough: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = metal
        m.roughness.contents = rough
        return m
    }

    // MARK: Model

    static func makeCowbellNode() -> SCNNode {
        let root = SCNNode()

        let maroon = UIColor(red: 0.40, green: 0.045, blue: 0.115, alpha: 1)
        let body = pbr(maroon, metal: 0.0, rough: 0.34)
        body.clearCoat.contents = 0.85
        body.clearCoatRoughness.contents = 0.18

        let inside = pbr(UIColor(red: 0.20, green: 0.02, blue: 0.055, alpha: 1), metal: 0.1, rough: 0.55)
        inside.isDoubleSided = false

        let steel = pbr(UIColor(red: 0.80, green: 0.81, blue: 0.83, alpha: 1), metal: 1.0, rough: 0.24)
        let brushedSteel = pbr(UIColor(red: 0.74, green: 0.75, blue: 0.77, alpha: 1), metal: 1.0, rough: 0.36)
        let darkSteel = pbr(UIColor(red: 0.42, green: 0.43, blue: 0.45, alpha: 1), metal: 1.0, rough: 0.42)

        // The swing pivot sits at the top of the handle, where a hand holds it.
        let swing = SCNNode()
        swing.name = swingName
        root.addChildNode(swing)

        // —— Folded sheet-metal body (hollow, open mouth) ——
        let shell = SCNNode(geometry: bellShellGeometry(outer: body, inner: inside, rim: steel))
        swing.addChildNode(shell)

        // Folded seam where the sheet overlaps on the right side.

        // —— Crown strap: steel band across the top, riveted, rising into the handle ——
        let strap = strapGeometry()
        strap.materials = [brushedSteel]
        let strapNode = SCNNode(geometry: strap)
        strapNode.position = SCNVector3(0, bodyTop + 0.012, 0)
        swing.addChildNode(strapNode)

        for sx: Float in [-0.20, 0.20] {
            for sz: Float in [-1, 1] {
                let rivet = SCNSphere(radius: 0.026)
                rivet.segmentCount = 20
                rivet.materials = [steel]
                let n = SCNNode(geometry: rivet)
                let z = sz * (topHalfD + 0.012 + (bodyTop - (bodyTop - 0.0)) * 0)
                n.position = SCNVector3(sx, bodyTop - 0.10, sz * depthAt(y: bodyTop - 0.10, inset: -0.004))
                _ = z
                n.scale = SCNVector3(1, 1, 0.55)
                swing.addChildNode(n)
            }
        }

        // —— Handle: straight turned-wood grip in a steel socket on the crown ——
        let handle = woodHandleNode(steel: brushedSteel, brightSteel: steel)
        swing.addChildNode(handle)

        // —— Clapper, hanging from the crown and showing below the mouth ——
        let clapperPivot = SCNNode()
        clapperPivot.position = SCNVector3(0, bodyTop - 0.02, 0)
        swing.addChildNode(clapperPivot)

        let rod = SCNCylinder(radius: 0.024, height: 1.34)
        rod.radialSegmentCount = 16
        rod.materials = [darkSteel]
        let rodNode = SCNNode(geometry: rod)
        rodNode.position = SCNVector3(0, -0.67, 0)
        clapperPivot.addChildNode(rodNode)

        let ball = SCNSphere(radius: 0.15)
        ball.segmentCount = 36
        ball.materials = [steel]
        let ballNode = SCNNode(geometry: ball)
        ballNode.name = clapperName
        ballNode.position = SCNVector3(0, -1.42, 0)
        ballNode.scale = SCNVector3(1, 1.18, 1)
        clapperPivot.addChildNode(ballNode)
        clapperPivot.name = "clapperPivot"

        // —— Official State script on the front face ——
        if let logo = whiteStateLogo() {
            let aspect = Float(logo.size.width / max(logo.size.height, 1))
            let logoW: Float = 0.92
            let logoH = logoW / aspect
            let plane = SCNPlane(width: CGFloat(logoW), height: CGFloat(logoH))
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = logo
            mat.metalness.contents = 0.0
            mat.roughness.contents = 0.45
            mat.transparencyMode = .aOne
            mat.blendMode = .alpha
            mat.writesToDepthBuffer = false
            plane.materials = [mat]

            let y: Float = -1.62
            let slope = atan((botHalfD - topHalfD) / (bodyTop - bodyBottom)) // face tilt from vertical
            let node = SCNNode(geometry: plane)
            node.position = SCNVector3(0, y, depthAt(y: y, inset: 0.004))
            node.eulerAngles.x = slope
            node.renderingOrder = 5
            swing.addChildNode(node)
        }

        // Resting three-quarter pose.
        root.eulerAngles = SCNVector3(0, -0.42, 0)
        return root
    }

    /// Outer half-depth of the front face at height y.
    static func depthAt(y: Float, inset: Float) -> Float {
        let t = (bodyTop - y) / (bodyTop - bodyBottom)
        return topHalfD + (botHalfD - topHalfD) * t + inset
    }

    static func halfWidthAt(y: Float) -> Float {
        let t = (bodyTop - y) / (bodyTop - bodyBottom)
        return topHalfW + (botHalfW - topHalfW) * t
    }

    // MARK: Geometry helpers

    /// Rounded-rectangle ring in the XZ plane, counter-clockwise, with outward 2D normals.
    static func ring(halfW: Float, halfD: Float, radius: Float, cornerSegments: Int = 6) -> [(p: SIMD2<Float>, n: SIMD2<Float>)] {
        let r = max(0.001, min(radius, min(halfW, halfD) * 0.95))
        let corners: [(SIMD2<Float>, Float)] = [
            (SIMD2(halfW - r, halfD - r), 0),
            (SIMD2(-(halfW - r), halfD - r), .pi / 2),
            (SIMD2(-(halfW - r), -(halfD - r)), .pi),
            (SIMD2(halfW - r, -(halfD - r)), 3 * .pi / 2)
        ]
        var out: [(SIMD2<Float>, SIMD2<Float>)] = []
        for (c, start) in corners {
            for i in 0...cornerSegments {
                let a = start + Float(i) / Float(cornerSegments) * (.pi / 2)
                let n = SIMD2<Float>(cos(a), sin(a))
                out.append((c + n * r, n))
            }
        }
        return out
    }

    struct MeshBuilder {
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [Int32] = []

        mutating func addVertex(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ uv: CGPoint = .zero) -> Int32 {
            vertices.append(SCNVector3(p))
            normals.append(SCNVector3(n))
            uvs.append(uv)
            return Int32(vertices.count - 1)
        }

        mutating func quad(_ a: Int32, _ b: Int32, _ c: Int32, _ d: Int32) {
            indices.append(contentsOf: [a, b, c, a, c, d])
        }

        func geometry(materials: [SCNMaterial], elementIndices: [[Int32]]? = nil) -> SCNGeometry {
            let v = SCNGeometrySource(vertices: vertices)
            let n = SCNGeometrySource(normals: normals)
            let t = SCNGeometrySource(textureCoordinates: uvs)
            let groups = elementIndices ?? [indices]
            let elements = groups.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) }
            let g = SCNGeometry(sources: [v, n, t], elements: elements)
            g.materials = materials
            return g
        }
    }

    /// Hollow tapered shell: outer walls, inner walls, closed crown, rolled mouth rim.
    static func bellShellGeometry(outer: SCNMaterial, inner: SCNMaterial, rim: SCNMaterial) -> SCNGeometry {
        var outerMesh = MeshBuilder()
        var innerMesh = MeshBuilder()
        var rimMesh = MeshBuilder()

        let cornerR: Float = 0.07
        let topOuter = ring(halfW: topHalfW, halfD: topHalfD, radius: cornerR)
        let botOuter = ring(halfW: botHalfW, halfD: botHalfD, radius: cornerR * 1.6)
        let count = topOuter.count

        // Tilt of the walls, used to tip the normals.
        let slopeW = (botHalfW - topHalfW) / (bodyTop - bodyBottom)
        let slopeD = (botHalfD - topHalfD) / (bodyTop - bodyBottom)

        func wallNormal(_ n: SIMD2<Float>, outward: Bool) -> SIMD3<Float> {
            let ny = n.x * n.x * slopeW + n.y * n.y * slopeD
            var v = simd_normalize(SIMD3<Float>(n.x, ny, n.y))
            if !outward { v = -v }
            return v
        }

        // Outer wall
        var topIdx: [Int32] = []
        var botIdx: [Int32] = []
        for i in 0..<count {
            let a = topOuter[i], b = botOuter[i]
            let u = CGFloat(i) / CGFloat(count - 1)
            topIdx.append(outerMesh.addVertex(SIMD3(a.p.x, bodyTop, a.p.y), wallNormal(a.n, outward: true), CGPoint(x: u, y: 0)))
            botIdx.append(outerMesh.addVertex(SIMD3(b.p.x, bodyBottom, b.p.y), wallNormal(b.n, outward: true), CGPoint(x: u, y: 1)))
        }
        for i in 0..<count {
            outerMesh.quad(topIdx[i], botIdx[i], botIdx[(i + 1) % count], topIdx[(i + 1) % count])
        }

        // Crown (top plate), slightly domed by a raised center.
        let crownCenter = outerMesh.addVertex(SIMD3(0, bodyTop + 0.025, 0), SIMD3(0, 1, 0))
        var crownRing: [Int32] = []
        for i in 0..<count {
            let a = topOuter[i]
            crownRing.append(outerMesh.addVertex(SIMD3(a.p.x, bodyTop, a.p.y), simd_normalize(SIMD3(a.n.x * 0.25, 1, a.n.y * 0.25))))
        }
        for i in 0..<count {
            outerMesh.indices.append(contentsOf: [crownCenter, crownRing[(i + 1) % count], crownRing[i]])
        }

        // Inner walls (inset by wall thickness), from just under the crown down to the mouth.
        let innerTopY = bodyTop - wall
        let tIn = (bodyTop - innerTopY) / (bodyTop - bodyBottom)
        let inTopW = topHalfW + (botHalfW - topHalfW) * tIn - wall
        let inTopD = topHalfD + (botHalfD - topHalfD) * tIn - wall
        let topInner = ring(halfW: inTopW, halfD: inTopD, radius: cornerR * 0.8)
        let botInner = ring(halfW: botHalfW - wall, halfD: botHalfD - wall, radius: cornerR * 1.4)
        var itIdx: [Int32] = []
        var ibIdx: [Int32] = []
        for i in 0..<count {
            let a = topInner[i], b = botInner[i]
            itIdx.append(innerMesh.addVertex(SIMD3(a.p.x, innerTopY, a.p.y), wallNormal(a.n, outward: false)))
            ibIdx.append(innerMesh.addVertex(SIMD3(b.p.x, bodyBottom, b.p.y), wallNormal(b.n, outward: false)))
        }
        for i in 0..<count {
            innerMesh.quad(itIdx[i], itIdx[(i + 1) % count], ibIdx[(i + 1) % count], ibIdx[i])
        }
        // Inner ceiling
        let ceilCenter = innerMesh.addVertex(SIMD3(0, innerTopY, 0), SIMD3(0, -1, 0))
        var ceilRing: [Int32] = []
        for i in 0..<count {
            let a = topInner[i]
            ceilRing.append(innerMesh.addVertex(SIMD3(a.p.x, innerTopY, a.p.y), SIMD3(0, -1, 0)))
        }
        for i in 0..<count {
            innerMesh.indices.append(contentsOf: [ceilCenter, ceilRing[i], ceilRing[(i + 1) % count]])
        }

        // Rolled mouth rim: a rounded bead joining outer bottom edge to inner bottom edge.
        let beadR = wall * 0.62
        let steps = 6
        var prevRing: [Int32] = []
        for s in 0...steps {
            let a = Float(s) / Float(steps) * .pi // 0 = outer edge, pi = inner edge
            var thisRing: [Int32] = []
            for i in 0..<count {
                let o = botOuter[i].p
                let nrm = botOuter[i].n
                let mid = o - nrm * (wall / 2)
                let radial = nrm * (cos(a) * wall / 2 + (s == 0 ? 0 : 0))
                let p = SIMD3<Float>(mid.x + radial.x, bodyBottom - sin(a) * beadR * 1.6, mid.y + radial.y)
                let n = simd_normalize(SIMD3<Float>(nrm.x * cos(a), -sin(a), nrm.y * cos(a)))
                thisRing.append(rimMesh.addVertex(p, n))
            }
            if s > 0 {
                for i in 0..<count {
                    rimMesh.quad(prevRing[i], thisRing[i], thisRing[(i + 1) % count], prevRing[(i + 1) % count])
                }
            }
            prevRing = thisRing
        }

        return combinedGeometry([
            outerMesh.geometry(materials: [outer]),
            innerMesh.geometry(materials: [inner]),
            rimMesh.geometry(materials: [rim])
        ])
    }

    static func combinedGeometry(_ parts: [SCNGeometry]) -> SCNGeometry {
        // Merge while keeping separate material elements.
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var elements: [SCNGeometryElement] = []
        var materials: [SCNMaterial] = []
        for part in parts {
            let offset = Int32(vertices.count)
            if let src = part.sources(for: .vertex).first {
                vertices.append(contentsOf: readVectors(src))
            }
            if let src = part.sources(for: .normal).first {
                normals.append(contentsOf: readVectors(src))
            }
            for e in part.elements {
                var idx: [Int32] = []
                e.data.withUnsafeBytes { raw in
                    let buf = raw.bindMemory(to: Int32.self)
                    idx = Array(buf)
                }
                elements.append(SCNGeometryElement(indices: idx.map { $0 + offset }, primitiveType: .triangles))
            }
            materials.append(contentsOf: part.materials)
        }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)], elements: elements)
        g.materials = materials
        return g
    }

    static func readVectors(_ src: SCNGeometrySource) -> [SCNVector3] {
        var out: [SCNVector3] = []
        let stride = src.dataStride
        let offset = src.dataOffset
        src.data.withUnsafeBytes { raw in
            for i in 0..<src.vectorCount {
                let base = offset + i * stride
                let x = raw.loadUnaligned(fromByteOffset: base, as: Float.self)
                let y = raw.loadUnaligned(fromByteOffset: base + 4, as: Float.self)
                let z = raw.loadUnaligned(fromByteOffset: base + 8, as: Float.self)
                out.append(SCNVector3(x, y, z))
            }
        }
        return out
    }

    /// Raised folded seam on the right side of the body.
    static func seamNode(material: SCNMaterial) -> SCNNode {
        let node = SCNNode()
        let top = SIMD3<Float>(topHalfW, bodyTop + 0.0, 0)
        let bot = SIMD3<Float>(botHalfW, bodyBottom, 0)
        let dir = bot - top
        let len = simd_length(dir)
        let strip = SCNBox(width: 0.07, height: CGFloat(len), length: 0.012, chamferRadius: 0.005)
        strip.materials = [material]
        let n = SCNNode(geometry: strip)
        n.position = SCNVector3((top + bot) / 2 + SIMD3<Float>(0.004, 0, 0))
        n.eulerAngles.z = atan2(dir.x, -dir.y) * -1
        node.addChildNode(n)
        return node
    }

    /// Steel strap handle: a flat loop above the crown.
    static func handleNode(material: SCNMaterial) -> SCNNode {
        let path = UIBezierPath()
        // Loop profile in XY, centered, from crown up to the grip.
        let w: CGFloat = 0.085
        path.move(to: CGPoint(x: -0.17 - w / 2, y: -0.98))
        path.addLine(to: CGPoint(x: -0.17 - w / 2, y: -0.30))
        path.addCurve(to: CGPoint(x: 0, y: -0.02), controlPoint1: CGPoint(x: -0.17 - w / 2, y: -0.08), controlPoint2: CGPoint(x: -0.12, y: -0.02))
        path.addCurve(to: CGPoint(x: 0.17 + w / 2, y: -0.30), controlPoint1: CGPoint(x: 0.12, y: -0.02), controlPoint2: CGPoint(x: 0.17 + w / 2, y: -0.08))
        path.addLine(to: CGPoint(x: 0.17 + w / 2, y: -0.98))
        path.addLine(to: CGPoint(x: 0.17 - w / 2, y: -0.98))
        path.addLine(to: CGPoint(x: 0.17 - w / 2, y: -0.32))
        path.addCurve(to: CGPoint(x: 0, y: -0.02 - w), controlPoint1: CGPoint(x: 0.17 - w / 2, y: -0.15), controlPoint2: CGPoint(x: 0.10, y: -0.02 - w))
        path.addCurve(to: CGPoint(x: -0.17 + w / 2, y: -0.32), controlPoint1: CGPoint(x: -0.10, y: -0.02 - w), controlPoint2: CGPoint(x: -0.17 + w / 2, y: -0.15))
        path.addLine(to: CGPoint(x: -0.17 + w / 2, y: -0.98))
        path.close()
        path.flatness = 0.01
        let shape = SCNShape(path: path, extrusionDepth: 0.07)
        shape.chamferRadius = 0.012
        shape.materials = [material]
        let node = SCNNode(geometry: shape)
        return node
    }

    /// Crown band across the top of the bell, under the handle.
    static func strapGeometry() -> SCNGeometry {
        let band = SCNBox(width: 0.50, height: 0.05, length: CGFloat(topHalfD * 2 + 0.05), chamferRadius: 0.015)
        return band
    }


    /// Straight wooden grip, like the wood handles on Mississippi State cowbells:
    /// satin-finished hardwood with visible grain and rounded ends, seated in a
    /// steel socket bolted to the crown.
    static func woodHandleNode(steel: SCNMaterial, brightSteel: SCNMaterial) -> SCNNode {
        let root = SCNNode()

        let wood = SCNMaterial()
        wood.lightingModel = .physicallyBased
        wood.diffuse.contents = woodGrainTexture()
        wood.metalness.contents = 0.0
        wood.roughness.contents = 0.42
        wood.clearCoat.contents = 0.35
        wood.clearCoatRoughness.contents = 0.3

        // Socket: steel cup on the crown that the grip sits in.
        let socket = SCNCylinder(radius: 0.15, height: 0.16)
        socket.radialSegmentCount = 40
        socket.materials = [steel]
        let socketNode = SCNNode(geometry: socket)
        socketNode.position = SCNVector3(0, bodyTop + 0.10, 0)
        root.addChildNode(socketNode)

        let socketLip = SCNTorus(ringRadius: 0.147, pipeRadius: 0.016)
        socketLip.ringSegmentCount = 40
        socketLip.materials = [brightSteel]
        let lipNode = SCNNode(geometry: socketLip)
        lipNode.position = SCNVector3(0, bodyTop + 0.18, 0)
        root.addChildNode(lipNode)

        // Grip profile (radius, y), bottom to top: straight shaft, rounded top.
        let base = bodyTop + 0.14
        let top: Float = -0.02
        var profile: [(Float, Float)] = [(0.0, base), (0.112, base), (0.120, base + 0.06)]
        let shaftTop = top - 0.11
        profile.append((0.130, (base + shaftTop) / 2))
        profile.append((0.126, shaftTop))
        let rr: Float = 0.126
        for i in 1...8 {
            let a = Float(i) / 8 * (.pi / 2)
            profile.append((rr * cos(a) * 0.98, shaftTop + 0.11 * sin(a)))
        }
        let grip = SCNNode(geometry: lathe(profile: profile, segments: 48))
        grip.geometry?.materials = [wood]
        root.addChildNode(grip)
        return root
    }

    /// Surface of revolution around Y. Profile points are (radius, y), bottom to top.
    static func lathe(profile: [(Float, Float)], segments: Int) -> SCNGeometry {
        var mesh = MeshBuilder()
        var rings: [[Int32]] = []
        for (j, pt) in profile.enumerated() {
            var ringIdx: [Int32] = []
            // Profile normal in (r, y): perpendicular to the local tangent.
            let prev = profile[max(j - 1, 0)]
            let next = profile[min(j + 1, profile.count - 1)]
            let tr = next.0 - prev.0
            let ty = next.1 - prev.1
            var nr = ty
            var ny = -tr
            let len = max(sqrt(nr * nr + ny * ny), 1e-5)
            nr /= len; ny /= len
            if nr < 0 { nr = -nr; ny = -ny }
            for i in 0...segments {
                let a = Float(i) / Float(segments) * 2 * .pi
                let p = SIMD3<Float>(pt.0 * cos(a), pt.1, pt.0 * sin(a))
                let n = simd_normalize(SIMD3<Float>(nr * cos(a), ny, nr * sin(a)) + SIMD3<Float>(0, 0.0001, 0))
                let u = CGFloat(i) / CGFloat(segments)
                let v = CGFloat(j) / CGFloat(profile.count - 1)
                ringIdx.append(mesh.addVertex(p, n, CGPoint(x: u, y: v)))
            }
            rings.append(ringIdx)
        }
        for j in 0..<(rings.count - 1) {
            for i in 0..<segments {
                mesh.quad(rings[j][i], rings[j][i + 1], rings[j + 1][i + 1], rings[j + 1][i])
            }
        }
        let g = mesh.geometry(materials: [])
        return g
    }

    /// Procedural hardwood grain: warm honey-brown base with long wavy streaks.
    static func woodGrainTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.74, green: 0.52, blue: 0.31, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            var seed: UInt64 = 0x5EED_1234
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
            }
            for _ in 0..<150 {
                let x0 = rnd() * size.width
                let shade = rnd()
                let dark = shade < 0.7
                let alpha = 0.14 + rnd() * 0.34
                let color = dark
                    ? UIColor(red: 0.42, green: 0.25, blue: 0.12, alpha: alpha)
                    : UIColor(red: 0.90, green: 0.72, blue: 0.48, alpha: alpha)
                cg.setStrokeColor(color.cgColor)
                cg.setLineWidth(0.8 + rnd() * 3.0)
                let amp = 2 + rnd() * 7
                let freq = 0.006 + rnd() * 0.012
                let phase = rnd() * 6.28
                cg.beginPath()
                var y: CGFloat = -10
                cg.move(to: CGPoint(x: x0, y: y))
                while y <= size.height + 10 {
                    let x = x0 + sin(y * freq + phase) * amp + sin(y * freq * 2.7 + phase * 1.3) * amp * 0.3
                    cg.addLine(to: CGPoint(x: x, y: y))
                    y += 6
                }
                cg.strokePath()
            }
            // A few darker growth-ring bands.
            for _ in 0..<7 {
                let x0 = rnd() * size.width
                cg.setStrokeColor(UIColor(red: 0.38, green: 0.21, blue: 0.10, alpha: 0.22).cgColor)
                cg.setLineWidth(3 + rnd() * 4)
                cg.beginPath()
                cg.move(to: CGPoint(x: x0, y: 0))
                var y: CGFloat = 0
                while y <= size.height {
                    cg.addLine(to: CGPoint(x: x0 + sin(y * 0.008 + x0) * 6, y: y))
                    y += 8
                }
                cg.strokePath()
            }
        }
    }

    // MARK: Textures

    static func whiteStateLogo() -> UIImage? {
        guard let logo = UIImage(named: "StateScriptLogo") else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: logo.size, format: format)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: logo.size)
            logo.draw(in: rect)
            // Keep the official shape and alpha, recolor it white so it reads on maroon.
            ctx.cgContext.setBlendMode(.sourceIn)
            ctx.cgContext.setFillColor(UIColor(white: 0.97, alpha: 1).cgColor)
            ctx.cgContext.fill(rect)
        }
    }

    static func shadowTexture() -> UIImage {
        let size = CGSize(width: 256, height: 128)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.clear(CGRect(origin: .zero, size: size))
            let colors = [
                UIColor(white: 0, alpha: 0.42).cgColor,
                UIColor(white: 0, alpha: 0.22).cgColor,
                UIColor(white: 0, alpha: 0.0).cgColor
            ] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1]) else { return }
            cg.translateBy(x: size.width / 2, y: size.height / 2)
            cg.scaleBy(x: 1, y: size.height / size.width)
            cg.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: size.width / 2, options: [])
        }
    }

    /// Simple studio environment: bright ceiling, soft horizon band and darker floor,
    /// with two softbox highlights so the steel shows believable reflections.
    static func studioEnvironment() -> UIImage {
        let size = CGSize(width: 512, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(white: 0.98, alpha: 1).cgColor,
                UIColor(white: 0.80, alpha: 1).cgColor,
                UIColor(white: 0.42, alpha: 1).cgColor,
                UIColor(white: 0.22, alpha: 1).cgColor
            ] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.42, 0.55, 1]) {
                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            cg.setFillColor(UIColor(white: 1, alpha: 0.95).cgColor)
            cg.fillEllipse(in: CGRect(x: 60, y: 20, width: 120, height: 50))
            cg.fillEllipse(in: CGRect(x: 330, y: 30, width: 70, height: 36))
            cg.setFillColor(UIColor(red: 0.55, green: 0.12, blue: 0.2, alpha: 0.25).cgColor)
            cg.fillEllipse(in: CGRect(x: 220, y: 150, width: 160, height: 60))
        }
    }

    // MARK: Animation

    static func animateRing(in scene: SCNScene?, reduceMotion: Bool) {
        guard let bell = scene?.rootNode.childNode(withName: bellName, recursively: true) else { return }
        let pivot = bell.childNode(withName: swingName, recursively: true) ?? bell
        pivot.removeAction(forKey: "ring")
        let clapper = bell.childNode(withName: "clapperPivot", recursively: true)
        clapper?.removeAction(forKey: "clap")

        if reduceMotion {
            // Gentle nudge instead of a full swing.
            let a = SCNAction.rotateTo(x: 0, y: 0, z: 0.05, duration: 0.12, usesShortestUnitArc: true)
            let b = SCNAction.rotateTo(x: 0, y: 0, z: 0, duration: 0.25, usesShortestUnitArc: true)
            a.timingMode = .easeInEaseOut
            b.timingMode = .easeInEaseOut
            pivot.runAction(.sequence([a, b]), forKey: "ring")
            return
        }

        // Damped pendulum swing about the grip, side to side.
        let amplitudes: [Float] = [0.24, -0.19, 0.13, -0.08, 0.045, -0.02, 0]
        let durations: [TimeInterval] = [0.11, 0.20, 0.19, 0.18, 0.17, 0.16, 0.15]
        var actions: [SCNAction] = []
        for (i, amp) in amplitudes.enumerated() {
            let a = SCNAction.rotateTo(x: 0, y: 0, z: CGFloat(amp), duration: durations[i], usesShortestUnitArc: true)
            a.timingMode = .easeInEaseOut
            actions.append(a)
        }
        pivot.runAction(.sequence(actions), forKey: "ring")

        if let clapper {
            // The clapper lags the body and strikes the inside walls.
            let cAmps: [Float] = [-0.34, 0.30, -0.22, 0.14, -0.08, 0.03, 0]
            var cActions: [SCNAction] = []
            for (i, amp) in cAmps.enumerated() {
                let a = SCNAction.rotateTo(x: 0, y: 0, z: CGFloat(amp), duration: durations[i], usesShortestUnitArc: true)
                a.timingMode = .easeInEaseOut
                cActions.append(a)
            }
            clapper.runAction(.sequence(cActions), forKey: "clap")
        }
    }
}

// MARK: - Loud audio

@MainActor
final class CowbellAudio {
    static let shared = CowbellAudio()

    private var players: [AVAudioPlayer] = []
    private var nextSlot = 0
    private let poolSize = 4

    private init() {}

    func prepare() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            try session.overrideOutputAudioPort(.speaker)
        } catch {}

        guard players.isEmpty else { return }
        guard let url = Bundle.main.url(forResource: "cowbell", withExtension: "wav")
                ?? Bundle.main.url(forResource: "cowbell", withExtension: "wav", subdirectory: "Resources") else {
            if let data = Self.synthesizeCowbellData() {
                for _ in 0..<poolSize {
                    if let player = try? AVAudioPlayer(data: data) {
                        player.prepareToPlay()
                        player.volume = 1.0
                        players.append(player)
                    }
                }
            }
            return
        }

        for _ in 0..<poolSize {
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                player.volume = 1.0
                players.append(player)
            }
        }
    }

    func playLoud() {
        if players.isEmpty { prepare() }
        guard !players.isEmpty else { return }
        let player = players[nextSlot % players.count]
        nextSlot += 1
        player.volume = 1.0
        player.currentTime = 0
        player.play()

        if players.count > 1 {
            let layer = players[nextSlot % players.count]
            if !layer.isPlaying {
                layer.volume = 0.85
                layer.currentTime = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                    layer.play()
                }
            }
        }
    }

    private static func synthesizeCowbellData() -> Data? {
        let sr = 44100
        let n = Int(Double(sr) * 1.0)
        var samples = [Float](repeating: 0, count: n)
        let partials: [(Float, Float, Float)] = [
            (780, 1.0, 9), (1085, 0.85, 8), (1450, 0.5, 12), (2100, 0.25, 16)
        ]
        for i in 0..<n {
            let t = Float(i) / Float(sr)
            var s: Float = exp(-t * 100) * (t < 0.003 ? 0.8 : 0)
            for (f, a, d) in partials {
                s += a * sin(2 * .pi * f * t) * exp(-t * d)
            }
            samples[i] = tanh(s * 1.5)
        }
        let peak = samples.map { abs($0) }.max() ?? 1
        var data = Data()
        func appendU32(_ v: UInt32) {
            var le = v.littleEndian
            data.append(Data(bytes: &le, count: 4))
        }
        func appendU16(_ v: UInt16) {
            var le = v.littleEndian
            data.append(Data(bytes: &le, count: 2))
        }
        let dataSize = UInt32(n * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        appendU32(36 + dataSize)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendU32(16)
        appendU16(1)
        appendU16(1)
        appendU32(UInt32(sr))
        appendU32(UInt32(sr * 2))
        appendU16(2)
        appendU16(16)
        data.append(contentsOf: Array("data".utf8))
        appendU32(dataSize)
        for s in samples {
            var v = Int16((s / peak) * 32767).littleEndian
            data.append(Data(bytes: &v, count: 2))
        }
        return data
    }
}

// MARK: - Shake detection

struct ShakeDetectorView: UIViewControllerRepresentable {
    var onShake: () -> Void

    func makeUIViewController(context: Context) -> ShakeViewController {
        let vc = ShakeViewController()
        vc.onShake = onShake
        return vc
    }

    func updateUIViewController(_ uiViewController: ShakeViewController, context: Context) {
        uiViewController.onShake = onShake
    }
}

final class ShakeViewController: UIViewController {
    var onShake: (() -> Void)?

    override var canBecomeFirstResponder: Bool { true }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        resignFirstResponder()
    }

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        guard motion == .motionShake else { return }
        onShake?()
    }
}
