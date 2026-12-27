import SceneKit
import UIKit

/// Builds physically-based clearcoat 3D vehicle rigs, articulated humanoids,
/// destructible street props, cash stashes, and glowing mission beacons.
enum MeshFactory {

    struct VehicleRig {
        let root: SCNNode
        let bodyPivot: SCNNode
        let bodyPaintMaterial: SCNMaterial
        let wheels: [SCNNode] // [FL, FR, RL, RR]
        let redLightNode: SCNNode?
        let blueLightNode: SCNNode?
        let targetMarkerNode: SCNNode?
    }

    struct HumanRig {
        let root: SCNNode
        let leftLeg: SCNNode
        let rightLeg: SCNNode
        let leftArm: SCNNode
        let rightArm: SCNNode
        let gunNode: SCNNode
    }

    // MARK: - Materials

    static func pbrMaterial(color: UIColor, roughness: CGFloat = 0.55, metalness: CGFloat = 0.1, emission: UIColor? = nil, emissionIntensity: CGFloat = 1.0, clearCoat: CGFloat = 0.0) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        if let em = emission {
            m.emission.contents = em
            m.emission.intensity = emissionIntensity
        }
        if clearCoat > 0 {
            m.clearCoat.contents = clearCoat
            m.clearCoatRoughness.contents = 0.08
        }
        return m
    }

    // MARK: - Sculpted 6-Archetype Vehicle Rigs

    static func makeVehicleRig(type: VehicleArchetype, color: UIColor, isTarget: Bool = false) -> VehicleRig {
        let root = SCNNode()
        let bodyPivot = SCNNode()
        root.addChildNode(bodyPivot)

        let paintMat = pbrMaterial(color: color, roughness: 0.22, metalness: 0.42, clearCoat: 1.0)
        let darkMat = pbrMaterial(color: UIColor(white: 0.10, alpha: 1), roughness: 0.65, metalness: 0.2)
        let glassMat = pbrMaterial(color: UIColor(red: 0.10, green: 0.16, blue: 0.24, alpha: 1), roughness: 0.08, metalness: 0.15, clearCoat: 1.0)
        let chromeMat = pbrMaterial(color: UIColor(white: 0.88, alpha: 1), roughness: 0.14, metalness: 0.92)
        let hlMat = pbrMaterial(color: UIColor(red: 1, green: 0.96, blue: 0.84, alpha: 1), roughness: 0.1, emission: UIColor(red: 1, green: 0.95, blue: 0.82, alpha: 1), emissionIntensity: 2.2)
        let tlMat = pbrMaterial(color: UIColor(red: 1, green: 0.14, blue: 0.14, alpha: 1), roughness: 0.1, emission: UIColor(red: 1, green: 0.12, blue: 0.12, alpha: 1), emissionIntensity: 2.0)

        func addBox(_ w: Float, _ h: Float, _ l: Float, at x: Float, _ y: Float, _ z: Float, mat: SCNMaterial, chamfer: CGFloat = 0.04) {
            let g = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: chamfer)
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(x, y, z)
            n.castsShadow = true
            bodyPivot.addChildNode(n)
        }

        let w = type.width, l = type.length
        var redLight: SCNNode? = nil
        var blueLight: SCNNode? = nil

        switch type {
        case .supercar:
            addBox(w, 0.50, l, at: 0, 0.56, 0, mat: paintMat, chamfer: 0.08)
            addBox(w * 0.80, 0.44, 1.95, at: 0, 0.98, -0.22, mat: glassMat, chamfer: 0.12)
            // Aerodynamic rear spoiler
            addBox(w * 0.94, 0.08, 0.34, at: 0, 1.06, -2.02, mat: darkMat, chamfer: 0.02)
            addBox(0.08, 0.24, 0.22, at: -0.68, 0.93, -2.0, mat: darkMat, chamfer: 0.01)
            addBox(0.08, 0.24, 0.22, at: 0.68, 0.93, -2.0, mat: darkMat, chamfer: 0.01)
            // LED headlights & full-width taillight bar
            addBox(0.46, 0.14, 0.08, at: -0.72, 0.64, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.46, 0.14, 0.08, at: 0.72, 0.64, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(1.82, 0.12, 0.08, at: 0, 0.68, -l * 0.5, mat: tlMat, chamfer: 0.02)

        case .convertible:
            let leatherMat = pbrMaterial(color: UIColor(red: 0.54, green: 0.34, blue: 0.22, alpha: 1), roughness: 0.7)
            addBox(w, 0.56, l, at: 0, 0.58, 0, mat: paintMat, chamfer: 0.07)
            addBox(w * 0.78, 0.24, 1.60, at: 0, 0.78, -0.10, mat: darkMat, chamfer: 0.02)
            addBox(0.44, 0.28, 0.22, at: -0.42, 0.92, -0.56, mat: leatherMat, chamfer: 0.05)
            addBox(0.44, 0.28, 0.22, at: 0.42, 0.92, -0.56, mat: leatherMat, chamfer: 0.05)
            addBox(w * 0.84, 0.40, 0.18, at: 0, 1.05, 0.72, mat: glassMat, chamfer: 0.04)
            addBox(0.40, 0.16, 0.08, at: -0.68, 0.66, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.40, 0.16, 0.08, at: 0.68, 0.66, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.44, 0.15, 0.08, at: -0.68, 0.68, -l * 0.5, mat: tlMat, chamfer: 0.02)
            addBox(0.44, 0.15, 0.08, at: 0.68, 0.68, -l * 0.5, mat: tlMat, chamfer: 0.02)

        case .police:
            let whiteMat = pbrMaterial(color: UIColor(white: 0.96, alpha: 1), roughness: 0.22, metalness: 0.2, clearCoat: 1.0)
            let blackMat = pbrMaterial(color: UIColor(white: 0.09, alpha: 1), roughness: 0.24, metalness: 0.35, clearCoat: 0.9)
            addBox(w, 0.64, l, at: 0, 0.64, 0, mat: blackMat, chamfer: 0.06)
            addBox(w + 0.03, 0.60, 1.95, at: 0, 0.66, -0.05, mat: whiteMat, chamfer: 0.04)
            addBox(w * 0.84, 0.52, 2.20, at: 0, 1.22, -0.15, mat: whiteMat, chamfer: 0.08)
            addBox(w * 0.86, 0.40, 2.02, at: 0, 1.20, -0.15, mat: glassMat, chamfer: 0.06)
            addBox(1.25, 0.42, 0.18, at: 0, 0.62, l * 0.5 + 0.06, mat: darkMat, chamfer: 0.02)
            addBox(0.42, 0.18, 0.08, at: -0.70, 0.72, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.42, 0.18, 0.08, at: 0.70, 0.72, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.46, 0.16, 0.08, at: -0.68, 0.74, -l * 0.5, mat: tlMat, chamfer: 0.02)
            addBox(0.46, 0.16, 0.08, at: 0.68, 0.74, -l * 0.5, mat: tlMat, chamfer: 0.02)

            // Animated LCPD Red & Blue Roof Lightbar
            let rBox = SCNBox(width: 0.54, height: 0.16, length: 0.24, chamferRadius: 0.03)
            rBox.materials = [pbrMaterial(color: .red, emission: .red, emissionIntensity: 2.5)]
            let rNode = SCNNode(geometry: rBox)
            rNode.position = SCNVector3(-0.36, 1.56, -0.10)
            bodyPivot.addChildNode(rNode)
            redLight = rNode

            let bBox = SCNBox(width: 0.54, height: 0.16, length: 0.24, chamferRadius: 0.03)
            bBox.materials = [pbrMaterial(color: .systemBlue, emission: .systemBlue, emissionIntensity: 2.5)]
            let bNode = SCNNode(geometry: bBox)
            bNode.position = SCNVector3(0.36, 1.56, -0.10)
            bodyPivot.addChildNode(bNode)
            blueLight = bNode

        case .suv:
            addBox(w, 0.74, l, at: 0, 0.78, 0, mat: paintMat, chamfer: 0.07)
            addBox(w * 0.88, 0.66, 3.00, at: 0, 1.46, -0.35, mat: paintMat, chamfer: 0.08)
            addBox(w * 0.90, 0.48, 2.82, at: 0, 1.44, -0.35, mat: glassMat, chamfer: 0.06)
            addBox(0.42, 0.20, 0.08, at: -0.74, 0.84, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.42, 0.20, 0.08, at: 0.74, 0.84, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.36, 0.24, 0.08, at: -0.74, 0.88, -l * 0.5, mat: tlMat, chamfer: 0.02)
            addBox(0.36, 0.24, 0.08, at: 0.74, 0.88, -l * 0.5, mat: tlMat, chamfer: 0.02)

        case .van:
            addBox(w, 1.60, 4.10, at: 0, 1.18, -0.35, mat: paintMat, chamfer: 0.07)
            addBox(w * 0.96, 0.88, 0.96, at: 0, 0.82, 2.02, mat: paintMat, chamfer: 0.06)
            addBox(w * 0.88, 0.56, 0.16, at: 0, 1.54, 1.72, mat: glassMat, chamfer: 0.03)
            addBox(0.38, 0.20, 0.08, at: -0.72, 0.76, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.38, 0.20, 0.08, at: 0.72, 0.76, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.28, 0.34, 0.08, at: -0.78, 0.84, -l * 0.48, mat: tlMat, chamfer: 0.02)
            addBox(0.28, 0.34, 0.08, at: 0.78, 0.84, -l * 0.48, mat: tlMat, chamfer: 0.02)

        case .muscle:
            addBox(w, 0.60, l, at: 0, 0.62, 0, mat: paintMat, chamfer: 0.06)
            addBox(0.74, 0.12, 1.15, at: 0, 0.96, 1.05, mat: darkMat, chamfer: 0.02)
            addBox(w * 0.84, 0.52, 2.10, at: 0, 1.16, -0.28, mat: paintMat, chamfer: 0.08)
            addBox(w * 0.86, 0.40, 1.94, at: 0, 1.14, -0.28, mat: glassMat, chamfer: 0.06)
            addBox(w * 0.92, 0.16, 0.12, at: 0, 0.42, l * 0.5 + 0.02, mat: chromeMat, chamfer: 0.02)
            addBox(w * 0.92, 0.16, 0.12, at: 0, 0.42, -l * 0.5 - 0.02, mat: chromeMat, chamfer: 0.02)
            addBox(0.38, 0.18, 0.08, at: -0.72, 0.68, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.38, 0.18, 0.08, at: 0.72, 0.68, l * 0.5, mat: hlMat, chamfer: 0.02)
            addBox(0.48, 0.16, 0.08, at: -0.68, 0.70, -l * 0.5, mat: tlMat, chamfer: 0.02)
            addBox(0.48, 0.16, 0.08, at: 0.68, 0.70, -l * 0.5, mat: tlMat, chamfer: 0.02)
        }

        // 4 Rotating / Steering Wheels (dark rubber tire + silver alloy rim)
        let tireMat = pbrMaterial(color: UIColor(white: 0.09, alpha: 1), roughness: 0.85, metalness: 0.05)
        let rimMat = pbrMaterial(color: UIColor(white: 0.82, alpha: 1), roughness: 0.22, metalness: 0.85)
        let wr = CGFloat(type.wheelR)
        let wheelOffsets: [(Float, Float)] = [
            (-type.wheelX, type.wheelZ),
            ( type.wheelX, type.wheelZ),
            (-type.wheelX, -type.wheelZ),
            ( type.wheelX, -type.wheelZ)
        ]
        var wheelNodes: [SCNNode] = []
        for (wx, wz) in wheelOffsets {
            let pivot = SCNNode()
            pivot.position = SCNVector3(wx, type.wheelR, wz)
            let tireGeom = SCNCylinder(radius: wr, height: 0.26)
            tireGeom.radialSegmentCount = 16
            tireGeom.materials = [tireMat]
            let tireNode = SCNNode(geometry: tireGeom)
            tireNode.eulerAngles.z = .pi * 0.5
            tireNode.castsShadow = true
            pivot.addChildNode(tireNode)

            let rimGeom = SCNCylinder(radius: wr * 0.60, height: 0.28)
            rimGeom.radialSegmentCount = 12
            rimGeom.materials = [rimMat]
            let rimNode = SCNNode(geometry: rimGeom)
            rimNode.eulerAngles.z = .pi * 0.5
            pivot.addChildNode(rimNode)

            root.addChildNode(pivot)
            wheelNodes.append(pivot)
        }

        var targetMarker: SCNNode? = nil
        if isTarget {
            let markerGeom = SCNBox(width: 0.8, height: 0.8, length: 0.8, chamferRadius: 0.12)
            markerGeom.materials = [pbrMaterial(color: .systemRed, emission: .systemRed, emissionIntensity: 2.4)]
            let mn = SCNNode(geometry: markerGeom)
            mn.position = SCNVector3(0, 3.0, 0)
            root.addChildNode(mn)
            targetMarker = mn
        }

        return VehicleRig(
            root: root,
            bodyPivot: bodyPivot,
            bodyPaintMaterial: paintMat,
            wheels: wheelNodes,
            redLightNode: redLight,
            blueLightNode: blueLight,
            targetMarkerNode: targetMarker
        )
    }

    // MARK: - Articulated Humanoid Rig

    static func makeHumanRig(shirt: UIColor, pants: UIColor, skin: UIColor) -> HumanRig {
        let root = SCNNode()
        let shirtMat = pbrMaterial(color: shirt, roughness: 0.72)
        let pantsMat = pbrMaterial(color: pants, roughness: 0.78)
        let skinMat = pbrMaterial(color: skin, roughness: 0.65)
        let hairMat = pbrMaterial(color: UIColor(white: 0.12, alpha: 1), roughness: 0.7)
        let gunMat = pbrMaterial(color: UIColor(white: 0.16, alpha: 1), roughness: 0.35, metalness: 0.75)

        let torso = SCNNode(geometry: SCNBox(width: 0.46, height: 0.58, length: 0.24, chamferRadius: 0.05))
        torso.geometry?.materials = [shirtMat]
        torso.position = SCNVector3(0, 1.06, 0)
        torso.castsShadow = true
        root.addChildNode(torso)

        let head = SCNNode(geometry: SCNBox(width: 0.30, height: 0.32, length: 0.30, chamferRadius: 0.07))
        head.geometry?.materials = [skinMat]
        head.position = SCNVector3(0, 1.54, 0)
        head.castsShadow = true
        root.addChildNode(head)

        let hair = SCNNode(geometry: SCNBox(width: 0.32, height: 0.10, length: 0.32, chamferRadius: 0.03))
        hair.geometry?.materials = [hairMat]
        hair.position = SCNVector3(0, 1.68, -0.01)
        root.addChildNode(hair)

        func makeLimb(w: CGFloat, h: CGFloat, d: CGFloat, mat: SCNMaterial, pivotY: Float, offsetX: Float) -> SCNNode {
            let pivot = SCNNode()
            pivot.position = SCNVector3(offsetX, pivotY, 0)
            let box = SCNBox(width: w, height: h, length: d, chamferRadius: 0.03)
            box.materials = [mat]
            let mesh = SCNNode(geometry: box)
            mesh.position = SCNVector3(0, Float(-h * 0.5), 0)
            mesh.castsShadow = true
            pivot.addChildNode(mesh)
            root.addChildNode(pivot)
            return pivot
        }

        let leftLeg = makeLimb(w: 0.17, h: 0.74, d: 0.18, mat: pantsMat, pivotY: 0.77, offsetX: -0.12)
        let rightLeg = makeLimb(w: 0.17, h: 0.74, d: 0.18, mat: pantsMat, pivotY: 0.77, offsetX: 0.12)
        let leftArm = makeLimb(w: 0.14, h: 0.56, d: 0.16, mat: shirtMat, pivotY: 1.32, offsetX: -0.30)
        let rightArm = makeLimb(w: 0.14, h: 0.56, d: 0.16, mat: shirtMat, pivotY: 1.32, offsetX: 0.30)

        let gun = SCNNode(geometry: SCNBox(width: 0.08, height: 0.12, length: 0.36, chamferRadius: 0.01))
        gun.geometry?.materials = [gunMat]
        gun.position = SCNVector3(0, -0.54, 0.16)
        gun.isHidden = true
        rightArm.addChildNode(gun)

        return HumanRig(root: root, leftLeg: leftLeg, rightLeg: rightLeg, leftArm: leftArm, rightArm: rightArm, gunNode: gun)
    }

    // MARK: - Props, Briefcases & Mission Beacons

    static func makeHydrantNode() -> SCNNode {
        let root = SCNNode()
        let body = SCNCylinder(radius: 0.21, height: 0.92)
        body.materials = [pbrMaterial(color: UIColor(red: 0.92, green: 0.20, blue: 0.18, alpha: 1), roughness: 0.35, metalness: 0.4)]
        let bn = SCNNode(geometry: body)
        bn.castsShadow = true
        root.addChildNode(bn)

        let cap = SCNCylinder(radius: 0.24, height: 0.18)
        cap.materials = [pbrMaterial(color: UIColor(red: 0.98, green: 0.82, blue: 0.22, alpha: 1), roughness: 0.3, metalness: 0.5)]
        let cn = SCNNode(geometry: cap)
        cn.position = SCNVector3(0, 0.52, 0)
        root.addChildNode(cn)
        return root
    }

    static func makeUmbrellaNode(color: UIColor) -> SCNNode {
        let root = SCNNode()
        let pole = SCNCylinder(radius: 0.06, height: 2.4)
        pole.materials = [pbrMaterial(color: UIColor(white: 0.86, alpha: 1), roughness: 0.4)]
        root.addChildNode(SCNNode(geometry: pole))

        let top = SCNCone(topRadius: 0.10, bottomRadius: 1.75, height: 0.58)
        top.materials = [pbrMaterial(color: color, roughness: 0.65)]
        let tn = SCNNode(geometry: top)
        tn.position = SCNVector3(0, 1.15, 0)
        tn.castsShadow = true
        root.addChildNode(tn)
        return root
    }

    static func makeBriefcaseNode() -> SCNNode {
        let root = SCNNode()
        let goldMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.82, blue: 0.22, alpha: 1),
            roughness: 0.22, metalness: 0.65,
            emission: UIColor(red: 1.0, green: 0.74, blue: 0.18, alpha: 1),
            emissionIntensity: 1.3
        )
        let box = SCNBox(width: 0.92, height: 0.60, length: 0.28, chamferRadius: 0.05)
        box.materials = [goldMat]
        root.addChildNode(SCNNode(geometry: box))
        return root
    }

    static func makeMissionBeaconNode() -> SCNNode {
        let root = SCNNode()
        let mat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.80, blue: 0.22, alpha: 0.85),
            roughness: 0.1,
            emission: UIColor(red: 1.0, green: 0.78, blue: 0.20, alpha: 1),
            emissionIntensity: 2.2
        )
        mat.transparency = 0.78

        let ring = SCNTorus(ringRadius: 2.4, pipeRadius: 0.20)
        ring.materials = [mat]
        let rn = SCNNode(geometry: ring)
        rn.position = SCNVector3(0, 0.24, 0)
        root.addChildNode(rn)

        let beam = SCNCylinder(radius: 0.26, height: 32)
        beam.materials = [mat]
        let bn = SCNNode(geometry: beam)
        bn.position = SCNVector3(0, 16, 0)
        root.addChildNode(bn)
        return root
    }
}
