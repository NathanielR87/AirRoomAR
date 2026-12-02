# Build notes: problems hit and how they were fixed

1. **App would not install on the simulator or phone.**
   Xcode 27's new project set the minimum iOS to 27.2, but the
   simulator ran 27.0 and my iPhone runs 26.6.2. Fix: lowered
   Minimum Deployments to iOS 26.0. Nothing in the code needs
   a newer iOS.

2. **Missing camera permission message.** The template has no
   camera usage text, and an AR app that opens the camera
   without one crashes. Fix: added Privacy - Camera Usage
   Description ("AirRoom AR uses the camera to place air
   particles in your room.").

3. **App installed but would not launch on the phone.** iOS
   needs Developer Mode turned on (Settings > Privacy &
   Security) and the free developer certificate trusted
   (Settings > General > VPN & Device Management). The trust
   entry only appeared after trying to open the app once.

4. **Simulator cannot test AR.** `ARWorldTrackingConfiguration.isSupported`
   is false in the Simulator, so it was only useful for
   checking the SwiftUI screen. The AR part was tested on the
   iPhone.

5. **Wrong comment about threads (fixed).** The first version
   said ARKit calls `session(_:didAdd:)` on a background queue.
   By default ARSession delivers delegate calls on the main
   queue. The rewrite relies on that and says so.

6. **Design choice: box orientation.** The room fill is a box
   around every surface outline. Measured in world axes, a room
   at an angle would get a box that is too big, so the box is
   turned to line up with the biggest wall before measuring.

7. **26 "walls" in a small bathroom, labels stacked on top of
   each other.** ARKit reports one real wall as several
   overlapping planes, especially glass, mirrors and shower
   doors, and every plane got its own number and label. Fix: a
   new plane facing the same way (within about 14 degrees) and
   within 15 cm of an existing surface joins it, and each
   surface shows one label, on its biggest piece.

8. **Design choice: avoid needless redraws.** ARKit sends plane
   updates many times per second. Writing the wall counts on
   every update would redraw the SwiftUI panel each time, so
   counts are only written when they actually change.

9. **Low vs high CO2 did not look different enough.** Particles
   proportional to total ppm made 650 and 2,000 ppm look only
   about 3x apart. Fix: particles show CO2 above outdoor air
   (ppm - 400), which matches the rebreathed-air idea and gives
   a much clearer difference.

10. **Signing stalled for minutes.** `codesign` was waiting on a
    macOS keychain prompt. Choosing "Always Allow" fixed it.

11. **Simulator was slow to open the AR screen.** Creating an
    ARView in the Simulator takes several seconds even though AR
    is not supported there; it is not a hang.
