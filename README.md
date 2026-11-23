# AirRoom AR

A small iOS AR app: see the air in your room.

Built in Swift and SwiftUI. ARKit finds the floor, RealityKit
draws colored spheres for CO2 level (green under 800 ppm,
yellow 800-1000, red over 1000). Set ppm with a slider or pick
a preset. The presets are theoretical example values, not
measurements:

- **Fresh Room 386 ppm** (theoretical)
- **Good Room 650 ppm** (theoretical)
- **Classroom 1,275 ppm** (theoretical)

1 sphere is about 25 ppm (capped at 60) so the room stays readable.

![AirRoom AR running on an iPhone: green spheres anchored above a rug](IMG_1974.PNG)

## How it works
- **ARKit**: world tracking follows the phone in the room and
  horizontal plane detection finds the floor.
- **RealityKit**: an anchor is placed at the first floor plane
  found; sphere entities (mesh + color material) are attached
  to it, so they stay fixed as you walk around. Tap the floor
  to move the cloud.
- **SwiftUI**: the control screen (slider, presets, rating) and
  a `UIViewRepresentable` wrapper around RealityKit's `ARView`.

To change the level, tap Done, pick a new value, and open AR
again (the AR view reads the value when it opens).

## Run it
Xcode 27, iOS 26.0 or later. Needs a real iPhone or iPad with
a camera; the Simulator shows the controls but cannot do room AR.

My first Swift / RealityKit / ARKit project (Nov 2026), run on
an iPhone 16 Pro. Bugs hit and fixes: [NOTES.md](NOTES.md).

Next: read live room values instead of presets.
