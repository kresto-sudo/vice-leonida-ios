import SwiftUI
import UIKit

/// True multi-touch UIKit overlay hosting an analog left virtual joystick and
/// context-aware right action pedals (Driving vs. On-Foot), while passing all
/// empty screen areas directly through to the Metal SCNView for swipe-to-look camera control!
struct TouchControlsView: UIViewRepresentable {
    let controller: GameController
    let inVehicle: Bool
    let nearCarHighlight: Bool

    func makeUIView(context: Context) -> DualThumbOverlayView {
        let view = DualThumbOverlayView()
        view.controller = controller
        return view
    }

    func updateUIView(_ uiView: DualThumbOverlayView, context: Context) {
        uiView.setMode(inVehicle: inVehicle, nearCarHighlight: nearCarHighlight)
    }
}

final class DualThumbOverlayView: UIView {
    weak var controller: GameController?

    private let joyContainer = UIView()
    private let joyKnob = UIView()
    private let joyLabel = UILabel()
    private var joyTouch: UITouch?

    // Context action buttons
    private let driftBtn = ActionPadButton(title: "DRIFT", top: UIColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 0.80))
    private let nitroBtn = ActionPadButton(title: "NITRO", top: UIColor(red: 0.09, green: 0.73, blue: 0.88, alpha: 0.80))
    private let brakeBtn = ActionPadButton(title: "BRK",   top: UIColor(red: 0.92, green: 0.28, blue: 0.34, alpha: 0.80))
    private let gasBtn   = ActionPadButton(title: "GAS",   top: UIColor(red: 0.16, green: 0.78, blue: 0.44, alpha: 0.86))

    private let wepBtn   = ActionPadButton(title: "WEP",   top: UIColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 0.80))
    private let carBtn   = ActionPadButton(title: "CAR",   top: UIColor(red: 0.18, green: 0.22, blue: 0.32, alpha: 0.82))
    private let jumpBtn  = ActionPadButton(title: "JUMP",  top: UIColor(red: 0.09, green: 0.73, blue: 0.88, alpha: 0.80))
    private let fireBtn  = ActionPadButton(title: "FIRE",  top: UIColor(red: 1.00, green: 0.42, blue: 0.25, alpha: 0.88))

    private var activeButtonTouches: [UITouch: ActionPadButton] = [:]
    private var inVehicle = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        setupJoystick()
        [driftBtn, nitroBtn, brakeBtn, gasBtn, wepBtn, carBtn, jumpBtn, fireBtn].forEach {
            $0.isUserInteractionEnabled = false // handled cleanly via multi-touch on self
            addSubview($0)
        }
        setMode(inVehicle: true, nearCarHighlight: false)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupJoystick() {
        joyContainer.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.10, alpha: 0.56)
        joyContainer.layer.borderWidth = 2
        joyContainer.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        joyContainer.isUserInteractionEnabled = false
        addSubview(joyContainer)

        joyKnob.backgroundColor = UIColor(red: 1.0, green: 0.52, blue: 0.28, alpha: 0.92)
        joyKnob.layer.borderWidth = 2
        joyKnob.layer.borderColor = UIColor.white.withAlphaComponent(0.75).cgColor
        joyKnob.layer.shadowColor = UIColor(red: 1.0, green: 0.5, blue: 0.28, alpha: 1).cgColor
        joyKnob.layer.shadowOpacity = 0.55
        joyKnob.layer.shadowRadius = 8
        joyContainer.addSubview(joyKnob)

        joyLabel.text = "STEER"
        joyLabel.font = .systemFont(ofSize: 9, weight: .black)
        joyLabel.textColor = UIColor.white.withAlphaComponent(0.45)
        joyLabel.textAlignment = .center
        joyContainer.addSubview(joyLabel)
    }

    func setMode(inVehicle: Bool, nearCarHighlight: Bool) {
        self.inVehicle = inVehicle
        joyLabel.text = inVehicle ? "STEER" : "MOVE"
        [driftBtn, nitroBtn, brakeBtn, gasBtn].forEach { $0.isHidden = !inVehicle }
        [wepBtn, carBtn, jumpBtn, fireBtn].forEach { $0.isHidden = inVehicle }
        carBtn.setHighlight(nearCarHighlight)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let safe = safeAreaInsets
        let compact = bounds.height < 460
        let joySize: CGFloat = compact ? 114 : 128
        let knobSize: CGFloat = compact ? 48 : 54
        let padBottom: CGFloat = max(14, safe.bottom + 8)
        let padSide: CGFloat = max(14, safe.left + 8)

        joyContainer.frame = CGRect(x: padSide, y: bounds.height - padBottom - joySize, width: joySize, height: joySize)
        joyContainer.layer.cornerRadius = joySize * 0.5
        if joyTouch == nil {
            joyKnob.frame = CGRect(x: (joySize - knobSize) * 0.5, y: (joySize - knobSize) * 0.5, width: knobSize, height: knobSize)
        }
        joyKnob.layer.cornerRadius = knobSize * 0.5
        joyLabel.frame = CGRect(x: 0, y: joySize - 20, width: joySize, height: 14)

        let bw: CGFloat = compact ? 62 : 66
        let topH: CGFloat = compact ? 46 : 52
        let botH: CGFloat = compact ? 60 : 68
        let gap: CGFloat = 9
        let rx = bounds.width - max(14, safe.right + 8) - bw * 2 - gap
        let by = bounds.height - padBottom - botH
        let ty = by - gap - topH

        let topLeft = CGRect(x: rx, y: ty, width: bw, height: topH)
        let topRight = CGRect(x: rx + bw + gap, y: ty, width: bw, height: topH)
        let botLeft = CGRect(x: rx, y: by, width: bw, height: botH)
        let botRight = CGRect(x: rx + bw + gap, y: by, width: bw, height: botH)

        driftBtn.frame = topLeft; nitroBtn.frame = topRight
        brakeBtn.frame = botLeft; gasBtn.frame = botRight

        wepBtn.frame = topLeft; carBtn.frame = topRight
        jumpBtn.frame = botLeft; fireBtn.frame = botRight
    }

    private func visibleButtons() -> [ActionPadButton] {
        inVehicle ? [driftBtn, nitroBtn, brakeBtn, gasBtn] : [wepBtn, carBtn, jumpBtn, fireBtn]
    }

    /// Pass touches outside joystick and action buttons straight through to the 3D scene for camera swipe!
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if joyContainer.frame.insetBy(dx: -16, dy: -16).contains(point) { return self }
        for b in visibleButtons() where b.frame.insetBy(dx: -6, dy: -6).contains(point) { return self }
        return nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        AudioEngine.shared.startIfNeeded()
        for t in touches {
            let pt = t.location(in: self)
            if joyTouch == nil && joyContainer.frame.insetBy(dx: -18, dy: -18).contains(pt) {
                joyTouch = t
                updateJoystick(at: pt)
                continue
            }
            for b in visibleButtons() where b.frame.insetBy(dx: -6, dy: -6).contains(pt) {
                activeButtonTouches[t] = b
                b.setPressed(true)
                applyButtonPress(b, pressed: true)
                break
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            if t == joyTouch {
                updateJoystick(at: t.location(in: self))
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    private func endTouches(_ touches: Set<UITouch>) {
        for t in touches {
            if t == joyTouch {
                joyTouch = nil
                controller?.touch.joyX = 0
                controller?.touch.joyY = 0
                let s = joyContainer.bounds.width
                let ks = joyKnob.bounds.width
                UIView.animate(withDuration: 0.08) {
                    self.joyKnob.frame.origin = CGPoint(x: (s - ks) * 0.5, y: (s - ks) * 0.5)
                }
            }
            if let b = activeButtonTouches.removeValue(forKey: t) {
                b.setPressed(false)
                applyButtonPress(b, pressed: false)
            }
        }
    }

    private func updateJoystick(at pt: CGPoint) {
        let center = CGPoint(x: joyContainer.frame.midX, y: joyContainer.frame.midY)
        let maxR = joyContainer.bounds.width * 0.36
        var dx = pt.x - center.x
        var dy = pt.y - center.y
        let d = hypot(dx, dy)
        if d > maxR { dx = dx / d * maxR; dy = dy / d * maxR }
        controller?.touch.joyX = Float(max(-1, min(1, dx / maxR)))
        controller?.touch.joyY = Float(max(-1, min(1, dy / maxR)))
        let s = joyContainer.bounds.width
        let ks = joyKnob.bounds.width
        joyKnob.frame.origin = CGPoint(x: (s - ks) * 0.5 + dx, y: (s - ks) * 0.5 + dy)
    }

    private func applyButtonPress(_ btn: ActionPadButton, pressed: Bool) {
        guard let c = controller else { return }
        if btn === gasBtn { c.touch.gas = pressed }
        else if btn === brakeBtn { c.touch.brake = pressed }
        else if btn === driftBtn { c.touch.drift = pressed }
        else if btn === nitroBtn { c.touch.nitro = pressed }
        else if btn === fireBtn { c.touch.fire = pressed; if pressed { c.touch.justFired = true } }
        else if btn === jumpBtn { c.touch.jump = pressed }
        else if btn === carBtn && pressed { c.toggleVehicle() }
        else if btn === wepBtn && pressed { c.cycleWeapon() }
    }
}

private final class ActionPadButton: UIView {
    private let label = UILabel()
    private let baseColor: UIColor

    init(title: String, top: UIColor) {
        self.baseColor = top
        super.init(frame: .zero)
        backgroundColor = top
        layer.cornerRadius = 15
        layer.borderWidth = 1.5
        layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.4
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 3)

        label.text = title
        label.font = .systemFont(ofSize: 13, weight: .black)
        label.textColor = .white
        label.textAlignment = .center
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }

    func setPressed(_ pressed: Bool) {
        UIView.animate(withDuration: 0.06) {
            self.transform = pressed ? CGAffineTransform(scaleX: 0.91, y: 0.91) : .identity
            self.alpha = pressed ? 1.0 : 0.90
        }
    }

    func setHighlight(_ on: Bool) {
        backgroundColor = on ? UIColor(red: 0.16, green: 0.80, blue: 0.45, alpha: 0.92) : baseColor
        layer.borderColor = (on ? UIColor(red: 0.55, green: 1.0, blue: 0.72, alpha: 1) : UIColor.white.withAlphaComponent(0.32)).cgColor
    }
}
