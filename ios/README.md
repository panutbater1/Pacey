# Pacey on your iPhone (from Xcode)

This puts the real Pacey app on your own iPhone, free, without TestFlight.
It's the same app as the web version, inside a proper iPhone app.

## First time only

1. **Get the iPhone parts for Xcode.** Open Xcode › Settings (⌘,) › **Components**.
   Next to **iOS**, press **Get** and wait for it to finish (it's a big download).
2. **Add your Apple ID.** Xcode › Settings › **Accounts** › **+** › Apple ID, and sign in.
3. **Developer Mode on the phone** (you've done this): Settings › Privacy & Security › Developer Mode › On.

## Put the app on your phone

1. Plug your iPhone into the Mac with a cable. Unlock it and tap **Trust** if it asks.
2. In Finder, open the `Pacey` folder › `ios`, and double-click **Pacey.xcodeproj**. Xcode opens.
3. In the left sidebar click the blue **Pacey** icon at the top, then the **Signing & Capabilities** tab.
4. Make sure **Automatically manage signing** is ticked. Set **Team** to your name (it says "Personal Team").
   Do the same for the **PaceyWidget** target (under TARGETS on the left of that screen): it's the lock screen part.
   To set it once for both and never lose it: open `ios/Local.xcconfig` and put your Team ID after
   `DEVELOPMENT_TEAM = ` (the 10 letters and numbers shown under Xcode › Settings › Accounts). Save, done.
5. If Xcode shows a red error about the **Bundle Identifier** (for example "cannot be registered"):
   click **Pacey.xcconfig** in the left sidebar and change `com.pacey.test.app` to something only you'd use,
   like `com.arthur.pacey`. Save (⌘S). The error should go away.
6. At the very top of Xcode, click the device name next to "Pacey" and pick **your iPhone**.
7. Press the **▶ (Run)** button. The first build takes a minute or two.

## The first time it opens

Your phone will say the developer isn't trusted. On the phone go to
Settings › General › **VPN & Device Management**, tap your Apple ID, then **Trust**. Press ▶ in Xcode again.

## The lock screen

1. Open Pacey on the phone and **start a night**.
2. **Lock the phone.** Pacey shows on the lock screen: drinks so far, your plan, the next drink time,
   and **+ Water** / **+ Drink** buttons. On newer iPhones it's in the Dynamic Island at the top too
   (press and hold it to see the buttons).
3. Tapping a button logs it straight away ("Water logged", with **Undo**). Pacey adds it to your night
   the next time you open the app, at the time you tapped it.
4. When you end the night in the app, it disappears from the lock screen.

Not showing? On the phone go to Settings › **Pacey** › **Live Activities** and switch it on
(also Settings › Face ID & Passcode › allow **Live Activities** when locked). Then start a new night.

## Good to know

- **Free installs stop working after 7 days.** Plug the phone in and press ▶ again to renew it. Your saved data stays.
- After any change to the app, press ▶ again to get the newest version on your phone.
- Building needs Node.js on the Mac (the same thing `npm start` uses).
- If the build says something is missing in `desktop`, run `npm start` once in the Pacey folder, then try again.

## For the team

- `node ios/make_project.js` makes `ios/Pacey.xcodeproj` again (only needed after changing targets).
  Code goes in synchronized folders, new files are picked up automatically: `ios/Pacey/` (app),
  `ios/PaceyWidget/` (lock screen widget extension), `ios/Shared/` (both).
- The signing Team is never in the project file: it's in `ios/Local.xcconfig` (not in git), which
  `Pacey.xcconfig` includes. `make_project.js` creates it and moves a Team already picked in Xcode into it.
- Lock screen flow: the page posts the night (`liveInfo` in the prototype) to `window.webkit.messageHandlers.pacey`
  (see `desktop/app/runtime.js`; does nothing in the laptop app or a browser). The buttons are
  `LiveActivityIntent`s that run in the app: they update the Live Activity, save the tap in the app's
  UserDefaults queue, and the app replays the queue into the page (`window.paceyApplyLockActions`) when it opens.
- The "Build web app" step runs `web/build.js` and copies `web-dist/` into the app as `web/`.
  The app shows it at `app://pacey/index.html`, so saved data (localStorage) is kept.
- The app ID is set once in `ios/Pacey.xcconfig` (`PACEY_BUNDLE_ID`); the lock screen widget uses `$(PACEY_BUNDLE_ID).widget`.
- No App Groups: free personal teams can't use them.
