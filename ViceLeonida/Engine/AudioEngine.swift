import AVFoundation
import UIKit

/// Real-time procedural AVAudioEngine synthesizer (zero external audio files):
/// Engine RPM hum, tire drift screech, proximity police siren, Vice FM synthwave radio,
/// weapon/crash/chime SFX, plus tactile iPhone UIFeedbackGenerator haptics.
final class AudioEngine {
    static let shared = AudioEngine()

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var started = false

    // Thread-safe atomic-style synth parameters (written on main/sim, read on audio thread)
    private var engineFreq: Double = 55
    private var engineVol: Double = 0
    private var driftVol: Double = 0
    private var sirenVol: Double = 0
    private var sirenPhase: Double = 0
    private var engPhase1: Double = 0
    private var engPhase2: Double = 0
    private var radioPhase: Double = 0
    private var radioLeadPhase: Double = 0
    private var radioSampleCount: Int = 0
    private var radioStep: Int = 0

    // One-shot SFX impulse states
    private var shotEnv: Double = 0
    private var crashEnv: Double = 0
    private var chimeEnv: Double = 0
    private var chimeFreq: Double = 660
    private var chimePhase: Double = 0

    var radioStation: Int = 0 // 0 = WAVE 103, 1 = SUNSET CHILL, 2 = OFF
    var inVehicle: Bool = true

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    private init() {}

    func startIfNeeded() {
        guard !started else { return }
        started = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Audio session failure is non-fatal
        }

        let format = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = format.sampleRate > 0 ? format.sampleRate : 44100.0
        let bassSeq: [Double] = [55.0, 55.0, 65.41, 55.0, 73.42, 73.42, 65.41, 49.0]
        let arpSeq: [Double] = [220.0, 261.63, 329.63, 392.0, 329.63, 261.63, 293.66, 392.0]
        let chillSeq: [Double] = [146.83, 174.61, 220.0, 261.63, 196.0, 246.94, 293.66, 220.0]
        var noiseSeed: UInt32 = 987654321

        let src = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let dt = 1.0 / sampleRate
            let stepSamples = Int(sampleRate * (self.radioStation == 0 ? 0.145 : 0.22))

            for frame in 0..<Int(frameCount) {
                var sample: Double = 0.0

                // 1. Engine Dual Oscillator (warm low-passed saw + sub triangle)
                if self.engineVol > 0.002 {
                    self.engPhase1 += self.engineFreq * dt
                    if self.engPhase1 >= 1 { self.engPhase1 -= 1 }
                    self.engPhase2 += self.engineFreq * 2.01 * dt
                    if self.engPhase2 >= 1 { self.engPhase2 -= 1 }
                    let saw = (self.engPhase1 * 2 - 1) * 0.55
                    let tri = (abs(self.engPhase2 * 4 - 2) - 1) * 0.45
                    sample += (saw + tri) * self.engineVol * 0.22
                }

                // White noise generator for drift screech / gunshots / crash
                noiseSeed = noiseSeed &* 1664525 &+ 1013904223
                let noise = (Double(noiseSeed) / Double(UInt32.max)) * 2.0 - 1.0

                // 2. Tire Drift Screech
                if self.driftVol > 0.005 {
                    sample += noise * sin(Double(frame) * 0.18) * self.driftVol * 0.10
                }

                // 3. Police Siren Wail
                if self.sirenVol > 0.003 {
                    let wailHz = 640.0 + sin(Double(self.radioSampleCount) * dt * 5.2) * 260.0
                    self.sirenPhase += wailHz * dt
                    if self.sirenPhase >= 1 { self.sirenPhase -= 1 }
                    let tri = abs(self.sirenPhase * 4 - 2) - 1
                    sample += tri * self.sirenVol * 0.15
                }

                // 4. Vice FM Procedural Synthwave Radio (when in vehicle)
                self.radioSampleCount += 1
                if self.inVehicle && self.radioStation < 2 {
                    let localIdx = self.radioSampleCount % max(1, stepSamples)
                    if localIdx == 0 { self.radioStep &+= 1 }
                    let env = exp(-Double(localIdx) / (Double(stepSamples) * 0.45))
                    let bHz = self.radioStation == 0
                        ? bassSeq[(self.radioStep >> 1) % bassSeq.count]
                        : chillSeq[self.radioStep % chillSeq.count]
                    self.radioPhase += bHz * dt
                    if self.radioPhase >= 1 { self.radioPhase -= 1 }
                    let wave = self.radioStation == 0 ? (self.radioPhase * 2 - 1) : sin(self.radioPhase * .pi * 2)
                    sample += wave * env * 0.07

                    if self.radioStation == 0 {
                        let aHz = arpSeq[(self.radioStep >> 1) % arpSeq.count]
                        self.radioLeadPhase += aHz * dt
                        if self.radioLeadPhase >= 1 { self.radioLeadPhase -= 1 }
                        sample += (abs(self.radioLeadPhase * 4 - 2) - 1) * env * 0.032
                    }
                }

                // 5. One-shot SFX (Gunshot, Crash, Chime)
                if self.shotEnv > 0.002 {
                    sample += noise * self.shotEnv * 0.36
                    self.shotEnv *= 0.9982
                }
                if self.crashEnv > 0.002 {
                    sample += (noise * 0.6 + sin(Double(self.radioSampleCount) * 0.04) * 0.4) * self.crashEnv * 0.34
                    self.crashEnv *= 0.9991
                }
                if self.chimeEnv > 0.002 {
                    self.chimePhase += self.chimeFreq * dt
                    if self.chimePhase >= 1 { self.chimePhase -= 1 }
                    sample += sin(self.chimePhase * .pi * 2) * self.chimeEnv * 0.22
                    self.chimeEnv *= 0.9994
                }

                let clamped = Float(max(-0.85, min(0.85, sample)))
                for buf in abl {
                    let ptr = buf.mData?.assumingMemoryBound(to: Float.self)
                    ptr?[frame] = clamped
                }
            }
            return noErr
        }

        self.sourceNode = src
        engine.attach(src)
        engine.connect(src, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.72
        try? engine.start()
    }

    func updateContinuous(speed: Float, drifting: Bool, inCar: Bool, nearestCopDist: Float, wanted: Int) {
        self.inVehicle = inCar
        if inCar {
            let gearMod = speed.truncatingRemainder(dividingBy: 16) / 16
            engineFreq = Double(48 + speed * 2.1 + gearMod * 26)
            engineVol = Double(0.32 + min(speed / 70, 0.45))
            driftVol = drifting ? 0.85 : 0.0
        } else {
            engineVol = 0.0
            driftVol = 0.0
        }
        if wanted > 0 && nearestCopDist < 120 {
            sirenVol = Double(max(0, 1 - nearestCopDist / 120))
        } else {
            sirenVol = 0
        }
    }

    func playGunshot() {
        shotEnv = 1.0
        DispatchQueue.main.async { self.lightHaptic.impactOccurred(intensity: 0.8) }
    }

    func playCrash(magnitude: Float) {
        crashEnv = min(1.2, Double(magnitude))
        DispatchQueue.main.async { self.heavyHaptic.impactOccurred(intensity: CGFloat(min(1, magnitude))) }
    }

    func playChime() {
        chimeFreq = 659.25
        chimeEnv = 0.95
        DispatchQueue.main.async { self.notifyHaptic.notificationOccurred(.success) }
    }

    func playFail() {
        chimeFreq = 165.0
        chimeEnv = 1.0
        DispatchQueue.main.async { self.notifyHaptic.notificationOccurred(.error) }
    }

    func cycleRadio() -> String {
        radioStation = (radioStation + 1) % 3
        return ["WAVE 103", "SUNSET CHILL", "RADIO OFF"][radioStation]
    }
}
