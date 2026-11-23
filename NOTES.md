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

5. **Known wrong comment (not fixed yet).** A comment in
   `ARRoomView.swift` says ARKit calls `session(_:didAdd:)` on a
   background queue. By default ARSession delivers delegate
   calls on the main queue. The code still works because it
   dispatches to main anyway.
