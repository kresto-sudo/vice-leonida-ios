import SceneKit
import UIKit

/// Constructs the open-world Leonida Bay city (Ocean Drive Art Deco hotels,
/// Vice Beach & wooden pier, Metal-shaded animated ocean, Downtown skyscrapers,
/// Palm Plaza, Sunset Strip Pay 'n' Spray, Marina docks, palms, ramps, props).
final class WorldBuilder {

    struct BuiltWorld {
        let colliders: [BuildingCollider]
        let ramps: [StuntRamp]
        let props: [DestructibleProp]
        let stashes: [CashStash]
        let facadeMaterials: [SCNMaterial]
        let neonMaterials: [SCNMaterial]
        let oceanNode: SCNNode
    }

    static func build(into root: SCNNode) -> BuiltWorld {
        var rng = SeededRNG()
        let tex = ProceduralTextures.shared
        var colliders: [BuildingCollider] = []
        var ramps: [StuntRamp] = []
        var props: [DestructibleProp] = []
        var stashes: [CashStash] = []
        var facadeMats: [SCNMaterial] = []
        var neonMats: [SCNMaterial] = []

        let staticContainer = SCNNode()
        root.addChildNode(staticContainer)

        // 1. Base City Ground, Sandy Vice Beach & Boardwalk
        let walkMat = SCNMaterial()
        walkMat.lightingModel = .physicallyBased
        walkMat.diffuse.contents = tex.sidewalkDiffuse
        walkMat.diffuse.wrapS = .repeat; walkMat.diffuse.wrapT = .repeat
        walkMat.diffuse.contentsTransform = SCNMatrix4MakeScale(28, 36, 1)
        walkMat.roughness.contents = 0.85

        let groundBox = SCNBox(width: 440, height: 0.5, length: 560, chamferRadius: 0)
        groundBox.materials = [walkMat]
        let groundNode = SCNNode(geometry: groundBox)
        groundNode.position = SCNVector3(-55, -0.25, -5)
        staticContainer.addChildNode(groundNode)

        let sandMat = SCNMaterial()
        sandMat.lightingModel = .physicallyBased
        sandMat.diffuse.contents = tex.sandDiffuse
        sandMat.diffuse.wrapS = .repeat; sandMat.diffuse.wrapT = .repeat
        sandMat.diffuse.contentsTransform = SCNMatrix4MakeScale(4, 34, 1)
        sandMat.roughness.contents = 0.92

        let beachBox = SCNBox(width: 62, height: 0.5, length: 620, chamferRadius: 0)
        beachBox.materials = [sandMat]
        let beachNode = SCNNode(geometry: beachBox)
        beachNode.position = SCNVector3(142, -0.22, -5)
        staticContainer.addChildNode(beachNode)

        // Ocean Drive Boardwalk & Low Art Deco Seawall
        let boardMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.82, green: 0.74, blue: 0.64, alpha: 1), roughness: 0.78)
        let board = SCNNode(geometry: SCNBox(width: 13, height: 0.28, length: 520, chamferRadius: 0))
        board.geometry?.materials = [boardMat]
        board.position = SCNVector3(107.5, 0.14, -5)
        staticContainer.addChildNode(board)

        let wallMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.88, green: 0.82, blue: 0.76, alpha: 1), roughness: 0.7)
        let seawall = SCNNode(geometry: SCNBox(width: 0.7, height: 0.85, length: 520, chamferRadius: 0))
        seawall.geometry?.materials = [wallMat]
        seawall.position = SCNVector3(114.2, 0.55, -5)
        staticContainer.addChildNode(seawall)

        // Wooden Vice Beach Pier extending over the ocean at Z = -10
        let woodMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.54, green: 0.38, blue: 0.24, alpha: 1), roughness: 0.82)
        let pierDeck = SCNNode(geometry: SCNBox(width: 84, height: 0.35, length: 11, chamferRadius: 0))
        pierDeck.geometry?.materials = [woodMat]
        pierDeck.position = SCNVector3(190, 1.0, -10)
        staticContainer.addChildNode(pierDeck)

        let lampGlow = MeshFactory.pbrMaterial(color: UIColor(red: 1, green: 0.86, blue: 0.52, alpha: 1), emission: UIColor(red: 1, green: 0.82, blue: 0.48, alpha: 1), emissionIntensity: 1.8)
        neonMats.append(lampGlow)
        let darkMetal = MeshFactory.pbrMaterial(color: UIColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 1), roughness: 0.45, metalness: 0.6)

        for px in stride(from: Float(154), through: 228, by: 14) {
            for pz: Float in [-14.8, -5.2] {
                let piling = SCNNode(geometry: SCNCylinder(radius: 0.34, height: 3.6))
                piling.geometry?.materials = [woodMat]
                piling.position = SCNVector3(px, -0.6, pz)
                staticContainer.addChildNode(piling)

                let post = SCNNode(geometry: SCNCylinder(radius: 0.09, height: 2.9))
                post.geometry?.materials = [darkMetal]
                post.position = SCNVector3(px, 2.55, pz)
                staticContainer.addChildNode(post)

                let bulb = SCNNode(geometry: SCNBox(width: 0.42, height: 0.42, length: 0.42, chamferRadius: 0.06))
                bulb.geometry?.materials = [lampGlow]
                bulb.position = SCNVector3(px, 4.1, pz)
                staticContainer.addChildNode(bulb)
            }
        }
        // Pier Pavilion
        let pav = SCNNode(geometry: SCNBox(width: 8, height: 3.6, length: 12, chamferRadius: 0.1))
        pav.geometry?.materials = [wallMat]
        pav.position = SCNVector3(231, 2.8, -10)
        pav.castsShadow = true
        staticContainer.addChildNode(pav)

        // 2. Road Grid with Wet Puddle Roughness Map
        func addRoad(x: Float, z: Float, len: Float, horizontal: Bool) {
            let m = SCNMaterial()
            m.lightingModel = .physicallyBased
            m.diffuse.contents = tex.roadDiffuse
            m.roughness.contents = tex.roadRoughness
            m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
            m.roughness.wrapS = .repeat; m.roughness.wrapT = .repeat
            let rep = len / 22.0
            m.diffuse.contentsTransform = SCNMatrix4MakeScale(1, rep, 1)
            m.roughness.contentsTransform = SCNMatrix4MakeScale(1, rep, 1)

            let plane = SCNPlane(width: CGFloat(WorldConfig.roadWidth), height: CGFloat(len))
            plane.materials = [m]
            let n = SCNNode(geometry: plane)
            n.eulerAngles.x = -.pi * 0.5
            if horizontal { n.eulerAngles.y = .pi * 0.5 }
            n.position = SCNVector3(x, 0.04, z)
            staticContainer.addChildNode(n)
        }
        for rx in WorldConfig.roadX { addRoad(x: rx, z: -10, len: 470, horizontal: false) }
        for rz in WorldConfig.roadZ { addRoad(x: -60, z: rz, len: 340, horizontal: true) }

        let interMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.16, green: 0.17, blue: 0.21, alpha: 1), roughness: 0.65)
        for rx in WorldConfig.roadX {
            for rz in WorldConfig.roadZ {
                let pad = SCNNode(geometry: SCNBox(width: CGFloat(WorldConfig.roadWidth - 0.6), height: 0.05, length: CGFloat(WorldConfig.roadWidth - 0.6), chamferRadius: 0))
                pad.geometry?.materials = [interMat]
                pad.position = SCNVector3(rx, 0.03, rz)
                staticContainer.addChildNode(pad)
            }
        }

        // 3. Animated Metal Tropical Ocean
        let oceanPlane = SCNPlane(width: 520, height: 1080)
        oceanPlane.widthSegmentCount = 40
        oceanPlane.heightSegmentCount = 60
        let oceanMat = SCNMaterial()
        oceanMat.lightingModel = .physicallyBased
        oceanMat.diffuse.contents = UIColor(red: 0.04, green: 0.44, blue: 0.56, alpha: 1)
        oceanMat.roughness.contents = 0.10
        oceanMat.metalness.contents = 0.12
        oceanMat.isDoubleSided = true
        oceanMat.shaderModifiers = [
            .geometry: MetalShaders.oceanGeometryModifier,
            .surface: MetalShaders.oceanSurfaceModifier
        ]
        oceanPlane.materials = [oceanMat]
        let oceanNode = SCNNode(geometry: oceanPlane)
        oceanNode.eulerAngles.x = -.pi * 0.5
        oceanNode.position = SCNVector3(412, -0.40, 0)
        root.addChildNode(oceanNode)

        // 4. Palm Tree Helper
        let trunkMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.46, green: 0.34, blue: 0.22, alpha: 1), roughness: 0.88)
        let frondMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.14, green: 0.58, blue: 0.22, alpha: 1), roughness: 0.72)
        frondMat.isDoubleSided = true

        func addPalm(x: Float, z: Float, scale: Float = 1.0) {
            let h = 9.2 * scale
            let trunk = SCNNode(geometry: SCNCylinder(radius: CGFloat(0.24 * scale), height: CGFloat(h)))
            trunk.geometry?.materials = [trunkMat]
            trunk.position = SCNVector3(x, h * 0.5, z)
            trunk.eulerAngles = SCNVector3(rng.range(-0.08, 0.08), 0, rng.range(-0.08, 0.08))
            trunk.castsShadow = true
            staticContainer.addChildNode(trunk)

            let crown = SCNNode()
            crown.position = SCNVector3(0, h * 0.49, 0)
            for f in 0..<7 {
                let ang = Float(f) / 7.0 * .pi * 2
                let frond = SCNNode(geometry: SCNBox(width: CGFloat(0.95 * scale), height: 0.08, length: CGFloat(3.8 * scale), chamferRadius: 0.02))
                frond.geometry?.materials = [frondMat]
                frond.position = SCNVector3(sin(ang) * 1.9 * scale, -0.18 * scale, cos(ang) * 1.9 * scale)
                frond.eulerAngles = SCNVector3(0.32, ang, 0)
                frond.castsShadow = true
                crown.addChildNode(frond)
            }
            trunk.addChildNode(crown)
        }

        // 5. Building Helper
        let pastelPalette: [UIColor] = [
            UIColor(red: 0.98, green: 0.78, blue: 0.72, alpha: 1),
            UIColor(red: 0.72, green: 0.94, blue: 0.92, alpha: 1),
            UIColor(red: 0.99, green: 0.90, blue: 0.72, alpha: 1),
            UIColor(red: 0.95, green: 0.82, blue: 0.86, alpha: 1),
            UIColor(red: 0.82, green: 0.88, blue: 0.96, alpha: 1)
        ]
        let glassPalette: [UIColor] = [
            UIColor(red: 0.44, green: 0.62, blue: 0.78, alpha: 1),
            UIColor(red: 0.52, green: 0.68, blue: 0.76, alpha: 1),
            UIColor(red: 0.64, green: 0.70, blue: 0.78, alpha: 1)
        ]
        let neonPalette: [UIColor] = [
            UIColor(red: 1.0, green: 0.34, blue: 0.48, alpha: 1),
            UIColor(red: 0.12, green: 0.92, blue: 0.96, alpha: 1),
            UIColor(red: 1.0, green: 0.72, blue: 0.18, alpha: 1),
            UIColor(red: 1.0, green: 0.46, blue: 0.20, alpha: 1)
        ]

        func addBuilding(cx: Float, cz: Float, w: Float, d: Float, h: Float, tint: UIColor, neon: UIColor?, isSkyscraper: Bool) {
            let fMat = SCNMaterial()
            fMat.name = "facade"
            fMat.lightingModel = .physicallyBased
            fMat.diffuse.contents = tex.facadeDiffuse
            fMat.multiply.contents = tint
            fMat.emission.contents = tex.facadeEmission
            fMat.emission.intensity = 0.65
            fMat.roughness.contents = isSkyscraper ? 0.26 : 0.55
            fMat.metalness.contents = isSkyscraper ? 0.35 : 0.08
            let rx = max(1, w / 14.0), ry = max(1, h / 14.0)
            fMat.diffuse.wrapS = .repeat; fMat.diffuse.wrapT = .repeat
            fMat.emission.wrapS = .repeat; fMat.emission.wrapT = .repeat
            fMat.diffuse.contentsTransform = SCNMatrix4MakeScale(rx, ry, 1)
            fMat.emission.contentsTransform = SCNMatrix4MakeScale(rx, ry, 1)
            facadeMats.append(fMat)

            let roofMat = MeshFactory.pbrMaterial(color: tint, roughness: 0.65)
            let box = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(d), chamferRadius: 0.08)
            box.materials = [fMat, fMat, fMat, fMat, roofMat, roofMat]
            let node = SCNNode(geometry: box)
            node.position = SCNVector3(cx, h * 0.5, cz)
            node.castsShadow = true
            staticContainer.addChildNode(node)

            if h > 20 {
                let cw = w * 0.56, cd = d * 0.56, ch = isSkyscraper ? rng.range(5, 10) : rng.range(2.5, 4.5)
                let crown = SCNNode(geometry: SCNBox(width: CGFloat(cw), height: CGFloat(ch), length: CGFloat(cd), chamferRadius: 0.05))
                crown.geometry?.materials = [roofMat]
                crown.position = SCNVector3(cx, h + ch * 0.5, cz)
                crown.castsShadow = true
                staticContainer.addChildNode(crown)
            }

            if let nc = neon {
                let nm = MeshFactory.pbrMaterial(color: nc, emission: nc, emissionIntensity: 2.0)
                nm.name = "neon"
                neonMats.append(nm)
                let ny = min(h - 0.8, isSkyscraper ? h - 1.0 : 5.2)
                let strip = SCNNode(geometry: SCNBox(width: CGFloat(w + 0.35), height: 0.44, length: CGFloat(d + 0.35), chamferRadius: 0.04))
                strip.geometry?.materials = [nm]
                strip.position = SCNVector3(cx, ny, cz)
                staticContainer.addChildNode(strip)
            }

            colliders.append(BuildingCollider(minX: cx - w * 0.5, maxX: cx + w * 0.5, minZ: cz - d * 0.5, maxZ: cz + d * 0.5, height: h, isGarage: false))
        }

        // 6. Populate All City Blocks
        for ix in 0..<(WorldConfig.roadX.count - 1) {
            let bx0 = WorldConfig.roadX[ix] + WorldConfig.roadWidth * 0.5 + 4
            let bx1 = WorldConfig.roadX[ix + 1] - WorldConfig.roadWidth * 0.5 - 4
            let bcx = (bx0 + bx1) * 0.5
            let bw = bx1 - bx0

            for iz in 0..<(WorldConfig.roadZ.count - 1) {
                let bz0 = WorldConfig.roadZ[iz] + WorldConfig.roadWidth * 0.5 + 4
                let bz1 = WorldConfig.roadZ[iz + 1] - WorldConfig.roadWidth * 0.5 - 4
                let bcz = (bz0 + bz1) * 0.5
                let bd = bz1 - bz0

                // Special Block A: Pay 'n' Spray Garage (-160, 40)
                if ix == 0 && iz == 2 {
                    let gWallMat = MeshFactory.pbrMaterial(color: UIColor(white: 0.84, alpha: 1), roughness: 0.55)
                    for sx: Float in [-8, 8] {
                        let wNode = SCNNode(geometry: SCNBox(width: 3.5, height: 7.2, length: 20, chamferRadius: 0.05))
                        wNode.geometry?.materials = [gWallMat]
                        wNode.position = SCNVector3(bcx + sx, 3.6, bcz)
                        wNode.castsShadow = true
                        staticContainer.addChildNode(wNode)
                        colliders.append(BuildingCollider(minX: bcx + sx - 1.8, maxX: bcx + sx + 1.8, minZ: bcz - 10, maxZ: bcz + 10, height: 8, isGarage: true))
                    }
                    let roof = SCNNode(geometry: SCNBox(width: 20, height: 1.4, length: 21, chamferRadius: 0.05))
                    roof.geometry?.materials = [darkMetal]
                    roof.position = SCNVector3(bcx, 7.6, bcz)
                    staticContainer.addChildNode(roof)

                    let emerald = MeshFactory.pbrMaterial(color: UIColor(red: 0.18, green: 0.96, blue: 0.54, alpha: 1), emission: UIColor(red: 0.18, green: 0.96, blue: 0.54, alpha: 1), emissionIntensity: 2.5)
                    neonMats.append(emerald)
                    for sz: Float in [-10.6, 10.6] {
                        let sign = SCNNode(geometry: SCNBox(width: 15, height: 1.25, length: 0.35, chamferRadius: 0.05))
                        sign.geometry?.materials = [emerald]
                        sign.position = SCNVector3(bcx, 8.6, bcz + sz)
                        staticContainer.addChildNode(sign)
                    }
                    addBuilding(cx: bcx + 22, cz: bcz - 18, w: 22, d: 24, h: 16, tint: pastelPalette[0], neon: neonPalette[0], isSkyscraper: false)
                    addPalm(x: bcx - 24, z: bcz - 24, scale: 1.05)
                    addPalm(x: bcx - 24, z: bcz + 24, scale: 1.0)
                    continue
                }

                // Special Block B: Downtown Palm Plaza (-60, -60)
                if ix == 1 && iz == 1 {
                    let parkMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.20, green: 0.52, blue: 0.26, alpha: 1), roughness: 0.9)
                    let turf = SCNNode(geometry: SCNBox(width: CGFloat(bw - 4), height: 0.16, length: CGFloat(bd - 4), chamferRadius: 0))
                    turf.geometry?.materials = [parkMat]
                    turf.position = SCNVector3(bcx, 0.12, bcz)
                    staticContainer.addChildNode(turf)

                    let basin = SCNNode(geometry: SCNCylinder(radius: 7.2, height: 1.1))
                    basin.geometry?.materials = [wallMat]
                    basin.position = SCNVector3(bcx, 0.7, bcz)
                    staticContainer.addChildNode(basin)

                    let pool = SCNNode(geometry: SCNCylinder(radius: 6.3, height: 0.5))
                    pool.geometry?.materials = [MeshFactory.pbrMaterial(color: UIColor(red: 0.14, green: 0.78, blue: 0.88, alpha: 1), roughness: 0.1, emission: UIColor(red: 0.10, green: 0.55, blue: 0.65, alpha: 1), emissionIntensity: 0.4)]
                    pool.position = SCNVector3(bcx, 1.1, bcz)
                    staticContainer.addChildNode(pool)
                    colliders.append(BuildingCollider(minX: bcx - 7.2, maxX: bcx + 7.2, minZ: bcz - 7.2, maxZ: bcz + 7.2, height: 3, isGarage: false))
                    for sx: Float in [-24, -14, 14, 24] {
                        for sz: Float in [-24, 24] { addPalm(x: bcx + sx, z: bcz + sz, scale: 1.1) }
                    }
                    continue
                }

                // Special Block C: Vice Marina Container Yard (iz == 3)
                if iz == 3 {
                    let cCols: [UIColor] = [
                        UIColor(red: 0.84, green: 0.26, blue: 0.22, alpha: 1),
                        UIColor(red: 0.18, green: 0.46, blue: 0.76, alpha: 1),
                        UIColor(red: 0.92, green: 0.64, blue: 0.16, alpha: 1),
                        UIColor(red: 0.18, green: 0.64, blue: 0.46, alpha: 1)
                    ]
                    addBuilding(cx: bcx - 16, cz: bcz, w: 28, d: 42, h: 12, tint: UIColor(white: 0.78, alpha: 1), neon: neonPalette[2], isSkyscraper: false)
                    for k in 0..<4 {
                        let cz = bcz - 20 + Float(k) * 13
                        let cNode = SCNNode(geometry: SCNBox(width: 15, height: 3.2, length: 4.2, chamferRadius: 0.04))
                        cNode.geometry?.materials = [MeshFactory.pbrMaterial(color: cCols[k % 4], roughness: 0.55, metalness: 0.35)]
                        cNode.position = SCNVector3(bcx + 16, 1.6, cz)
                        cNode.castsShadow = true
                        staticContainer.addChildNode(cNode)
                        colliders.append(BuildingCollider(minX: bcx + 8.5, maxX: bcx + 23.5, minZ: cz - 2.1, maxZ: cz + 2.1, height: 6.5, isGarage: false))
                    }
                    continue
                }

                // Standard 2x2 Architectural Plots
                let isOceanRow = (ix == 2)
                let isDowntown = (ix == 1 && (iz == 1 || iz == 2))
                for (ox, oz): (Float, Float) in [(-17, -17), (17, -17), (-17, 17), (17, 17)] {
                    let w = 26 * rng.range(0.80, 0.95)
                    let d = 26 * rng.range(0.80, 0.95)
                    let h: Float
                    let tint: UIColor
                    let neon: UIColor?
                    var sky = false
                    if isDowntown {
                        h = rng.range(30, 56); tint = rng.pick(glassPalette)
                        neon = rng.nextFloat() < 0.6 ? rng.pick(neonPalette) : nil; sky = true
                    } else if isOceanRow {
                        h = rng.range(12, 25); tint = rng.pick(pastelPalette); neon = rng.pick(neonPalette)
                    } else if iz == 0 {
                        h = rng.range(10, 22); tint = rng.pick(pastelPalette)
                        neon = rng.nextFloat() < 0.35 ? neonPalette[2] : nil
                    } else {
                        h = rng.range(15, 34); tint = rng.nextFloat() < 0.5 ? rng.pick(pastelPalette) : rng.pick(glassPalette)
                        neon = rng.nextFloat() < 0.72 ? rng.pick(neonPalette) : nil; sky = h > 28
                    }
                    addBuilding(cx: bcx + ox, cz: bcz + oz, w: w, d: d, h: h, tint: tint, neon: neon, isSkyscraper: sky)
                }
                addPalm(x: bcx - bw * 0.48, z: bcz - bd * 0.48, scale: 0.95)
                addPalm(x: bcx + bw * 0.48, z: bcz + bd * 0.48, scale: 1.05)
            }
        }

        // Ocean Drive Palm Boulevard & Lifeguard Towers
        for z in stride(from: Float(-220), through: 210, by: 24) {
            addPalm(x: 103, z: z, scale: rng.range(0.95, 1.25))
        }
        let aquaRoof = MeshFactory.pbrMaterial(color: UIColor(red: 0.14, green: 0.74, blue: 0.86, alpha: 1), roughness: 0.5)
        for lz: Float in [-130, 55, 155] {
            let hut = SCNNode(geometry: SCNBox(width: 3.6, height: 2.4, length: 3.6, chamferRadius: 0.05))
            hut.geometry?.materials = [wallMat]
            hut.position = SCNVector3(140, 2.2, lz)
            staticContainer.addChildNode(hut)
            let roof = SCNNode(geometry: SCNBox(width: 4.4, height: 0.38, length: 4.4, chamferRadius: 0.04))
            roof.geometry?.materials = [aquaRoof]
            roof.position = SCNVector3(140, 3.6, lz)
            staticContainer.addChildNode(roof)
            colliders.append(BuildingCollider(minX: 138, maxX: 142, minZ: lz - 2, maxZ: lz + 2, height: 4, isGarage: false))
        }

        // 7. 4 Glowing Cyan Stunt Jump Ramps
        let rampDefs: [StuntRamp] = [
            StuntRamp(x: 90, z: 42, width: 7.5, height: 3.4, length: 14, yaw: 0, name: "OCEAN DRIVE LAUNCH"),
            StuntRamp(x: -10, z: -60, width: 7.5, height: 3.8, length: 15, yaw: .pi, name: "DOWNTOWN SKY JUMP"),
            StuntRamp(x: 40, z: 190, width: 7.5, height: 3.6, length: 14, yaw: .pi * 0.5, name: "MARINA HARBOR LEAP"),
            StuntRamp(x: -110, z: 140, width: 7.5, height: 3.5, length: 14, yaw: 0, name: "SUNSET OVERDRIVE")
        ]
        let rampMat = MeshFactory.pbrMaterial(color: UIColor(red: 0.22, green: 0.26, blue: 0.34, alpha: 1), roughness: 0.6)
        let cyanGlow = MeshFactory.pbrMaterial(color: UIColor(red: 0.14, green: 0.96, blue: 1.0, alpha: 1), emission: UIColor(red: 0.14, green: 0.96, blue: 1.0, alpha: 1), emissionIntensity: 2.0)
        neonMats.append(cyanGlow)

        for rm in rampDefs {
            let slopeAngle = atan2(rm.height, rm.length)
            let hyp = hypot(rm.height, rm.length)
            let rNode = SCNNode()
            rNode.position = SCNVector3(rm.x, rm.height * 0.48, rm.z)
            rNode.eulerAngles.y = rm.yaw

            let deck = SCNNode(geometry: SCNBox(width: CGFloat(rm.width), height: 0.35, length: CGFloat(hyp), chamferRadius: 0.04))
            deck.geometry?.materials = [rampMat]
            deck.eulerAngles.x = -slopeAngle
            rNode.addChildNode(deck)

            for sx: Float in [-rm.width * 0.48, rm.width * 0.48] {
                let rail = SCNNode(geometry: SCNBox(width: 0.34, height: 0.42, length: CGFloat(hyp), chamferRadius: 0.04))
                rail.geometry?.materials = [cyanGlow]
                rail.position = SCNVector3(sx, 0.20, 0)
                rail.eulerAngles.x = -slopeAngle
                rNode.addChildNode(rail)
            }
            staticContainer.addChildNode(rNode)
            ramps.append(rm)
        }

        // Flatten static city geometry for minimal Metal draw calls & locked 60-120 FPS,
        // then re-collect live facade/neon material references so Time-of-Day updates them live.
        let flattened = staticContainer.flattenedClone()
        staticContainer.removeFromParentNode()
        root.addChildNode(flattened)

        facadeMats.removeAll()
        neonMats.removeAll()
        flattened.enumerateHierarchy { node, _ in
            guard let mats = node.geometry?.materials else { return }
            for m in mats {
                if m.name == "facade" { facadeMats.append(m) }
                else if m.name == "neon" { neonMats.append(m) }
            }
        }

        // 8. Destructible Dynamic Street Props (Hydrants & Beach Umbrellas)
        for rx in WorldConfig.roadX {
            for z in stride(from: Float(-170), through: 150, by: 60) {
                let px = rx + WorldConfig.roadWidth * 0.5 + 1.4
                let n = MeshFactory.makeHydrantNode()
                n.position = SCNVector3(px, 0.52, z + 15)
                root.addChildNode(n)
                props.append(DestructibleProp(node: n, type: "hydrant", x: px, y: 0.52, z: z + 15))
            }
        }
        let umbCols: [UIColor] = [
            UIColor(red: 1.0, green: 0.35, blue: 0.42, alpha: 1),
            UIColor(red: 0.16, green: 0.82, blue: 0.92, alpha: 1),
            UIColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 1)
        ]
        for z in stride(from: Float(-170), through: 150, by: 30) {
            let ux = 132 + rng.range(-7, 7)
            let n = MeshFactory.makeUmbrellaNode(color: rng.pick(umbCols))
            n.position = SCNVector3(ux, 1.25, z)
            root.addChildNode(n)
            props.append(DestructibleProp(node: n, type: "umbrella", x: ux, y: 1.25, z: z))
        }

        // 9. Hidden Cash Stashes
        let stashPts: [(Float, Float)] = [
            (224, -10), (146, -135), (-60, -60), (-160, -160),
            (40, 145), (-160, 155), (145, 130), (-60, 140)
        ]
        for (sx, sz) in stashPts {
            let n = MeshFactory.makeBriefcaseNode()
            n.position = SCNVector3(sx, 1.2, sz)
            root.addChildNode(n)
            stashes.append(CashStash(node: n, x: sx, z: sz))
        }

        return BuiltWorld(
            colliders: colliders,
            ramps: ramps,
            props: props,
            stashes: stashes,
            facadeMaterials: facadeMats,
            neonMaterials: neonMats,
            oceanNode: oceanNode
        )
    }
}
