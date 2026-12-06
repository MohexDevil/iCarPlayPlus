# iCarPlay+ — 0.0.2 (native CarPlay prototype)

Free, open-source IPTV and phone browser. Video is intended only for parked vehicles.

- Native CarPlay IPTV browsing using CPTemplateApplicationScene, CPListTemplate and the iOS 27 CPPlaybackConfiguration video presentation.
- Import M3U on iPhone first; locally stored channels populate CarPlay. System controls playback availability and driving restrictions.
- Phone retains WKWebView, AVPlayer and AirPlay picker. No arbitrary browser or screen mirroring in native CarPlay; those features are not implemented there.
- Requires a compatible vehicle, iOS 27+ and an Apple-authorized provisioning profile for com.apple.developer.carplay-video. A free SideStore signature does not grant this permission. The unsigned IPA does not contain a valid signed entitlement; the configuration file is for authorized signing only.
- No subscriptions, paid services or advertising. No private scene roles or security bypasses.
- Build 1 remains at commit 7809fa17.

## Build
GitHub Actions > Build unsigned IPA. Requires iOS 27 SDK. Download the resulting ZIP and extract the unsigned IPA. Standard signing permits testing the phone UI; native CarPlay requires separately approved signing. Compilation is not a device or CarPlay validation.

References:
https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development
https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.carplay-video
https://developer.apple.com/videos/play/wwdc2026/212/
