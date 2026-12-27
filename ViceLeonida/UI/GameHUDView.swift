import SwiftUI

/// Native SwiftUI HUD, Title Screen, Mission Bar, Banners & Controls Sheet.
struct GameHUDView: View {
    @ObservedObject var hud: GameHUDModel
    let controller: GameController

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let radarSize: CGFloat = isLandscape ? 88 : 106

            ZStack {
                if hud.isStarted {
                    // Top-Left Rotating Radar Minimap & Vitals
                    VStack {
                        HStack(alignment: .top) {
                            MinimapView(hud: hud, size: radarSize)
                            Spacer()
                            topRightHUD
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)

                    // Top-Center Mission Bar & Toast
                    VStack(spacing: 6) {
                        if let mTitle = hud.activeMissionTitle {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(red: 1, green: 0.75, blue: 0.23))
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(mTitle)
                                        .font(.system(size: 10, weight: .black))
                                        .foregroundColor(Color(red: 1, green: 0.80, blue: 0.38))
                                    Text(hud.activeMissionObjective)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                }
                                Text(hud.activeMissionTimeText)
                                    .font(.system(size: 14, weight: .black, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.leading, 6)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color(red: 1, green: 0.78, blue: 0.36).opacity(0.45), lineWidth: 1))
                        }

                        if let toast = hud.toastText {
                            Text(toast)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color(red: 1, green: 0.89, blue: 0.72))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        Spacer()
                    }
                    .padding(.top, isLandscape ? 8 : 138)
                    .padding(.horizontal, isLandscape ? 120 : 18)
                    .allowsHitTesting(false)

                    // Center On-Foot Crosshair
                    if !hud.inVehicle && !hud.isPaused {
                        ZStack {
                            Rectangle().fill(Color.white).frame(width: 2, height: 16)
                            Rectangle().fill(Color.white).frame(width: 16, height: 2)
                        }
                        .shadow(color: .black, radius: 2)
                        .allowsHitTesting(false)
                    }

                    // Bottom-Center Speedometer & Contextual Prompt
                    VStack(spacing: 6) {
                        Spacer()
                        if let prompt = hud.nearVehiclePrompt {
                            Text(prompt)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color(red: 1, green: 0.76, blue: 0.45).opacity(0.45), lineWidth: 1))
                        }
                        if hud.inVehicle {
                            speedometerCard
                        }
                    }
                    .padding(.bottom, isLandscape ? 14 : 162)
                    .allowsHitTesting(false)

                    // Dramatic Center Banner (MISSION PASSED / STUNT BONUS / WASTED / BUSTED)
                    if let b = hud.banner {
                        VStack(spacing: 6) {
                            Text(b.title)
                                .font(.system(size: isLandscape ? 40 : 34, weight: .black))
                                .tracking(2)
                                .foregroundColor(Color(hex: b.accentHex))
                                .shadow(color: .black, radius: 10)
                            Text(b.subtitle)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .background(
                            LinearGradient(colors: [.clear, .black.opacity(0.86), .black.opacity(0.86), .clear], startPoint: .leading, endPoint: .trailing)
                        )
                        .allowsHitTesting(false)
                    }
                } else {
                    titleOverlay(isLandscape: isLandscape)
                }
            }
        }
        .sheet(isPresented: $hud.showHelp, onDismiss: { hud.isPaused = false }) {
            ControlsHelpSheet(controller: controller, hud: hud)
        }
    }

    private var topRightHUD: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 5) {
                toolbarBtn(hud.inVehicle ? "Exit" : "Car") { controller.toggleVehicle() }
                toolbarBtn(hud.timeOfDay.label) { controller.cycleTimeOfDay() }
                toolbarBtn("Cam") { controller.cycleCamera() }
                toolbarBtn("FM") { controller.cycleRadio() }
                toolbarBtn("Job") { controller.startOrTrackMission() }
                toolbarBtn("?") { hud.isPaused = true; hud.showHelp = true }
            }

            // Wanted Stars
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Text("★")
                        .font(.system(size: 17, weight: .black))
                        .foregroundColor(i < hud.wantedStars
                            ? (hud.isEvadingPolice ? Color.cyan : Color(red: 1.0, green: 0.72, blue: 0.19))
                            : Color.white.opacity(0.18))
                        .shadow(color: .black.opacity(0.8), radius: 3)
                }
            }

            Text("$\(hud.cash)")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Color(red: 0.47, green: 0.95, blue: 0.63))
                .shadow(color: .black.opacity(0.85), radius: 4)

            HStack(spacing: 6) {
                Text(hud.weaponName)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color(red: 1, green: 0.82, blue: 0.54))
                Text(hud.weaponAmmoText)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            Text(hud.district)
                .font(.system(size: 10, weight: .heavy))
                .tracking(1.4)
                .foregroundColor(Color(red: 1, green: 0.89, blue: 0.78))
                .shadow(color: .black, radius: 3)
        }
    }

    private func toolbarBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.white.opacity(0.16), lineWidth: 1))
        }
    }

    private var speedometerCard: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(hud.speedMPH)")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                Text("MPH · \(hud.gearText)")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundColor(Color(red: 1, green: 0.61, blue: 0.43))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(hud.vehicleName)
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.white.opacity(0.82))
                ProgressView(value: Double(hud.nitroFraction))
                    .tint(Color(red: 1, green: 0.75, blue: 0.25))
                    .frame(width: 68)
                ProgressView(value: Double(hud.vehicleHPFraction))
                    .tint(hud.vehicleHPFraction > 0.4 ? .green : (hud.vehicleHPFraction > 0.2 ? .yellow : .red))
                    .frame(width: 68)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    private func titleOverlay(isLandscape: Bool) -> some View {
        ZStack(alignment: .leading) {
            LinearGradient(
                colors: [Color.black.opacity(0.84), Color.black.opacity(0.45), Color.black.opacity(0.10)],
                startPoint: .leading, endPoint: .trailing
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: isLandscape ? 10 : 16) {
                    Text("LEONIDA BAY · NATIVE METAL 3D")
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(2.5)
                        .foregroundColor(Color(red: 1, green: 0.61, blue: 0.43))

                    Text("VICE\nLEONIDA")
                        .font(.system(size: isLandscape ? 44 : 56, weight: .black))
                        .lineSpacing(-6)
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.75), radius: 14)

                    if !isLandscape {
                        Text("Cruise neon-lit Ocean Drive at golden sunset, hijack supercars, trigger 5-star LCPD chases, hit stunt jumps, and run four coastal crime missions — powered natively by Apple Metal & SceneKit PBR.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.86))
                    }

                    HStack(spacing: 8) {
                        Text("GRAPHICS")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.65))
                        ForEach(GraphicsQuality.allCases) { q in
                            Button(q.rawValue) { controller.applyQuality(q) }
                                .font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(hud.quality == q ? Color(red: 1, green: 0.49, blue: 0.28) : Color.white.opacity(0.10),
                                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .foregroundColor(hud.quality == q ? .black : .white)
                        }
                    }

                    Button(action: { controller.startGame() }) {
                        Text("ENTER VICE LEONIDA")
                            .font(.system(size: 16, weight: .black))
                            .tracking(1.4)
                            .foregroundColor(Color(red: 0.08, green: 0.06, blue: 0.04))
                            .frame(maxWidth: isLandscape ? 280 : .infinity)
                            .padding(.vertical, 15)
                            .background(
                                LinearGradient(colors: [Color(red: 1, green: 0.49, blue: 0.28), Color(red: 1, green: 0.75, blue: 0.23)],
                                               startPoint: .leading, endPoint: .trailing),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .shadow(color: Color(red: 1, green: 0.5, blue: 0.28).opacity(0.45), radius: 12, y: 5)
                    }

                    Text("Left Stick: Steer / Move · Right Pedals: Gas, Drift, Nitro, Fire · Swipe Screen: Look Around")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.70))
                }
                .padding(.horizontal, 24)
                .padding(.vertical, isLandscape ? 16 : 36)
                .frame(maxWidth: 460, alignment: .leading)
            }
        }
    }
}

private struct ControlsHelpSheet: View {
    let controller: GameController
    @ObservedObject var hud: GameHUDModel

    var body: some View {
        NavigationView {
            List {
                Section("Controls") {
                    LabeledContent("Steer / Walk", value: "Left Analog Stick")
                    LabeledContent("Drive / Drift / Nitro", value: "GAS · BRK · DRIFT · NITRO")
                    LabeledContent("Shoot / Jump / Weapons", value: "FIRE · JUMP · WEP")
                    LabeledContent("Enter / Hijack Car", value: "CAR button (or Exit in toolbar)")
                    LabeledContent("Camera Orbit / Aim", value: "Swipe anywhere on 3D view")
                }
                Section("Quick Actions") {
                    Button("Deliver Fresh Supercar Nearby") {
                        controller.spawnSupercarNearby()
                        hud.showHelp = false; hud.isPaused = false
                    }
                    Button("Start / Track Story Mission") {
                        controller.startOrTrackMission()
                        hud.showHelp = false; hud.isPaused = false
                    }
                }
                Section("Vice Leonida Tips") {
                    Text("Pay 'n' Spray (Green P on Radar): Drive inside to repair your car, get fresh metallic paint, and instantly clear your Wanted Level ($200).")
                    Text("Golden Pillars (M / ★): Drive into mission beacons or tap Job to launch the 4-mission coastal story arc. Hit glowing cyan Stunt Ramps for air bonuses!")
                }
            }
            .navigationTitle("Vice Leonida")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Resume") { hud.showHelp = false; hud.isPaused = false }
                }
            }
        }
    }
}

private extension Color {
    init(hex: UInt) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }
}
