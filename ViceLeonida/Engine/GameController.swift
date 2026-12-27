import Foundation
import SceneKit
import UIKit

/// Core real-time simulation & SceneKit Metal renderer delegate for Vice Leonida.
final class GameController: NSObject, SCNSceneRendererDelegate {

    // MARK: - Internal Entity Classes

    final class VehicleEntity {
        let id: Int
        let type: VehicleArchetype
        var role: VehicleRole
        let rig: MeshFactory.VehicleRig
        var x: Float, y: Float, z: Float
        var vx: Float = 0, vy: Float = 0, vz: Float = 0
        var yaw: Float, pitch: Float = 0, roll: Float = 0
        var steer: Float = 0, wheelRot: Float = 0
        var hp: Float
        var maxHp: Float
        var nitro: Float = 100
        var onGround: Bool = true
        var drifting: Bool = false
        var sirenOn: Bool
        var dead: Bool = false
        var deadTimer: Float = 0
        // AI road grid state
        var aiAxisIsX: Bool
        var aiDir: Float
        var aiRoad: Float
        var aiTurnCd: Float = 0
        var aiStuck: Float = 0

        init(id: Int, type: VehicleArchetype, role: VehicleRole, rig: MeshFactory.VehicleRig, x: Float, z: Float, yaw: Float) {
            self.id = id
            self.type = type
            self.role = role
            self.rig = rig
            self.x = x; self.y = 0.05; self.z = z
            self.yaw = yaw
            self.hp = type.maxHP; self.maxHp = type.maxHP
            self.sirenOn = (type == .police && role == .police)
            self.aiAxisIsX = abs(sin(yaw)) > 0.7
            self.aiDir = (self.aiAxisIsX ? (sin(yaw) >= 0 ? 1 : -1) : (cos(yaw) >= 0 ? 1 : -1))
            self.aiRoad = self.aiAxisIsX ? z : x
        }
    }

    final class PedEntity {
        let rig: MeshFactory.HumanRig
        var x: Float, y: Float, z: Float
        var yaw: Float
        var hp: Float = 40
        var alive: Bool = true
        var fleeTimer: Float = 0
        var phase: Float
        var speed: Float

        init(rig: MeshFactory.HumanRig, x: Float, z: Float, yaw: Float, phase: Float, speed: Float) {
            self.rig = rig
            self.x = x; self.y = 0.14; self.z = z
            self.yaw = yaw; self.phase = phase; self.speed = speed
        }
    }

    struct ActiveMission {
        let idx: Int
        let title: String
        var objective: String
        var timer: Float
        let reward: Int
        var stage: String // "race" | "pickup" | "vault" | "deliver" | "takedown"
        var checkpoints: [(Float, Float)] = []
        var cpIdx: Int = 0
        var pickup: (Float, Float)? = nil
        var dropoff: (Float, Float)? = nil
        var targets: [VehicleEntity] = []
    }

    struct StuntAirState {
        let startX: Float
        let startZ: Float
        var maxH: Float
        let name: String
    }

    // MARK: - Public Scene & Models

    let scene = SCNScene()
    let hud = GameHUDModel()
    let touch = TouchInputState()

    // MARK: - Scene Nodes & Lights

    private let cameraNode = SCNNode()
    private let sunNode = SCNNode()
    private let ambientNode = SCNNode()
    private let headlightNode = SCNNode()
    private let sirenLightNode = SCNNode()
    private let beaconNode = MeshFactory.makeMissionBeaconNode()

    private var worldData: WorldBuilder.BuiltWorld!
    private var vehicles: [VehicleEntity] = []
    private var peds: [PedEntity] = []
    private var playerRig: MeshFactory.HumanRig!

    // MARK: - Simulation State

    private var rng = SeededRNG()
    private var nextVehicleId = 1
    private var lastUpdateTime: TimeInterval = 0
    private var simTime: Float = 0
    private var hudSyncAccum: Float = 0

    // Player state
    private var playerX: Float = 94.2
    private var playerY: Float = 0.05
    private var playerZ: Float = -32
    private var playerVX: Float = 0
    private var playerVY: Float = 0
    private var playerVZ: Float = 0
    private var playerYaw: Float = .pi
    private var playerWalkPhase: Float = 0
    private var playerOnGround: Bool = true
    private var playerHP: Float = 100
    private var playerArmor: Float = 100
    private var playerVehicle: VehicleEntity? = nil
    private var weaponIdx: Int = 1
    private var ammoCounts: [Int] = [-1, 96, 180] // -1 = infinite
    private var fireCooldown: Float = 0
    private var lastVehToggleTime: TimeInterval = 0

    // Camera & FX
    private var camYaw: Float = .pi
    private var camPitch: Float = 0.18
    private var camOrbitOffset: Float = 0
    private var camShake: Float = 0
    private var slowMoTimer: Float = 0
    private var stuntAir: StuntAirState? = nil

    // Wanted & Missions
    private var cash: Int = 500
    private var wanted: Int = 0
    private var heat: Float = 0
    private var evadeTimer: Float = 0
    private var bustedTimer: Float = 0
    private var respawnLock: Float = 0

    private var activeMission: ActiveMission? = nil
    private var nextMissionIdx: Int = 0
    private let missionBeacons: [(Float, Float)] = [(90, -85), (-10, -10), (-110, -10), (-60, 90)]

    private var toastTimer: Float = 0
    private var bannerTimer: Float = 0

    // MARK: - Setup

    override init() {
        super.init()
        setupScene()
    }

    private func setupScene() {
        // Camera with native Metal HDR Bloom
        let cam = SCNCamera()
        cam.zNear = 0.35
        cam.zFar = 850
        cam.fieldOfView = 62
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = 0.0
        cam.bloomIntensity = 0.65
        cam.bloomThreshold = 0.92
        cam.bloomBlurRadius = 8.0
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)

        // Directional Sun with Real-Time PCF Soft Shadows
        let sun = SCNLight()
        sun.type = .directional
        sun.castsShadow = true
        sun.shadowMode = .deferred
        sun.shadowSampleCount = 8
        sun.shadowRadius = 2.8
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.orthographicScale = 110
        sun.zNear = 10
        sun.zFar = 340
        sun.shadowColor = UIColor(white: 0, alpha: 0.58)
        sunNode.light = sun
        scene.rootNode.addChildNode(sunNode)

        // Ambient Hemisphere Light
        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 420
        ambientNode.light = amb
        scene.rootNode.addChildNode(ambientNode)

        // Dynamic Player Car Headlight Spotlight
        let hl = SCNLight()
        hl.type = .spot
        hl.color = UIColor(red: 1.0, green: 0.95, blue: 0.84, alpha: 1)
        hl.intensity = 1800
        hl.spotInnerAngle = 24
        hl.spotOuterAngle = 62
        hl.attenuationStartDistance = 2
        hl.attenuationEndDistance = 42
        headlightNode.light = hl
        scene.rootNode.addChildNode(headlightNode)

        // Dynamic Flashing Police Siren Point Light
        let sl = SCNLight()
        sl.type = .omni
        sl.intensity = 0
        sl.attenuationStartDistance = 2
        sl.attenuationEndDistance = 30
        sirenLightNode.light = sl
        scene.rootNode.addChildNode(sirenLightNode)

        // Build Leonida Bay Open World
        worldData = WorldBuilder.build(into: scene.rootNode)
        hud.buildings2D = worldData.colliders
        hud.ramps2D = worldData.ramps

        // Mission Beacon Pillar
        beaconNode.position = SCNVector3(missionBeacons[0].0, 0.08, missionBeacons[0].1)
        scene.rootNode.addChildNode(beaconNode)

        // Player Character Rig (shown when on foot)
        playerRig = MeshFactory.makeHumanRig(
            shirt: UIColor(red: 0.14, green: 0.84, blue: 0.90, alpha: 1),
            pants: UIColor(red: 0.16, green: 0.20, blue: 0.30, alpha: 1),
            skin: UIColor(red: 0.88, green: 0.68, blue: 0.54, alpha: 1)
        )
        playerRig.root.isHidden = true
        scene.rootNode.addChildNode(playerRig.root)

        spawnInitialVehiclesAndPeds()
        applyTimeOfDay(.sunset)
        applyQuality(.high)
    }

    private func spawnVehicle(type: VehicleArchetype, x: Float, z: Float, yaw: Float, role: VehicleRole, color: UIColor? = nil) -> VehicleEntity {
        let col = color ?? (type == .police ? .white : rng.pick(WorldConfig.carPalette))
        let rig = MeshFactory.makeVehicleRig(type: type, color: col, isTarget: role == .target)
        rig.root.position = SCNVector3(x, 0.05, z)
        rig.root.eulerAngles.y = yaw
        scene.rootNode.addChildNode(rig.root)

        let v = VehicleEntity(id: nextVehicleId, type: type, role: role, rig: rig, x: x, z: z, yaw: yaw)
        nextVehicleId += 1
        vehicles.append(v)
        return v
    }

    private func spawnInitialVehiclesAndPeds() {
        // Starter Cheetah GT on Ocean Drive facing north
        let starter = spawnVehicle(type: .supercar, x: 94.2, z: -32, yaw: .pi, role: .parked, color: WorldConfig.carPalette[0])
        playerVehicle = starter
        playerX = starter.x; playerZ = starter.z; playerYaw = starter.yaw
        camYaw = starter.yaw

        // Showcase Parked Cars
        _ = spawnVehicle(type: .convertible, x: 85.5, z: -18, yaw: 0, role: .parked, color: WorldConfig.carPalette[1])
        _ = spawnVehicle(type: .muscle, x: -5.5, z: -55, yaw: 0, role: .parked, color: WorldConfig.carPalette[2])
        _ = spawnVehicle(type: .supercar, x: -142, z: 42, yaw: .pi * 0.5, role: .parked, color: WorldConfig.carPalette[3])
        _ = spawnVehicle(type: .suv, x: 42, z: 184, yaw: -.pi * 0.5, role: .parked, color: WorldConfig.carPalette[4])
        _ = spawnVehicle(type: .muscle, x: 118, z: -10, yaw: .pi * 0.5, role: .parked, color: WorldConfig.carPalette[5])

        // 14 Living Traffic Cars
        let trafficTypes: [VehicleArchetype] = [.muscle, .convertible, .suv, .van, .supercar, .muscle, .suv]
        for i in 0..<14 {
            let horiz = (i % 2 == 0)
            let dir: Float = rng.nextFloat() < 0.5 ? 1 : -1
            let x: Float, z: Float, yaw: Float, road: Float
            if horiz {
                road = rng.pick(WorldConfig.roadZ)
                x = rng.range(-190, 72)
                z = road + (dir > 0 ? 4.4 : -4.4)
                yaw = dir > 0 ? .pi * 0.5 : -.pi * 0.5
            } else {
                road = rng.pick(WorldConfig.roadX)
                z = rng.range(-190, 168)
                x = road + (dir > 0 ? -4.4 : 4.4)
                yaw = dir > 0 ? 0 : .pi
            }
            if hypot(x - starter.x, z - starter.z) < 28 { continue }
            let v = spawnVehicle(type: rng.pick(trafficTypes), x: x, z: z, yaw: yaw, role: .traffic)
            v.aiAxisIsX = horiz; v.aiDir = dir; v.aiRoad = road
        }

        // 20 Pedestrians strolling Ocean Drive & Sidewalks
        let shirts: [UIColor] = [
            UIColor(red: 0.98, green: 0.42, blue: 0.54, alpha: 1),
            UIColor(red: 0.18, green: 0.84, blue: 0.88, alpha: 1),
            UIColor(red: 1.00, green: 0.82, blue: 0.34, alpha: 1),
            UIColor(red: 0.95, green: 0.95, blue: 0.98, alpha: 1),
            UIColor(red: 0.24, green: 0.74, blue: 0.46, alpha: 1)
        ]
        let pantsCols: [UIColor] = [
            UIColor(red: 0.18, green: 0.24, blue: 0.38, alpha: 1),
            UIColor(red: 0.85, green: 0.78, blue: 0.65, alpha: 1),
            UIColor(red: 0.14, green: 0.15, blue: 0.18, alpha: 1)
        ]
        let skins: [UIColor] = [
            UIColor(red: 0.90, green: 0.72, blue: 0.58, alpha: 1),
            UIColor(red: 0.76, green: 0.56, blue: 0.42, alpha: 1),
            UIColor(red: 0.54, green: 0.36, blue: 0.26, alpha: 1)
        ]
        for i in 0..<20 {
            let boardwalk = i < 8
            let px = boardwalk ? rng.range(104, 112) : rng.pick(WorldConfig.roadX) + (rng.nextFloat() < 0.5 ? -11.5 : 11.5)
            let pz = rng.range(-180, 170)
            let rig = MeshFactory.makeHumanRig(shirt: rng.pick(shirts), pants: rng.pick(pantsCols), skin: rng.pick(skins))
            rig.root.position = SCNVector3(px, 0.14, pz)
            scene.rootNode.addChildNode(rig.root)
            peds.append(PedEntity(rig: rig, x: px, z: pz, yaw: rng.nextFloat() < 0.5 ? 0 : .pi, phase: rng.range(0, 6.28), speed: rng.range(1.8, 2.7)))
        }
    }

    // MARK: - Public User Actions (Called from SwiftUI HUD & Multi-Touch)

    func startGame() {
        AudioEngine.shared.startIfNeeded()
        AudioEngine.shared.playChime()
        DispatchQueue.main.async {
            self.hud.isStarted = true
            self.showToast("Left stick: Steer/Move · Right: Gas/Fire · Swipe to look!")
        }
    }

    func applyQuality(_ q: GraphicsQuality) {
        DispatchQueue.main.async { self.hud.quality = q }
        guard let cam = cameraNode.camera, let sun = sunNode.light else { return }
        switch q {
        case .ultra:
            cam.wantsHDR = true; cam.bloomIntensity = 0.72
            sun.castsShadow = true; sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        case .high:
            cam.wantsHDR = true; cam.bloomIntensity = 0.52
            sun.castsShadow = true; sun.shadowMapSize = CGSize(width: 1024, height: 1024)
        case .performance:
            cam.wantsHDR = false; cam.bloomIntensity = 0.0
            sun.castsShadow = false
        }
    }

    func applyTimeOfDay(_ tod: TimeOfDay) {
        DispatchQueue.main.async { self.hud.timeOfDay = tod }
        let sky = ProceduralTextures.makeSkyGradient(for: tod)
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        scene.lightingEnvironment.intensity = tod == .midnight ? 0.45 : (tod == .sunset ? 0.95 : 1.15)
        scene.fogColor = tod.fogColor
        scene.fogStartDistance = 95
        scene.fogEndDistance = 420
        scene.fogDensityExponent = 1.4

        sunNode.eulerAngles = tod.sunEuler
        sunNode.light?.color = tod.sunColor
        sunNode.light?.intensity = tod.sunIntensity
        ambientNode.light?.color = tod.ambientColor

        let winGlow: CGFloat = tod == .midnight ? 1.45 : (tod == .sunset ? 0.65 : 0.05)
        for m in worldData.facadeMaterials { m.emission.intensity = winGlow }
        let neonGlow: CGFloat = tod == .noon ? 0.65 : (tod == .sunset ? 1.85 : 2.6)
        for m in worldData.neonMaterials { m.emission.intensity = neonGlow }
    }

    func cycleTimeOfDay() {
        let next = TimeOfDay(rawValue: (hud.timeOfDay.rawValue + 1) % TimeOfDay.allCases.count) ?? .sunset
        applyTimeOfDay(next)
        showToast("Time of Day: \(next.label)")
    }

    func cycleCamera() {
        let next = CameraMode(rawValue: (hud.cameraMode.rawValue + 1) % CameraMode.allCases.count) ?? .chase
        DispatchQueue.main.async { self.hud.cameraMode = next }
        showToast(next.label)
    }

    func cycleRadio() {
        AudioEngine.shared.startIfNeeded()
        let label = AudioEngine.shared.cycleRadio()
        DispatchQueue.main.async { self.hud.radioLabel = label }
        showToast("♫ VICE FM: \(label)")
    }

    func cycleWeapon() {
        weaponIdx = (weaponIdx + 1) % kWeapons.count
        showToast("Equipped: \(kWeapons[weaponIdx].name)")
    }

    func toggleVehicle() {
        let now = CACurrentMediaTime()
        guard now - lastVehToggleTime > 0.35 else { return }
        lastVehToggleTime = now
        AudioEngine.shared.startIfNeeded()

        if let v = playerVehicle {
            let rightX = cos(v.yaw), rightZ = -sin(v.yaw)
            playerX = v.x - rightX * 2.4
            playerZ = v.z - rightZ * 2.4
            playerY = v.y + 0.1
            playerVX = v.vx * 0.25; playerVZ = v.vz * 0.25; playerVY = 0
            playerYaw = v.yaw
            playerVehicle = nil
            playerRig.root.isHidden = false
            showToast("On Foot — Tap FIRE to shoot · WEP to switch")
            return
        }

        // Enter / Hijack nearest vehicle within 5.6m
        var best: VehicleEntity? = nil
        var bestD: Float = 5.6
        for v in vehicles where !v.dead {
            let d = hypot(v.x - playerX, v.z - playerZ)
            if d < bestD { best = v; bestD = d }
        }
        if let v = best {
            if v.role == .police {
                addWantedHeat(95, reason: "STOLE LCPD INTERCEPTOR")
                v.role = .parked; v.sirenOn = false
                showToast("Hijacked \(v.type.displayName)!")
            } else if v.role == .traffic {
                addWantedHeat(42, reason: "GRAND THEFT AUTO")
                v.role = .parked
                showToast("Hijacked \(v.type.displayName)!")
            } else {
                showToast("Entered \(v.type.displayName)")
            }
            playerVehicle = v
            playerRig.root.isHidden = true
            camOrbitOffset = 0
            AudioEngine.shared.playChime()
        }
    }

    func startOrTrackMission() {
        if let m = activeMission {
            showToast(m.objective)
            return
        }
        startMission(nextMissionIdx)
    }

    func spawnSupercarNearby() {
        let ang = playerVehicle?.yaw ?? playerYaw
        let sc = spawnVehicle(type: .supercar, x: playerX + cos(ang) * 5.5, z: playerZ - sin(ang) * 5.5, yaw: ang, role: .parked)
        AudioEngine.shared.playChime()
        showToast("Delivered fresh \(sc.type.displayName) nearby!")
    }

    private func showToast(_ text: String) {
        toastTimer = 3.2
        DispatchQueue.main.async { self.hud.toastText = text }
    }

    private func showBanner(title: String, subtitle: String, accentHex: UInt, duration: Float = 2.8) {
        bannerTimer = duration
        DispatchQueue.main.async { self.hud.banner = BannerState(title: title, subtitle: subtitle, accentHex: accentHex) }
    }

    // MARK: - Main Simulation Loop (SCNSceneRendererDelegate)

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        if lastUpdateTime == 0 { lastUpdateTime = time; return }
        var rawDt = Float(min(time - lastUpdateTime, 0.05))
        lastUpdateTime = time

        if slowMoTimer > 0 {
            slowMoTimer = max(0, slowMoTimer - rawDt)
            rawDt *= 0.42
        }
        let dt = hud.isPaused ? 0 : rawDt
        simTime += dt

        if hud.isStarted && !hud.isPaused && dt > 0 {
            stepSimulation(dt: dt, rawDt: rawDt)
        }
        updateCamera(viewportSize: (renderer as? SCNView)?.bounds.size ?? CGSize(width: 844, height: 390))
    }

    private func stepSimulation(dt: Float, rawDt: Float) {
        if respawnLock > 0 { respawnLock -= dt }
        camShake = max(0, camShake - dt * 2.2)

        if toastTimer > 0 {
            toastTimer -= rawDt
            if toastTimer <= 0 { DispatchQueue.main.async { self.hud.toastText = nil } }
        }
        if bannerTimer > 0 {
            bannerTimer -= rawDt
            if bannerTimer <= 0 { DispatchQueue.main.async { self.hud.banner = nil } }
        }

        // Consume multi-touch camera swipe deltas
        if abs(touch.cameraDeltaX) > 0.0001 || abs(touch.cameraDeltaY) > 0.0001 {
            if playerVehicle != nil {
                camOrbitOffset -= touch.cameraDeltaX * 0.0085
            } else {
                camYaw -= touch.cameraDeltaX * 0.0085
            }
            camPitch = min(0.55, max(-0.25, camPitch + touch.cameraDeltaY * 0.0045))
            touch.cameraDeltaX = 0; touch.cameraDeltaY = 0
        }

        // 1. Update All Vehicles
        for v in vehicles {
            let (throttle, steer, handbrake, nitro): (Float, Float, Bool, Bool)
            if v === playerVehicle && respawnLock <= 0 {
                let pedal: Float = (touch.gas ? 1 : 0) - (touch.brake ? 1 : 0)
                let stickT: Float = (!touch.gas && !touch.brake && abs(touch.joyY) > 0.35) ? -touch.joyY : 0
                throttle = max(-1, min(1, pedal + stickT))
                steer = max(-1, min(1, -touch.joyX))
                handbrake = touch.drift
                nitro = touch.nitro
            } else {
                (throttle, steer, handbrake, nitro) = computeVehicleAI(v, dt: dt)
            }
            stepVehiclePhysics(v, dt: dt, throttle: throttle, steerInput: steer, handbrake: handbrake, nitro: nitro)
        }
        resolveVehicleCollisions()

        // 2. Sync Player / On-Foot Controller
        if let v = playerVehicle {
            playerX = v.x; playerY = v.y; playerZ = v.z; playerYaw = v.yaw
            camYaw = wrapAngle(camYaw + wrapAngle(v.yaw - camYaw) * min(1, dt * 4.8))
            if !touch.isDraggingCamera { camOrbitOffset *= exp(-3.2 * dt) }
        } else {
            stepPlayerOnFoot(dt: dt)
        }

        // 3. Peds, Props, Stashes, Pay 'n' Spray, Police & Missions
        stepPedsAndProps(dt: dt)
        stepPoliceSystem(dt: dt)
        stepMissions(dt: dt)
        updateDynamicLights()

        // 4. Update Continuous Audio
        let spd = playerVehicle.map { hypot($0.vx, $0.vz) } ?? 0
        var minCop: Float = 999
        for v in vehicles where v.sirenOn && !v.dead {
            minCop = min(minCop, hypot(v.x - playerX, v.z - playerZ))
        }
        AudioEngine.shared.updateContinuous(
            speed: spd,
            drifting: playerVehicle?.drifting ?? false,
            inCar: playerVehicle != nil,
            nearestCopDist: minCop,
            wanted: wanted
        )

        // 5. Throttled SwiftUI HUD & Radar Snapshot (~20Hz)
        hudSyncAccum += rawDt
        if hudSyncAccum >= 0.05 {
            hudSyncAccum = 0
            syncHUD()
        }
    }

    // MARK: - Ground, Ramps & Collisions

    private func groundAndRamp(x: Float, z: Float, curY: Float) -> (y: Float, slope: Float, ramp: StuntRamp?) {
        var y: Float = 0.04
        var slope: Float = 0
        var hitRamp: StuntRamp? = nil

        if z > -15.6 && z < -4.4 {
            if x >= 149 && x <= 234 { y = max(y, 1.18) }
            else if x >= 139 && x < 149 { y = max(y, 0.04 + (x - 139) / 10 * 1.14) }
        }
        for rm in worldData.ramps {
            let dx = x - rm.x, dz = z - rm.z
            if abs(dx) > rm.length || abs(dz) > rm.length { continue }
            let cs = cos(-rm.yaw), sn = sin(-rm.yaw)
            let lx = dx * cs + dz * sn
            let lz = -dx * sn + dz * cs
            if abs(lx) <= rm.width * 0.55 && lz >= -rm.length * 0.52 && lz <= rm.length * 0.52 {
                let t = max(0, min(1, (lz + rm.length * 0.5) / rm.length))
                let rh = 0.05 + t * rm.height
                if curY >= rh - 1.4 {
                    y = max(y, rh); slope = rm.height / rm.length; hitRamp = rm
                }
            }
        }
        return (y, slope, hitRamp)
    }

    private func resolveColliders(x: inout Float, y: Float, z: inout Float, vx: inout Float, vz: inout Float, radius: Float) -> Float {
        var impact: Float = 0
        let maxX: Float = (z > -15.5 && z < -4.5) ? 231 : WorldConfig.maxX
        if x < WorldConfig.minX { x = WorldConfig.minX; vx = max(0, vx); impact = max(impact, 0.4) }
        if x > maxX { x = maxX; vx = min(0, vx * -0.2) }
        if z < WorldConfig.minZ { z = WorldConfig.minZ; vz = max(0, vz); impact = max(impact, 0.4) }
        if z > WorldConfig.maxZ { z = WorldConfig.maxZ; vz = min(0, vz); impact = max(impact, 0.4) }

        for b in worldData.colliders {
            if y > b.height + 0.3 { continue }
            let cx = max(b.minX, min(b.maxX, x))
            let cz = max(b.minZ, min(b.maxZ, z))
            let dx = x - cx, dz = z - cz
            let d2 = dx * dx + dz * dz
            if d2 < radius * radius {
                let d = sqrt(d2)
                var nx: Float = d > 0.0001 ? dx / d : 1
                var nz: Float = d > 0.0001 ? dz / d : 0
                if d2 < 1e-6 {
                    let dl = x - b.minX, dr = b.maxX - x, dt = z - b.minZ, db = b.maxZ - z
                    let m = min(min(dl, dr), min(dt, db))
                    if m == dl { nx = -1; nz = 0 } else if m == dr { nx = 1; nz = 0 }
                    else if m == dt { nx = 0; nz = -1 } else { nx = 0; nz = 1 }
                }
                let push = radius - d
                x += nx * push; z += nz * push
                let vn = vx * nx + vz * nz
                if vn < 0 {
                    impact = max(impact, -vn)
                    vx -= nx * vn * 1.28
                    vz -= nz * vn * 1.28
                }
            }
        }
        return impact
    }

    // MARK: - Vehicle Physics & AI

    private func stepVehiclePhysics(_ v: VehicleEntity, dt: Float, throttle: Float, steerInput: Float, handbrake: Bool, nitro: Bool) {
        let s = v.type
        let fwdX = sin(v.yaw), fwdZ = cos(v.yaw)
        let rightX = cos(v.yaw), rightZ = -sin(v.yaw)
        var fwdVel = v.vx * fwdX + v.vz * fwdZ
        var latVel = v.vx * rightX + v.vz * rightZ
        let speed = hypot(v.vx, v.vz)

        let boosting = nitro && v.nitro > 4 && throttle > 0 && v.onGround && !v.dead
        if boosting { v.nitro = max(0, v.nitro - dt * 36) }
        else { v.nitro = min(100, v.nitro + dt * (v.drifting ? 22 : 9)) }

        let maxSpd = s.maxSpeed * (boosting ? 1.32 : 1.0)
        let acc = s.accel * (boosting ? 1.75 : 1.0)
        if !v.dead && v.onGround {
            if throttle > 0 {
                fwdVel += (fwdVel < -1.5 ? s.brake : acc * throttle) * dt
            } else if throttle < 0 {
                fwdVel -= (fwdVel > 1.5 ? s.brake : acc * 0.55 * (-throttle)) * dt
            } else {
                fwdVel *= exp(-1.15 * dt)
            }
            if handbrake { fwdVel *= exp(-1.6 * dt) }
        }
        fwdVel = max(-maxSpd * 0.38, min(maxSpd, fwdVel))

        let steerTarget = steerInput * (handbrake ? 1.25 : 1.0)
        v.steer += (steerTarget - v.steer) * min(1, dt * 11)
        let steerScale = min(1, abs(fwdVel) / 6.5) * (1 - min(0.42, abs(fwdVel) / 95))
        if v.onGround && !v.dead {
            v.yaw += v.steer * s.turnRate * steerScale * (fwdVel >= -0.4 ? 1 : -1) * dt
        }

        let grip = handbrake ? s.driftGrip : s.grip
        latVel *= exp(-grip * dt)
        v.drifting = v.onGround && abs(latVel) > 5.2 && speed > 12

        let nfx = sin(v.yaw), nfz = cos(v.yaw)
        let nrx = cos(v.yaw), nrz = -sin(v.yaw)
        v.vx = nfx * fwdVel + nrx * latVel
        v.vz = nfz * fwdVel + nrz * latVel
        v.x += v.vx * dt; v.z += v.vz * dt

        let gr = groundAndRamp(x: v.x, z: v.z, curY: v.y)
        if v.onGround && gr.ramp != nil && speed > 18 {
            v.vy = max(v.vy, speed * gr.slope * 0.92)
            if v === playerVehicle && stuntAir == nil, let rm = gr.ramp {
                stuntAir = StuntAirState(startX: v.x, startZ: v.z, maxH: v.y, name: rm.name)
            }
        }
        v.vy -= 24.0 * dt
        v.y += v.vy * dt

        if v.y <= gr.y {
            if !v.onGround && v.vy < -8 && v === playerVehicle {
                camShake = max(camShake, 0.35)
                AudioEngine.shared.playCrash(magnitude: 0.45)
            }
            v.y = gr.y; v.vy = 0; v.onGround = true
            if v === playerVehicle, let st = stuntAir {
                let airDist = hypot(v.x - st.startX, v.z - st.startZ)
                if airDist > 22 && st.maxH > 3.6 {
                    let reward = Int(airDist * 22)
                    cash += reward
                    showBanner(title: "INSANE STUNT BONUS!", subtitle: "\(st.name) · \(Int(airDist))m · +$\(reward)", accentHex: 0x36F2FF, duration: 2.4)
                    AudioEngine.shared.playChime()
                }
                stuntAir = nil
            }
        } else {
            v.onGround = false
            if v === playerVehicle, var st = stuntAir {
                st.maxH = max(st.maxH, v.y)
                stuntAir = st
                if v.y > 4.2 && v.vy > 0 { slowMoTimer = max(slowMoTimer, 0.25) }
            }
        }

        let impact = resolveColliders(x: &v.x, y: v.y, z: &v.z, vx: &v.vx, vz: &v.vz, radius: s.width * 0.62)
        if impact > 7 {
            v.hp = max(0, v.hp - (impact - 6) * 0.75)
            if v === playerVehicle {
                camShake = max(camShake, min(0.85, impact / 28))
                AudioEngine.shared.playCrash(magnitude: min(1.2, impact / 24))
            }
        }
        if (v.role == .traffic || v.role == .target) && v.x > 97 {
            v.x = 97; v.vx = min(0, v.vx)
        }

        // Suspension pitch/roll & wheel spin
        let targetPitch: Float = v.onGround
            ? (gr.ramp != nil ? -atan(gr.slope) : max(-0.14, min(0.12, throttle * -0.055 + (boosting ? -0.05 : 0))))
            : max(-0.35, min(0.35, -v.vy * 0.025))
        let targetRoll = max(-0.18, min(0.18, -latVel * 0.012 - v.steer * (speed / 55) * 0.06))
        v.pitch += (targetPitch - v.pitch) * min(1, dt * 8)
        v.roll  += (targetRoll - v.roll) * min(1, dt * 8)
        v.wheelRot += fwdVel * dt / s.wheelR

        // Destroyed Vehicle
        if v.hp <= 0 && !v.dead {
            v.dead = true
            v.rig.bodyPaintMaterial.diffuse.contents = UIColor(white: 0.14, alpha: 1)
            AudioEngine.shared.playCrash(magnitude: 1.4)
            camShake = max(camShake, 0.9)
            if v === playerVehicle {
                playerVehicle = nil
                playerRig.root.isHidden = false
                playerHP = max(0, playerHP - 55)
                playerX = v.x + nrx * 2.8; playerZ = v.z + nrz * 2.8
                if playerHP <= 0 { triggerRespawn(title: "WASTED", sub: "Vice Beach Medical (-$200)", hex: 0xFF4757, fine: 200) }
            }
            if v.role == .police { addWantedHeat(90, reason: "DESTROYED LCPD CRUISER") }
        }

        // Apply Transform to SceneKit Rig
        v.rig.root.position = SCNVector3(v.x, v.y, v.z)
        v.rig.root.eulerAngles.y = v.yaw
        v.rig.bodyPivot.eulerAngles = SCNVector3(v.pitch, 0, v.roll)
        for (i, wn) in v.rig.wheels.enumerated() {
            wn.eulerAngles.y = i < 2 ? v.steer * 0.42 : 0
            wn.eulerAngles.x = v.wheelRot
        }
        if let rl = v.rig.redLightNode, let bl = v.rig.blueLightNode {
            let flash = sin(simTime * 18 + Float(v.id) * 3) > 0
            rl.geometry?.firstMaterial?.emission.intensity = v.sirenOn ? (flash ? 3.2 : 0.2) : 0.2
            bl.geometry?.firstMaterial?.emission.intensity = v.sirenOn ? (!flash ? 3.2 : 0.2) : 0.2
        }
        if let tm = v.rig.targetMarkerNode {
            tm.isHidden = v.dead
            tm.position.y = 3.0 + sin(simTime * 5) * 0.35
            tm.eulerAngles.y = simTime * 2.4
        }
    }

    private func computeVehicleAI(_ v: VehicleEntity, dt: Float) -> (Float, Float, Bool, Bool) {
        if v.dead { return (0, 0, false, false) }

        if v.role == .police && wanted > 0 {
            let dx = playerX - v.x, dz = playerZ - v.z
            let dist = max(0.1, hypot(dx, dz))
            var desiredYaw = atan2(dx, dz)
            let fx = v.x + sin(v.yaw) * 12, fz = v.z + cos(v.yaw) * 12
            for b in worldData.colliders {
                if fx > b.minX - 2 && fx < b.maxX + 2 && fz > b.minZ - 2 && fz < b.maxZ + 2 {
                    desiredYaw += 1.05; break
                }
            }
            let diff = wrapAngle(desiredYaw - v.yaw)
            let spd = hypot(v.vx, v.vz)
            if spd < 1.8 { v.aiStuck += dt } else { v.aiStuck = 0 }
            if v.aiStuck > 1.4 {
                if v.aiStuck > 2.4 { v.aiStuck = 0 }
                return (-0.9, diff >= 0 ? -1 : 1, false, false)
            }
            return (dist > 7 ? 1.0 : 0.45, max(-1, min(1, diff * 2.2)), abs(diff) > 1.2 && spd > 18, false)
        }

        if v.role == .traffic || v.role == .target {
            let cruise: Float = v.role == .target ? 30 : 17
            let spd = hypot(v.vx, v.vz)
            v.aiTurnCd = max(0, v.aiTurnCd - dt)

            if v.x > 93 { v.aiAxisIsX = false; v.aiRoad = 90 }
            else if v.x < -213 { v.aiAxisIsX = false; v.aiRoad = -210 }
            else if v.z > 193 { v.aiAxisIsX = true; v.aiRoad = 190 }
            else if v.z < -213 { v.aiAxisIsX = true; v.aiRoad = -210 }

            if v.aiTurnCd <= 0 {
                for rx in WorldConfig.roadX where abs(v.x - rx) < 6.0 {
                    for rz in WorldConfig.roadZ where abs(v.z - rz) < 6.0 {
                        let atEdge = (v.aiAxisIsX && ((v.aiDir > 0 && rx == 90) || (v.aiDir < 0 && rx == -210)))
                            || (!v.aiAxisIsX && ((v.aiDir > 0 && rz == 190) || (v.aiDir < 0 && rz == -210)))
                        if atEdge || rng.nextFloat() < 0.38 {
                            if v.aiAxisIsX {
                                v.aiAxisIsX = false
                                v.aiDir = rz == 190 ? -1 : (rz == -210 ? 1 : (rng.nextFloat() < 0.5 ? 1 : -1))
                                v.aiRoad = rx
                            } else {
                                v.aiAxisIsX = true
                                v.aiDir = rx == 90 ? -1 : (rx == -210 ? 1 : (rng.nextFloat() < 0.5 ? 1 : -1))
                                v.aiRoad = rz
                            }
                        }
                        v.aiTurnCd = 2.6
                    }
                }
            }

            let tx: Float = v.aiAxisIsX ? max(-212, min(92, v.x + v.aiDir * 24)) : v.aiRoad + (v.aiDir > 0 ? -4.4 : 4.4)
            let tz: Float = v.aiAxisIsX ? v.aiRoad + (v.aiDir > 0 ? 4.4 : -4.4) : max(-212, min(192, v.z + v.aiDir * 24))
            let diff = wrapAngle(atan2(tx - v.x, tz - v.z) - v.yaw)

            var blocked = false
            let fx = sin(v.yaw), fz = cos(v.yaw)
            for o in vehicles where o !== v && !o.dead {
                let dx = o.x - v.x, dz = o.z - v.z
                let d = hypot(dx, dz)
                if d < 11 && d > 0.1 && (dx * fx + dz * fz) / d > 0.78 { blocked = true; break }
            }
            return (blocked ? -0.6 : (spd < cruise ? 0.65 : 0.15), max(-1, min(1, diff * 2.0)), false, false)
        }
        return (0, 0, false, false)
    }

    private func resolveVehicleCollisions() {
        for i in 0..<vehicles.count {
            let a = vehicles[i]
            for j in (i + 1)..<vehicles.count {
                let b = vehicles[j]
                if abs(a.y - b.y) > 2.2 { continue }
                let dx = b.x - a.x, dz = b.z - a.z
                let d2 = dx * dx + dz * dz
                if d2 < 3.2 * 3.2 && d2 > 0.0001 {
                    let d = sqrt(d2)
                    let nx = dx / d, nz = dz / d
                    let pen = (3.2 - d) * 0.5
                    a.x -= nx * pen; a.z -= nz * pen
                    b.x += nx * pen; b.z += nz * pen
                    let vn = (b.vx - a.vx) * nx + (b.vz - a.vz) * nz
                    if vn < 0 {
                        let imp = -vn * 0.68
                        a.vx -= nx * imp; a.vz -= nz * imp
                        b.vx += nx * imp; b.vz += nz * imp
                        if imp > 5.5 {
                            let dmg = imp * 1.1
                            a.hp = max(0, a.hp - dmg * (a === playerVehicle ? 0.45 : 1.0))
                            b.hp = max(0, b.hp - dmg * (b === playerVehicle ? 0.45 : 1.0))
                            if a === playerVehicle || b === playerVehicle {
                                let other = (a === playerVehicle) ? b : a
                                AudioEngine.shared.playCrash(magnitude: min(1.2, imp / 20))
                                camShake = max(camShake, min(0.7, imp / 24))
                                if other.role == .police { addWantedHeat(55, reason: "RAMMED LCPD CRUISER") }
                                else if imp > 14 && other.role == .traffic { addWantedHeat(22, reason: "RECKLESS DRIVING") }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - On-Foot Controller & Weapons

    private func stepPlayerOnFoot(dt: Float) {
        fireCooldown = max(0, fireCooldown - dt)
        let mx = touch.joyX, mz = -touch.joyY
        let mag = hypot(mx, mz)
        let sprinting = mag > 0.86
        let spd: Float = sprinting ? 10.5 : 5.6

        if mag > 0.08 {
            let nx = mx / mag, nz = mz / mag
            let scale = min(1, mag)
            let cs = cos(camYaw), sn = sin(camYaw)
            let wx = nz * sn - nx * cs
            let wz = nz * cs + nx * sn
            playerVX += (wx * spd * scale - playerVX) * min(1, dt * 12)
            playerVZ += (wz * spd * scale - playerVZ) * min(1, dt * 12)
            playerYaw = wrapAngle(playerYaw + wrapAngle(atan2(wx, wz) - playerYaw) * min(1, dt * 14))
            playerWalkPhase += dt * (sprinting ? 14 : 9) * scale
        } else {
            playerVX *= exp(-10 * dt); playerVZ *= exp(-10 * dt)
        }

        if touch.jump && playerOnGround { playerVY = 8.4; playerOnGround = false }
        playerVY -= 22 * dt
        playerX += playerVX * dt; playerZ += playerVZ * dt; playerY += playerVY * dt
        let gr = groundAndRamp(x: playerX, z: playerZ, curY: playerY)
        if playerY <= gr.y { playerY = gr.y; playerVY = 0; playerOnGround = true }
        _ = resolveColliders(x: &playerX, y: playerY, z: &playerZ, vx: &playerVX, vz: &playerVZ, radius: 0.55)

        if touch.fire || touch.justFired {
            if kWeapons[weaponIdx].isAutomatic || touch.justFired {
                fireWeapon()
                touch.justFired = false
            }
        }

        // Update Articulated Character Rig
        playerRig.root.position = SCNVector3(playerX, playerY, playerZ)
        playerRig.root.eulerAngles.y = playerYaw
        let swing = sin(playerWalkPhase) * 0.48
        playerRig.leftLeg.eulerAngles.x = swing
        playerRig.rightLeg.eulerAngles.x = -swing
        playerRig.leftArm.eulerAngles.x = -swing
        let hasGun = weaponIdx > 0
        playerRig.rightArm.eulerAngles.x = hasGun ? -1.45 : swing
        playerRig.gunNode.isHidden = !hasGun
    }

    private func fireWeapon() {
        guard playerVehicle == nil, fireCooldown <= 0, respawnLock <= 0 else { return }
        let w = kWeapons[weaponIdx]
        if ammoCounts[weaponIdx] == 0 { showToast("Out of ammo! Tap WEP to switch"); return }
        fireCooldown = Float(w.fireInterval)
        if ammoCounts[weaponIdx] > 0 { ammoCounts[weaponIdx] -= 1 }

        var dx = sin(camYaw), dz = cos(camYaw)
        // Subtle auto-aim cone toward nearby vehicles
        var bestAng: Float = 0.24
        for v in vehicles where !v.dead && v.role != .parked {
            let tx = v.x - playerX, tz = v.z - playerZ
            let d = hypot(tx, tz)
            if d > w.range || d < 2 { continue }
            let ang = abs(wrapAngle(atan2(tx, tz) - camYaw))
            if ang < bestAng { bestAng = ang; dx = tx / d; dz = tz / d }
        }
        playerYaw = atan2(dx, dz)

        AudioEngine.shared.playGunshot()
        if w.isMelee {
            for ped in peds where ped.alive && hypot(ped.x - playerX, ped.z - playerZ) < 2.8 {
                ped.hp -= w.damage; ped.fleeTimer = 8
                if ped.hp <= 0 { ped.alive = false; ped.rig.root.isHidden = true; addWantedHeat(55, reason: "ASSAULT") }
            }
            return
        }

        camShake = max(camShake, 0.08)
        let sx = playerX + dx * 0.8, sy = playerY + 1.38, sz = playerZ + dz * 0.8
        var hitX = sx + dx * w.range, hitZ = sz + dz * w.range
        let steps = 40
        let stepLen = w.range / Float(steps)
        var hit = false
        for s in 1...steps where !hit {
            let qx = sx + dx * Float(s) * stepLen, qz = sz + dz * Float(s) * stepLen
            for b in worldData.colliders where qx >= b.minX && qx <= b.maxX && qz >= b.minZ && qz <= b.maxZ {
                hitX = qx; hitZ = qz; hit = true; break
            }
            if hit { break }
            for v in vehicles where !v.dead && hypot(qx - v.x, qz - v.z) < 2.2 {
                v.hp = max(0, v.hp - w.damage)
                hitX = qx; hitZ = qz; hit = true
                if v.role == .police { addWantedHeat(40, reason: "FIRED ON LCPD") }
                else if v.role == .traffic { addWantedHeat(20, reason: "DISTURBING THE PEACE") }
                break
            }
            if hit { break }
            for ped in peds where ped.alive && hypot(qx - ped.x, qz - ped.z) < 0.9 {
                ped.hp -= w.damage; ped.fleeTimer = 10
                if ped.hp <= 0 { ped.alive = false; ped.rig.root.isHidden = true; cash += 75; addWantedHeat(65, reason: "FELONY SHOOTING") }
                hitX = qx; hitZ = qz; hit = true; break
            }
        }
        spawnTracer(from: SCNVector3(sx, sy, sz), to: SCNVector3(hitX, sy, hitZ))
        for ped in peds where ped.alive && hypot(ped.x - playerX, ped.z - playerZ) < 35 { ped.fleeTimer = 9 }
    }

    private func spawnTracer(from a: SCNVector3, to b: SCNVector3) {
        let len = hypot(b.x - a.x, b.z - a.z)
        let box = SCNBox(width: 0.08, height: 0.08, length: CGFloat(max(0.5, len)), chamferRadius: 0)
        box.materials = [MeshFactory.pbrMaterial(color: .yellow, emission: UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 1), emissionIntensity: 3.0)]
        let node = SCNNode(geometry: box)
        node.position = SCNVector3((a.x + b.x) * 0.5, a.y, (a.z + b.z) * 0.5)
        node.eulerAngles.y = atan2(b.x - a.x, b.z - a.z)
        scene.rootNode.addChildNode(node)
        node.runAction(.sequence([.wait(duration: 0.07), .removeFromParentNode()]))
    }

    // MARK: - Peds, Props, Stashes, Pay 'n' Spray, Police & Missions

    private func stepPedsAndProps(dt: Float) {
        for ped in peds where ped.alive {
            if ped.fleeTimer > 0 {
                ped.fleeTimer -= dt
                ped.yaw = atan2(ped.x - playerX, ped.z - playerZ)
                ped.x += sin(ped.yaw) * 6.0 * dt
                ped.z += cos(ped.yaw) * 6.0 * dt
                ped.phase += dt * 13
            } else {
                ped.x += sin(ped.yaw) * ped.speed * dt
                ped.z += cos(ped.yaw) * ped.speed * dt
                ped.phase += dt * 6
                if ped.z > 190 || ped.z < -195 { ped.yaw = wrapAngle(ped.yaw + .pi) }
            }
            var dvx: Float = 0, dvz: Float = 0
            _ = resolveColliders(x: &ped.x, y: ped.y, z: &ped.z, vx: &dvx, vz: &dvz, radius: 0.45)
            ped.rig.root.position = SCNVector3(ped.x, ped.y, ped.z)
            ped.rig.root.eulerAngles.y = ped.yaw
            let sw = sin(ped.phase) * 0.42
            ped.rig.leftLeg.eulerAngles.x = sw; ped.rig.rightLeg.eulerAngles.x = -sw
            ped.rig.leftArm.eulerAngles.x = -sw; ped.rig.rightArm.eulerAngles.x = sw

            if let pc = playerVehicle, hypot(pc.x - ped.x, pc.z - ped.z) < 2.2 && hypot(pc.vx, pc.vz) > 9 {
                ped.alive = false; ped.rig.root.isHidden = true
                AudioEngine.shared.playCrash(magnitude: 0.4)
                addWantedHeat(60, reason: "HIT AND RUN")
            }
        }

        for pr in worldData.props {
            if !pr.isHit {
                for v in vehicles where hypot(v.vx, v.vz) > 4 && hypot(v.x - pr.x, v.z - pr.z) < 2.1 {
                    pr.isHit = true
                    pr.vx = v.vx * 1.15; pr.vy = rng.range(5, 11); pr.vz = v.vz * 1.15
                    pr.vrx = rng.range(-7, 7); pr.vry = rng.range(-7, 7)
                    if v === playerVehicle { AudioEngine.shared.playCrash(magnitude: 0.3) }
                    break
                }
            } else {
                pr.vy -= 20 * dt
                pr.x += pr.vx * dt; pr.y += pr.vy * dt; pr.z += pr.vz * dt
                pr.rx += pr.vrx * dt; pr.ry += pr.vry * dt
                if pr.y < 0.35 { pr.y = 0.35; pr.vy *= -0.35; pr.vx *= 0.72; pr.vz *= 0.72 }
                pr.node.position = SCNVector3(pr.x, pr.y, pr.z)
                pr.node.eulerAngles = SCNVector3(pr.rx, pr.ry, 0)
            }
        }

        for st in worldData.stashes where !st.collected {
            st.node.position.y = 1.2 + sin(simTime * 3.5 + st.x) * 0.25
            st.node.eulerAngles.y = simTime * 2.2
            if hypot(playerX - st.x, playerZ - st.z) < (playerVehicle != nil ? 4.2 : 2.6) {
                st.collected = true
                st.node.isHidden = true
                cash += st.value
                AudioEngine.shared.playChime()
                showToast("HIDDEN CASH STASH FOUND! +$\(st.value)")
            }
        }

        // Pay 'n' Spray Garage Check (-160, 40)
        if let pc = playerVehicle, abs(pc.x - WorldConfig.payNSprayX) < 6.0, abs(pc.z - WorldConfig.payNSprayZ) < 7.5, hypot(pc.vx, pc.vz) < 14 {
            if pc.hp < pc.maxHp - 5 || wanted > 0 {
                cash = max(0, cash - 200)
                pc.hp = pc.maxHp; pc.nitro = 100
                pc.rig.bodyPaintMaterial.diffuse.contents = rng.pick(WorldConfig.carPalette)
                wanted = 0; heat = 0; evadeTimer = 0
                AudioEngine.shared.playChime()
                showBanner(title: "PAY 'N' SPRAY", subtitle: "Repaired · Fresh Metallic Coat · Heat Cleared!", accentHex: 0x5DF09B, duration: 2.4)
            }
        }
    }

    private func addWantedHeat(_ amount: Float, reason: String) {
        heat = min(500, heat + amount)
        let newStars = min(5, Int(heat / 85) + (heat > 18 ? 1 : 0))
        if newStars > wanted {
            wanted = newStars; evadeTimer = 0
            showToast("★ WANTED LEVEL \(wanted) — \(reason)")
        } else if wanted > 0 {
            evadeTimer = 0
        }
    }

    private func stepPoliceSystem(dt: Float) {
        let cops = vehicles.filter { $0.role == .police && !$0.dead }
        let targetCount = wanted == 0 ? 0 : min(4, wanted)
        if cops.count < targetCount && rng.nextFloat() < dt * 0.9 {
            let ang = rng.range(0, .pi * 2), d = rng.range(75, 115)
            var sx = max(-210, min(90, playerX + cos(ang) * d))
            var sz = max(-210, min(190, playerZ + sin(ang) * d))
            let bestRx = WorldConfig.roadX.min(by: { abs($0 - sx) < abs($1 - sx) }) ?? 90
            let bestRz = WorldConfig.roadZ.min(by: { abs($0 - sz) < abs($1 - sz) }) ?? -10
            if abs(bestRx - sx) < abs(bestRz - sz) { sx = bestRx } else { sz = bestRz }
            if hypot(sx - playerX, sz - playerZ) > 55 {
                let cop = spawnVehicle(type: .police, x: sx, z: sz, yaw: atan2(playerX - sx, playerZ - sz), role: .police)
                cop.sirenOn = true
            }
        }

        if wanted == 0 {
            for c in cops {
                c.sirenOn = false
                if hypot(c.x - playerX, c.z - playerZ) > 130 { c.dead = true; c.rig.root.removeFromParentNode() }
            }
            bustedTimer = 0
            return
        }

        let minDist = cops.map { hypot($0.x - playerX, $0.z - playerZ) }.min() ?? 999
        if minDist > 105 {
            evadeTimer += dt
            if evadeTimer >= 12.5 {
                let bonus = wanted * 250
                wanted = 0; heat = 0; evadeTimer = 0; cash += bonus
                showToast("ESCAPED LCPD! EVASION BONUS +$\(bonus)")
                AudioEngine.shared.playChime()
            }
        } else {
            evadeTimer = max(0, evadeTimer - dt * 1.5)
        }

        let pSpd = playerVehicle.map { hypot($0.vx, $0.vz) } ?? hypot(playerVX, playerVZ)
        if minDist < 10.5 && pSpd < 3.2 && respawnLock <= 0 {
            bustedTimer += dt
            if bustedTimer > 3.2 { triggerRespawn(title: "BUSTED", sub: "Bailed from LCPD Precinct (-$250)", hex: 0x4EA8FF, fine: 250) }
        } else {
            bustedTimer = max(0, bustedTimer - dt * 2)
        }
    }

    private func triggerRespawn(title: String, sub: String, hex: UInt, fine: Int) {
        respawnLock = 3.2
        cash = max(0, cash - fine)
        wanted = 0; heat = 0; evadeTimer = 0; bustedTimer = 0
        activeMission = nil
        showBanner(title: title, subtitle: sub, accentHex: hex, duration: 2.8)
        AudioEngine.shared.playFail()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.playerVehicle = nil
            self.playerRig.root.isHidden = false
            self.playerHP = 100; self.playerArmor = 100
            self.playerX = 100; self.playerY = 0.2; self.playerZ = -30
            self.playerVX = 0; self.playerVY = 0; self.playerVZ = 0
            _ = self.spawnVehicle(type: .supercar, x: 94.2, z: -32, yaw: .pi, role: .parked, color: WorldConfig.carPalette[0])
        }
    }

    // MARK: - Story Missions

    private func startMission(_ idx: Int) {
        let mIdx = idx % 4
        if mIdx == 0 {
            activeMission = ActiveMission(
                idx: 0, title: "MISSION 1 · OCEAN DRIVE RUN",
                objective: "Checkpoint 1/7 — Follow the golden pillar!",
                timer: 85, reward: 2500, stage: "race",
                checkpoints: [(90,-150), (90,-210), (-10,-210), (-10,-110), (90,-10), (90,90), (90,190)]
            )
        } else if mIdx == 1 {
            activeMission = ActiveMission(
                idx: 1, title: "MISSION 2 · HOT CONTRABAND",
                objective: "Collect the Syndicate briefcase at Downtown Palm Plaza",
                timer: 110, reward: 5000, stage: "pickup",
                pickup: (-60, -60), dropoff: (-10, 190)
            )
        } else if mIdx == 2 {
            let t1 = spawnVehicle(type: .muscle, x: -110, z: -110, yaw: 0, role: .target, color: .systemRed)
            let t2 = spawnVehicle(type: .muscle, x: 90, z: 90, yaw: .pi, role: .target, color: .systemRed)
            let t3 = spawnVehicle(type: .muscle, x: -10, z: 190, yaw: .pi * 0.5, role: .target, color: .systemRed)
            [t1, t2, t3].forEach { $0.hp = 95; $0.maxHp = 95 }
            activeMission = ActiveMission(
                idx: 2, title: "MISSION 3 · RIVAL TAKEDOWN",
                objective: "Wreck all 3 red Syndicate muscle cars (0/3)",
                timer: 140, reward: 7500, stage: "takedown",
                targets: [t1, t2, t3]
            )
        } else {
            activeMission = ActiveMission(
                idx: 3, title: "MISSION 4 · THE LEONIDA SCORE",
                objective: "Hit the Downtown Vault & escape to Vice Beach Pier!",
                timer: 135, reward: 15000, stage: "vault",
                pickup: (-10, 90), dropoff: (222, -10)
            )
        }
        AudioEngine.shared.playChime()
        showToast(activeMission?.title ?? "")
    }

    private func stepMissions(dt: Float) {
        if var m = activeMission {
            m.timer -= dt
            if m.timer <= 0 {
                activeMission = nil
                showBanner(title: "MISSION FAILED", subtitle: "Out of time — tap Mission to retry", accentHex: 0xFF5E5E)
                AudioEngine.shared.playFail()
                return
            }
            if m.stage == "race" {
                let cp = m.checkpoints[m.cpIdx]
                m.objective = "Checkpoint \(m.cpIdx + 1)/\(m.checkpoints.count) — Follow the golden pillar!"
                if hypot(playerX - cp.0, playerZ - cp.1) < 8.5 {
                    AudioEngine.shared.playChime()
                    m.cpIdx += 1
                    if m.cpIdx >= m.checkpoints.count { completeMission(m); return }
                }
            } else if m.stage == "pickup" || m.stage == "vault", let pk = m.pickup {
                if hypot(playerX - pk.0, playerZ - pk.1) < 7.0 {
                    AudioEngine.shared.playChime()
                    let stars = m.stage == "vault" ? 3 : 2
                    wanted = max(wanted, stars); heat = max(heat, Float(stars * 90)); evadeTimer = 0
                    m.stage = "deliver"
                    m.objective = m.idx == 3 ? "LCPD AMBUSH! Escape to Vice Beach Pier!" : "2-Star Ambush! Deliver to Marina Safehouse!"
                    showToast("LCPD ALERTED — FLOOR IT!")
                }
            } else if m.stage == "deliver", let dr = m.dropoff {
                if hypot(playerX - dr.0, playerZ - dr.1) < 8.5 { completeMission(m); return }
            } else if m.stage == "takedown" {
                let killed = m.targets.filter { $0.dead }.count
                m.objective = "Wreck the 3 red Syndicate muscle cars (\(killed)/3)"
                if killed >= m.targets.count { completeMission(m); return }
            }
            activeMission = m
        } else {
            let b = missionBeacons[nextMissionIdx % 4]
            if hypot(playerX - b.0, playerZ - b.1) < 5.5 { startMission(nextMissionIdx) }
        }

        // Position 3D Glowing Beacon Pillar
        if let wp = currentWaypoint() {
            beaconNode.isHidden = false
            beaconNode.position = SCNVector3(wp.x, 0.08, wp.z)
            let s: Float = 1.0 + sin(simTime * 5) * 0.10
            beaconNode.scale = SCNVector3(s, 1, s)
        } else {
            beaconNode.isHidden = true
        }
    }

    private func completeMission(_ m: ActiveMission) {
        cash += m.reward
        nextMissionIdx = (m.idx + 1) % 4
        activeMission = nil
        AudioEngine.shared.playChime()
        showBanner(title: "MISSION PASSED!", subtitle: "\(m.title) · +$\(m.reward)", accentHex: 0xFFCA63, duration: 3.2)
    }

    private func currentWaypoint() -> (x: Float, z: Float, isMission: Bool)? {
        guard let m = activeMission else {
            let b = missionBeacons[nextMissionIdx % 4]
            return (b.0, b.1, false)
        }
        if m.stage == "race" { let cp = m.checkpoints[m.cpIdx]; return (cp.0, cp.1, true) }
        if (m.stage == "pickup" || m.stage == "vault"), let pk = m.pickup { return (pk.0, pk.1, true) }
        if m.stage == "deliver", let dr = m.dropoff { return (dr.0, dr.1, true) }
        if m.stage == "takedown", let t = m.targets.first(where: { !$0.dead }) { return (t.x, t.z, true) }
        return nil
    }

    // MARK: - Dynamic Lighting, Camera & HUD Sync

    private func updateDynamicLights() {
        let nf = hud.timeOfDay.nightFactor
        // Keep shadow frustum centered near player
        sunNode.position = SCNVector3(playerX, 0, playerZ)

        if let pv = playerVehicle, !pv.dead, nf > 0.1 {
            let fx = sin(pv.yaw), fz = cos(pv.yaw)
            headlightNode.position = SCNVector3(pv.x + fx * 2.2, pv.y + 1.1, pv.z + fz * 2.2)
            headlightNode.look(at: SCNVector3(pv.x + fx * 24, pv.y + 0.1, pv.z + fz * 24))
            headlightNode.light?.intensity = CGFloat(1400 + nf * 1800)
        } else {
            headlightNode.light?.intensity = 0
        }

        if let cop = vehicles.filter({ $0.sirenOn && !$0.dead }).min(by: { hypot($0.x - playerX, $0.z - playerZ) < hypot($1.x - playerX, $1.z - playerZ) }) {
            let isRed = sin(simTime * 18 + Float(cop.id) * 3) > 0
            sirenLightNode.position = SCNVector3(cop.x, cop.y + 2.4, cop.z)
            sirenLightNode.light?.color = isRed ? .systemRed : .systemBlue
            sirenLightNode.light?.intensity = 2200
        } else {
            sirenLightNode.light?.intensity = 0
        }
    }

    private func updateCamera(viewportSize: CGSize) {
        let isPortrait = viewportSize.height > viewportSize.width
        let baseFov: CGFloat = isPortrait ? 72 : 58

        if !hud.isStarted {
            let a = simTime * 0.11
            cameraNode.position = SCNVector3(115 + cos(a) * 58, 26 + sin(a * 0.7) * 5, -25 + sin(a) * 65)
            cameraNode.look(at: SCNVector3(60, 12, -25))
            cameraNode.camera?.fieldOfView = baseFov
            return
        }

        var cx: Float, cy: Float, cz: Float
        var lx: Float, ly: Float, lz: Float

        if let v = playerVehicle {
            let spd = hypot(v.vx, v.vz)
            let sf = max(0, min(1, (spd - 32) / 40))
            cameraNode.camera?.fieldOfView = baseFov + CGFloat(sf * 14)
            let yaw = camYaw + camOrbitOffset
            let fx = sin(yaw), fz = cos(yaw)
            if hud.cameraMode == .hood {
                cx = v.x + sin(v.yaw) * 0.9; cy = v.y + 1.55; cz = v.z + cos(v.yaw) * 0.9
                lx = cx + sin(v.yaw) * 20; ly = cy - 0.5; lz = cz + cos(v.yaw) * 20
            } else {
                let dist: Float = (hud.cameraMode == .cinematic ? 11.8 : 7.6 + sf * 1.4) + (isPortrait ? 1.2 : 0)
                let height: Float = hud.cameraMode == .cinematic ? 4.4 : 2.85 + camPitch * 3.0
                cx = v.x - fx * dist; cy = v.y + height; cz = v.z - fz * dist
                lx = v.x + fx * 6; ly = v.y + 1.25; lz = v.z + fz * 6
            }
        } else {
            cameraNode.camera?.fieldOfView = baseFov
            let fx = sin(camYaw), fz = cos(camYaw)
            let rx = cos(camYaw), rz = -sin(camYaw)
            cx = playerX - fx * 4.6 - rx * 0.55
            cy = playerY + 2.3 + camPitch * 2.2
            cz = playerZ - fz * 4.6 - rz * 0.55
            lx = playerX + fx * 12
            ly = playerY + 1.5 - camPitch * 2.5
            lz = playerZ + fz * 12
        }

        if camShake > 0.005 {
            cx += (Float.random(in: -0.5...0.5)) * camShake * 0.9
            cy += (Float.random(in: -0.5...0.5)) * camShake * 0.6
            cz += (Float.random(in: -0.5...0.5)) * camShake * 0.9
        }
        cameraNode.position = SCNVector3(cx, cy, cz)
        cameraNode.look(at: SCNVector3(lx, ly, lz))
    }

    private func syncHUD() {
        let v = playerVehicle
        let mph = v.map { Int(hypot($0.vx, $0.vz) * 2.35) } ?? 0
        let gear = mph < 2 ? "N" : "\(min(6, 1 + mph / 24))"
        var nearPrompt: String? = nil
        var nearCar = false
        if v == nil {
            if let nearest = vehicles.filter({ !$0.dead && hypot($0.x - playerX, $0.z - playerZ) < 5.6 })
                .min(by: { hypot($0.x - playerX, $0.z - playerZ) < hypot($1.x - playerX, $1.z - playerZ) }) {
                nearCar = true
                let verb = (nearest.role == .traffic || nearest.role == .police) ? "Hijack" : "Enter"
                nearPrompt = "Tap CAR to \(verb) \(nearest.type.displayName)"
            }
        } else if bustedTimer > 0.3 {
            nearPrompt = "LCPD MOVING IN — FLOOR IT!"
        } else if hypot(playerX - WorldConfig.payNSprayX, playerZ - WorldConfig.payNSprayZ) < 22 {
            nearPrompt = "Drive into Pay 'n' Spray to repair & clear heat"
        }

        var blips: [MinimapBlip] = []
        let flash = sin(simTime * 16) > 0
        for veh in vehicles where !veh.dead && veh !== v {
            if veh.role == .police {
                blips.append(MinimapBlip(id: veh.id, x: veh.x, z: veh.z, kind: flash ? .policeRed : .policeBlue))
            } else if veh.role == .target {
                blips.append(MinimapBlip(id: veh.id, x: veh.x, z: veh.z, kind: .target))
            } else if veh.role == .parked {
                blips.append(MinimapBlip(id: veh.id, x: veh.x, z: veh.z, kind: .parked))
            }
        }
        for (i, st) in worldData.stashes.enumerated() where !st.collected {
            blips.append(MinimapBlip(id: 9000 + i, x: st.x, z: st.z, kind: .stash))
        }

        let wp = currentWaypoint()
        let mTitle = activeMission?.title
        let mObj = activeMission?.objective ?? ""
        let mSec = max(0, Int(ceil(activeMission?.timer ?? 0)))
        let mTime = String(format: "%02d:%02d", mSec / 60, mSec % 60)
        let wSpec = kWeapons[weaponIdx]
        let ammoTxt = ammoCounts[weaponIdx] < 0 ? "∞" : "\(ammoCounts[weaponIdx])"

        DispatchQueue.main.async {
            self.hud.cash = self.cash
            self.hud.wantedStars = self.wanted
            self.hud.isEvadingPolice = self.evadeTimer > 0.6
            self.hud.playerHP = self.playerHP
            self.hud.playerArmor = self.playerArmor
            self.hud.district = WorldConfig.district(x: self.playerX, z: self.playerZ)
            self.hud.inVehicle = (v != nil)
            self.hud.speedMPH = mph
            self.hud.gearText = gear
            if let v {
                self.hud.vehicleName = v.type.displayName
                self.hud.nitroFraction = max(0, min(1, v.nitro / 100))
                self.hud.vehicleHPFraction = max(0, min(1, v.hp / v.maxHp))
            }
            self.hud.weaponName = wSpec.name
            self.hud.weaponAmmoText = ammoTxt
            self.hud.nearVehiclePrompt = nearPrompt
            self.hud.nearVehicleHighlight = nearCar
            self.hud.activeMissionTitle = mTitle
            self.hud.activeMissionObjective = mObj
            self.hud.activeMissionTimeText = mTime
            self.hud.playerX = self.playerX
            self.hud.playerZ = self.playerZ
            self.hud.cameraYaw = self.camYaw
            self.hud.waypoint = wp
            self.hud.blips = blips
        }
    }

    private func wrapAngle(_ a: Float) -> Float {
        var r = a
        while r > .pi { r -= .pi * 2 }
        while r < -.pi { r += .pi * 2 }
        return r
    }
}
