import SwiftUI
import SceneKit

/// Metal-backed SceneKit view with built-in single-finger swipe camera look.
final class CameraSwipeSCNView: SCNView {
    weak var touchBridge: TouchInputState?
    private var camTouch: UITouch?
    private var lastPoint: CGPoint = .zero

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if camTouch == nil, let t = touches.first {
            camTouch = t
            lastPoint = t.location(in: self)
            touchBridge?.isDraggingCamera = true
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesMoved(touches, with: event)
        guard let t = camTouch, touches.contains(t) else { return }
        let pt = t.location(in: self)
        touchBridge?.cameraDeltaX += Float(pt.x - lastPoint.x)
        touchBridge?.cameraDeltaY += Float(pt.y - lastPoint.y)
        lastPoint = pt
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        if let t = camTouch, touches.contains(t) {
            camTouch = nil
            touchBridge?.isDraggingCamera = false
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        if let t = camTouch, touches.contains(t) {
            camTouch = nil
            touchBridge?.isDraggingCamera = false
        }
    }
}

struct SceneViewContainer: UIViewRepresentable {
    let controller: GameController

    func makeUIView(context: Context) -> CameraSwipeSCNView {
        let view = CameraSwipeSCNView(frame: .zero, options: [
            SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue
        ])
        view.scene = controller.scene
        view.delegate = controller
        view.touchBridge = controller.touch
        view.isPlaying = true
        view.loops = true
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.isMultipleTouchEnabled = true
        view.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1)
        return view
    }

    func updateUIView(_ uiView: CameraSwipeSCNView, context: Context) {
        uiView.antialiasingMode = controller.hud.quality == .performance ? .none : .multisampling4X
    }
}
