# Run the app on your iPhone with xtool (Linux or Windows PC)

For testing a build on your own iPhone without a Mac. Not for the App Store:
store builds still go through the normal signed release.

## How it works

- xtool cannot build a Flutter app (it builds Swift packages), and Flutter can
  only build iPhone apps on a Mac. So a **GitHub Mac** builds the app file
  (`.ipa`), unsigned, with the workflow `.github/workflows/ios-sideload.yml`.
- On your PC, **`xtool install`** signs that file with your Apple ID and puts
  it on the iPhone over USB. (Checked in xtool's source: `InstallCommand` ->
  `IntegratedInstaller.install` -> `signInPlace` -> `AutoSigner`.)
- Because nothing is built on your PC, you do **not** need the Xcode download
  or `xtool setup`; signing in with `xtool auth login` is enough.

## What to expect from a free Apple ID

- **No push notifications** on this install. xtool drops paid-only
  capabilities for a free account, and push is one of them (xtool source:
  `DeveloperServicesAddAppOperation`, `DeveloperServicesCapability`). Everything
  else in the app works.
- xtool may add a prefix to the app's ID, like `XTL-1234.com.loaymohamed.app`,
  because a free account cannot reuse an ID (xtool docs, Control.md).
- Apple limits how long a free-account install keeps opening. If the app stops
  opening, run step 5 again. (xtool's docs do not state the period; check
  Apple's current rules.)
- Use an Apple ID you do not mind using for this: xtool's password sign-in
  uses Apple's private sign-in route, and xtool's guide suggests a spare one.

## 1. Build the app file (once per change)

1. The branch with the work (`feat/website-parity`) must be on GitHub. It is
   in a public repository, so GitHub's Mac builds cost nothing.
2. On GitHub: **Actions** > **ios-sideload** > **Run workflow** > pick the
   branch > **Run workflow**.
3. When it finishes (green tick), open the run and download the artifact
   **LoayMotawie-unsigned-ipa**. It is a zip; unzip it to get
   `LoayMotawie-unsigned.ipa`.

## 2. Install xtool (Linux)

From xtool's Linux guide
(https://github.com/xtool-org/xtool/blob/main/Documentation/xtool.docc/Installation-Linux.md):

```bash
sudo apt-get install usbmuxd libimobiledevice-utils
```

```bash
curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" -o xtool
```

```bash
chmod +x xtool && sudo mv xtool /usr/local/bin/
```

```bash
xtool --help
```

The guide also lists the Swift toolchain as a prerequisite; that is for
building Swift apps. If `xtool install` below asks for it, install it from
https://swift.org/install/linux.

**Windows:** xtool runs inside WSL (Ubuntu), and the iPhone's USB connection
has to be passed into WSL with USBIPD. Follow the WSL part of the same guide,
then use the Linux commands above inside WSL.

## 3. Sign in with your Apple ID

```bash
xtool auth login
```

Choose the password option (works with any Apple ID). Check it worked:

```bash
xtool auth status
```

## 4. Connect the iPhone

1. Plug the iPhone into the PC with a cable and unlock it.
2. Tap **Trust** on the iPhone and enter your passcode.
3. Check the PC sees it:

```bash
xtool devices
```

If the iPhone asks for **Developer Mode**: Settings > Privacy & Security >
Developer Mode > On, restart when asked, and confirm after the restart
(Apple: https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).

## 5. Install

```bash
xtool install ~/Downloads/LoayMotawie-unsigned.ipa
```

Wait for "Successfully installed!".

## 6. First launch

The first time, iPhone shows "Untrusted Developer". Go to **Settings >
General > VPN & Device Management**, tap your Apple ID email, tap **Trust**.
Then open the app.

## If something goes wrong

- `xtool devices` shows nothing: unlock the phone, use another cable or port,
  and on Linux check `ideviceinfo` prints the phone's details.
- An error right after tapping Trust: run the command again (xtool's guide
  says the first pairing can fail once).
- The app opened before and now will not: the free-account install expired;
  repeat step 5 with the same file.

Sources: xtool README and docs (https://github.com/xtool-org/xtool), xtool
source as named above, read 2026-12-10.
