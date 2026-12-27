# Vice Leonida — Native iOS (Swift + SceneKit / Metal + SwiftUI)

A native iOS open-world 3D Vice City / Leonida–inspired action sandbox built with **Swift**, **SceneKit (Metal)**, **Metal Shader Modifiers**, **SwiftUI**, **UIKit multi-touch controls**, and **AVAudioEngine** — zero external assets or third-party dependencies.

## Features
- **Native Apple Metal PBR Engine**: SceneKit `preferredRenderingAPI = .metal`, HDR bloom, 2048×2048 / 1024×1024 PCF soft shadows, clearcoat metallic car paint, procedural PBR road puddle roughness & glowing skyscraper window emission maps, and custom Metal vertex/surface ocean wave shaders.
- **Open-World Leonida Bay**: Ocean Drive Art Deco hotels, Vice Beach & wooden ocean pier, Downtown skyscrapers & Palm Plaza fountain, Sunset Strip with a working **Pay 'n' Spray** garage, Vice Marina container docks, 90+ palm trees, 4 glowing Stunt Jump Ramps, destructible street props, and 8 hidden cash briefcases.
- **Vehicles, On-Foot Action & Living City**:
  - 6 drivable vehicles (`Cheetah GT`, `Stallion V8`, `Solstice Spider`, `LCPD Enforcer`, `Bison 4x4`, `Mule Van`) with arcade-sim drift, nitro boost, suspension pitch/roll, and vehicle damage.
  - Seamless enter/exit & carjacking, third-person on-foot exploration, 3 weapons (`Fists`, `Vice 9mm`, `Neon SMG`), NPC traffic, pedestrians, and a **5-Star LCPD police chase system**.
  - 4 handcrafted story missions (*Ocean Drive Run*, *Hot Contraband*, *Rival Takedown*, *The Leonida Score*).
- **Built for iPhone**: True UIKit multi-touch dual-thumb controls (left analog joystick + context-aware Driving/On-Foot right pedals + simultaneous swipe-to-look camera), live rotating SwiftUI radar minimap, Core Haptics, and real-time procedural `AVAudioEngine` synth & Vice FM radio.

## How to Run on Your iPhone (Xcode)
1. Open `ViceLeonida.xcodeproj` in **Xcode 15 or 16** on macOS.
2. Select the **ViceLeonida** target → **Signing & Capabilities** → pick your Apple ID **Team** (and optionally customize the Bundle Identifier, e.g. `com.yourname.viceleonida`).
3. Plug in your iPhone (or choose an iOS Simulator), select your device in the toolbar, and press **Cmd + R** to build and play.
   - *(Tip: On your iPhone, if running with a free Apple ID for the first time, go to **Settings → General → VPN & Device Management** to trust your developer certificate.)*

## Controls
- **Left Analog Stick**: Steer (in car) / Move & auto-sprint (on foot)
- **Right Pedals (Driving)**: `GAS`, `BRK`, `DRIFT`, `NITRO`
- **Right Pedals (On Foot)**: `FIRE`, `JUMP`, `WEP`, `CAR` (lights up green near a vehicle)
- **Swipe Anywhere on Screen**: Orbit camera / aim
- **Top Toolbar**: `Exit`/`Car`, Time of Day (`Sunset`/`Noon`/`Midnight`), `Cam`, `FM` (Vice FM Radio), `Job` (Mission), `?` (Help & Spawn Supercar)
