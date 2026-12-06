# iCarPlay+ 0.0.3 — experimental
Free IPTV, browser and screen broadcast. Use video only while parked.

- Native video list through Apple's CarPlay templates; requires authorized video entitlement and compatible car.
- Browser offers Add video to CarPlay for direct compatible media. No arbitrary interactive browser inside the native template; browser remains on phone.
- ReplayKit broadcast extension produces rolling local H.264 fragmented MP4/HLS video (30 fps target, longest edge 960px, no audio capture, several seconds of latency). Select the screen-mirror row after starting the system broadcast. No internet server, no cross-app input, no DRM bypass.
- Shared App Group must be granted to both app and extension and match MirrorStorage.group. The signed bundle IDs must match the extension picker. SideStore may strip or change entitlements, and free signing cannot grant CarPlay video permission. Loopback HLS playback on the car and ReplayKit device behavior are unverified; a car's external playback may not support a loopback URL.
- Uses only system video availability and presentation; no private CarPlay window role or motion restriction override.
- References: Cafari Lite (MIT) and DashMirror (MIT) demonstrate the browser and ReplayKit approaches, but require Apple grants and undocumented window role; no upstream code copied. This implementation uses public API alternatives.
- Build 2 compilation fix: CPSessionConfigurationDelegate and disconnect callback.
- Build through Actions, unsigned IPA artifact, sign only with capabilities authorized for your account. No subscription or time limit from this app.
