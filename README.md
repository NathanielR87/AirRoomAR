# AirRoom AR

A small iOS AR app: see the CO2 in a room.

Scan a room with ARKit, fix up its walls, floor and ceiling, then
RealityKit fills the room with floating particles. The more CO2, the
more crowded the room looks. Built in Swift and SwiftUI.

| 1. Scan and fix the room | Fill at 675 ppm | Same room at 1,550 ppm |
|:---:|:---:|:---:|
| <img src="screenshots/step1-scan.jpg" width="250" alt="Scanning: walls, floor and ceiling shown as colored, numbered surfaces"> | <img src="screenshots/fill-675ppm.jpg" width="250" alt="Room filled with sparse green particles at 675 ppm"> | <img src="screenshots/fill-1550ppm.jpg" width="250" alt="Same view packed with red particles at 1,550 ppm"> |

## How it works

**Step 1: Scan and fix the room**
- ARKit plane detection finds the floor, walls and ceiling as you walk
  around. Each shows as a see-through, numbered surface: walls blue,
  floor orange, ceiling purple.
- ARKit often sees one wall as several overlapping pieces (glass and
  mirrors are worst). Pieces that face the same way and sit within
  15 cm of each other join into one surface automatically.
- Tap a surface to change its type, merge several surfaces into one,
  or delete it (for example a reflection or a table).

**Step 2: Fill**
- The surfaces hide. A box fitted to them, lined up with the biggest
  wall, fills with particles from RealityKit's particle emitter.
- Set CO2 with a slider, or play a **simulated** 30-minute classroom
  (one reading per minute, like real monitors; the numbers are made up).
- A dot size slider makes the particles easier to see.
- Color: green under 800 ppm, yellow 800-1000, red over 1000.

## What the particles mean

Particles show only the CO2 **above outdoor air (about 400 ppm)**, the
part people in the room breathed out. The count is proportional to
ppm - 400, so a 1,275 ppm room shows 3.5x the particles of a 650 ppm
room, the same ratio as their share of already-breathed air.

The screen also shows the rebreathed fraction, (ppm - 400) / 38,000,
using about 38,000 ppm CO2 in exhaled breath (Rudnick & Milton, 2003):
about 0.7% of each breath at 650 ppm and 2.3% at 1,275 ppm.

The overall particle scale is a visual choice, not physics. The
presets (386, 650 and 1,275 ppm) are theoretical example values.

## Limits
- The fill is a box, not the exact room shape. L-shaped rooms, or
  surfaces seen through a doorway, make it too big (delete those).
- Simulated data only; no live sensor connection yet.
- Ceiling detection uses ARKit plane classification (LiDAR devices).
  Without a ceiling the room height defaults to 2.4 m.

## Run it
Xcode 27, iOS 26.0 or later. Needs a real iPhone or iPad with a
camera; the Simulator shows the controls but cannot do room AR.
Tested on an iPhone 16 Pro.

The first version placed a sphere cloud on the floor
([screenshot](screenshots/v1-spheres.png)).

My first Swift / RealityKit / ARKit project (Nov-Dec 2026). Bugs hit
and fixes: [NOTES.md](NOTES.md).
