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
5. If Xcode shows a red error about the **Bundle Identifier** (for example "cannot be registered"):
   click **Pacey.xcconfig** in the left sidebar and change `com.pacey.test.app` to something only you'd use,
   like `com.arthur.pacey`. Save (⌘S). The error should go away.
6. At the very top of Xcode, click the device name next to "Pacey" and pick **your iPhone**.
7. Press the **▶ (Run)** button. The first build takes a minute or two.

## The first time it opens

Your phone will say the developer isn't trusted. On the phone go to
Settings › General › **VPN & Device Management**, tap your Apple ID, then **Trust**. Press ▶ in Xcode again.

## Good to know

- **Free installs stop working after 7 days.** Plug the phone in and press ▶ again to renew it. Your saved data stays.
- After any change to the app, press ▶ again to get the newest version on your phone.
- Building needs Node.js on the Mac (the same thing `npm start` uses).
- If the build says something is missing in `desktop`, run `npm start` once in the Pacey folder, then try again.

## For the team

- `node ios/make_project.js` makes `ios/Pacey.xcodeproj` again (only needed after changing targets).
  Code goes in `ios/Pacey/` (a synchronized folder: new files are picked up automatically).
- The "Build web app" step runs `web/build.js` and copies `web-dist/` into the app as `web/`.
  The app shows it at `app://pacey/index.html`, so saved data (localStorage) is kept.
- The app ID is set once in `ios/Pacey.xcconfig` (`PACEY_BUNDLE_ID`); the lock screen widget will use `$(PACEY_BUNDLE_ID).widget`.
- No App Groups: free personal teams can't use them.
