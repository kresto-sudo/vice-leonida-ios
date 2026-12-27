import SwiftUI

/// Live rotating 2D radar minimap rendered natively via SwiftUI Canvas.
struct MinimapView: View {
    @ObservedObject var hud: GameHUDModel
    let size: CGFloat

    var body: some View {
        VStack(spacing: 5) {
            Canvas { ctx, canvasSize in
                let half = canvasSize.width * 0.5
                let scale: CGFloat = canvasSize.width / 176.0 * 0.62
                let px = CGFloat(hud.playerX)
                let pz = CGFloat(hud.playerZ)
                let rot = CGFloat(hud.cameraYaw) - .pi

                ctx.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(Color(red: 0.07, green: 0.09, blue: 0.15)))

                ctx.drawLayer { layer in
                    layer.translateBy(x: half, y: half)
                    layer.rotate(by: Angle(radians: rot))
                    layer.scaleBy(x: scale, y: scale)
                    layer.translateBy(x: -px, y: -pz)

                    // Ocean, Beach & Pier
                    layer.fill(Path(CGRect(x: 156, y: -420, width: 320, height: 840)), with: .color(Color(red: 0.05, green: 0.30, blue: 0.40)))
                    layer.fill(Path(CGRect(x: 114, y: -320, width: 45, height: 640)), with: .color(Color(red: 0.79, green: 0.70, blue: 0.52)))
                    layer.fill(Path(CGRect(x: 145, y: -15.5, width: 90, height: 11)), with: .color(Color(red: 0.48, green: 0.36, blue: 0.24)))

                    // Roads
                    let roadCol = Color(red: 0.22, green: 0.26, blue: 0.33)
                    for rx in WorldConfig.roadX {
                        layer.fill(Path(CGRect(x: CGFloat(rx) - 9, y: -245, width: 18, height: 470)), with: .color(roadCol))
                    }
                    for rz in WorldConfig.roadZ {
                        layer.fill(Path(CGRect(x: -230, y: CGFloat(rz) - 9, width: 340, height: 18)), with: .color(roadCol))
                    }

                    // Buildings
                    for b in hud.buildings2D {
                        let rect = CGRect(x: CGFloat(b.minX), y: CGFloat(b.minZ), width: CGFloat(b.maxX - b.minX), height: CGFloat(b.maxZ - b.minZ))
                        layer.fill(Path(rect), with: .color(b.isGarage ? Color(red: 0.12, green: 0.56, blue: 0.33) : Color(red: 0.13, green: 0.16, blue: 0.22)))
                    }

                    // Stunt Ramps
                    for rm in hud.ramps2D {
                        layer.fill(Path(CGRect(x: CGFloat(rm.x) - 4, y: CGFloat(rm.z) - 4, width: 8, height: 8)), with: .color(.cyan))
                    }

                    // Blips (Police, Targets, Cash, Parked Cars)
                    for blip in hud.blips {
                        let r: CGFloat
                        let col: Color
                        switch blip.kind {
                        case .policeRed: r = 6.2; col = .red
                        case .policeBlue: r = 6.2; col = .blue
                        case .target: r = 7.2; col = Color(red: 1, green: 0.18, blue: 0.30)
                        case .stash: r = 3.6; col = .yellow
                        case .parked: r = 2.6; col = Color.white.opacity(0.45)
                        }
                        let rect = CGRect(x: CGFloat(blip.x) - r, y: CGFloat(blip.z) - r, width: r * 2, height: r * 2)
                        layer.fill(Path(ellipseIn: rect), with: .color(col))
                    }
                }

                // Edge-clamped Pay 'n' Spray (P) & Mission Waypoint (M / ★)
                func drawMarker(wx: Float, wz: Float, color: Color, symbol: String) {
                    let dx = CGFloat(wx) - px, dz = CGFloat(wz) - pz
                    let cs = cos(rot), sn = sin(rot)
                    var rx = (dx * cs - dz * sn) * scale
                    var ry = (dx * sn + dz * cs) * scale
                    let d = hypot(rx, ry)
                    let maxR = half - 11
                    if d > maxR { rx = rx / d * maxR; ry = ry / d * maxR }
                    let pt = CGPoint(x: half + rx, y: half + ry)
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 7, y: pt.y - 7, width: 14, height: 14)), with: .color(color))
                    ctx.draw(Text(symbol).font(.system(size: 9, weight: .black)).foregroundColor(.black), at: pt)
                }

                drawMarker(wx: WorldConfig.payNSprayX, wz: WorldConfig.payNSprayZ, color: Color(red: 0.30, green: 0.89, blue: 0.54), symbol: "P")
                if let wp = hud.waypoint {
                    drawMarker(wx: wp.x, wz: wp.z, color: Color(red: 1.0, green: 0.78, blue: 0.24), symbol: wp.isMission ? "★" : "M")
                }

                // Center Player Heading Arrow
                var arrow = Path()
                arrow.move(to: CGPoint(x: half, y: half - 7))
                arrow.addLine(to: CGPoint(x: half + 5.5, y: half + 6))
                arrow.addLine(to: CGPoint(x: half, y: half + 3.2))
                arrow.addLine(to: CGPoint(x: half - 5.5, y: half + 6))
                arrow.closeSubpath()
                ctx.fill(arrow, with: .color(.white))
                ctx.stroke(arrow, with: .color(.black.opacity(0.8)), lineWidth: 1.2)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.24), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.45), radius: 8, y: 4)

            // Health & Armor Bars
            HStack(spacing: 5) {
                VitalBar(fraction: CGFloat(hud.playerHP / 100), colors: [Color(red: 0.15, green: 0.79, blue: 0.44), Color(red: 0.36, green: 0.94, blue: 0.61)])
                VitalBar(fraction: CGFloat(hud.playerArmor / 100), colors: [Color(red: 0.17, green: 0.56, blue: 1.0), Color(red: 0.38, green: 0.76, blue: 1.0)])
            }
            .frame(width: size)
        }
    }
}

private struct VitalBar: View {
    let fraction: CGFloat
    let colors: [Color]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.65))
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
            }
            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
        }
        .frame(height: 7)
    }
}
