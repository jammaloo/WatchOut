# WatchOut

WatchOut is a standalone Apple Watch app for tracking daily counts, like glasses of water, walks, or anything else you want to tally. Swipe between counters and tap anywhere on a counter page to add one. Swiping past either end wraps around. Counts reset at **4:00 a.m. local time**; your counters, names, and icons stay in place.

<p>
  <img src="screenshots/app.png" width="180" alt="WatchOut app showing a water-drop icon and a count of 12">
  <img src="screenshots/complication.png" width="180" alt="Modular Compact watch face with water, conversation, and reading counters in its rectangular complication">
</p>

*WatchOut app (left) and the Shuffle complication on Modular Compact (right), captured in the Apple Watch simulator with sample counts.*

In the app, tap **•••** to add, edit, or delete a counter. Choose from 254 SF Symbols or use a name. When you choose an icon, the optional name is still used in the settings list and by VoiceOver.

## Install from Xcode

You’ll need a Mac with Xcode and watchOS support installed. The app runs on **watchOS 10 or later**; tapping the complication to count requires **watchOS 11 or later**. No companion iPhone app is required.

```sh
git clone https://github.com/jammaloo/WatchOut.git
cd WatchOut
open WatchOut.xcodeproj
```

### Try it in Simulator

Select the **WatchOut** scheme and an **Apple Watch simulator**, then press **⌘R**. Use the app scheme, not **Shuffle**: the complication is bundled with WatchOut.

### Install on an Apple Watch

1. In **Xcode → Settings → Accounts**, add your Apple Account. In the project’s **Signing & Capabilities** settings, enable automatic signing and select the **same team** for the **WatchOut** and **Shuffle** targets.
2. Set `WATCHOUT_BUNDLE_ID` in [`WatchOut/WatchOS.xcconfig`](WatchOut/WatchOS.xcconfig) to a unique bundle ID owned by your team. The Shuffle extension uses that ID with `.Shuffle` appended.
3. [Register an App Group](https://developer.apple.com/documentation/xcode/configuring-app-groups) for your team and enable it for both targets. Replace `group.org.watchout.counter` with your registered ID in [`WatchOut/WatchOut.entitlements`](WatchOut/WatchOut.entitlements) and in `CounterRepository.appGroup` in [`WatchOut/CounterRepository.swift`](WatchOut/CounterRepository.swift). The app and complication use that group to share counts.
4. [Pair the Watch with Xcode](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub) and [enable Developer Mode on the Watch](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device). Select the **WatchOut** scheme and your physical Watch, then press **⌘R**.

If you have a paid Apple Developer Program membership, you can also archive the **WatchOut** scheme for **Any watchOS Device** and distribute your build through [TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview). A TestFlight install does not require Developer Mode on the Watch.

## Add the Shuffle complication

1. Open WatchOut once after installing it. On the Watch, switch to the **Modular** face, touch and hold the face, then tap **Edit**.
2. Swipe left to **Complications**, tap the large center slot, and choose **WatchOut → Shuffle**. Press the Digital Crown to save.

The rectangular slot shows up to **three counters**. If you have more, Shuffle rotates through them on a 15-minute schedule; watchOS controls the actual refresh timing. Circular and inline slots show one counter.

On watchOS 11 or later, tap a rectangular or circular counter to add **+1** without opening WatchOut. Wait for the count to refresh before tapping again. Inline slots, and all slots on watchOS 10, open WatchOut instead.
