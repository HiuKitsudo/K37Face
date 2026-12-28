# K37Face

K37Face is a customization tweak for Facebook on iOS 15 and later. It is maintained by Kitsudo. Version **1.20.0** updates the settings screen and keeps the existing preference keys so that your choices carry over from FK3VN.

[Get the latest release](https://github.com/HiuKitsudo/K37Face/releases/latest)

## Choose a build

| File | Environment |
| --- | --- |
| `K37Face-1.20.0-RootHide.deb` | RootHide |
| `K37Face-1.20.0-Rootless.deb` | Rootless |
| `K37Face.dylib` | Standalone arm64 build with embedded settings translations |
| `K37Face-1.20.0-Source.zip` | Source code for this release |

Use one build at a time. For a standalone upgrade, remove the old FK3VN library from the app before adding K37Face. The Debian builds keep the package identifier `com.kitsudo.fk3vn` for continuity. Compare your download against `SHA256SUMS-release.txt`.

## Settings

Press and hold the tab bar, Facebook logo or settings button for about half a second. On supported Facebook layouts you can also select **K37Face** from the menu.

- Search across settings and their descriptions. Vietnamese input works without accents. For example, type `tai tin` to find the story download switch, then tap the result to go directly to it.
- Pick one of six illustrated themes for the settings screen. The feature groups follow the theme picker.
- Choose a download quality, manage active transfers, and adjust playback, Reels and story controls.
- Customize feed filters, interaction confirmations, typography and local profile appearance. Local profile changes are visible only on your device.
- Open **About & Licenses** for credits and license texts.

Feature availability depends on the Facebook version, the device and other installed tweaks. Save drafts and finish transfers before quitting the app.

## Changes in 1.20.0

- Tap a landscape to apply the same theme to supported Facebook surfaces. The wallpaper uses dark mode. Turn off the app-wide theme in Appearance to keep the theme in the menu only.
- Selected values now use regular secondary text. Editors offer Save, Restore defaults and Cancel. Per-item reset icons have been removed.
- Profile includes a local title, a simulated badge and follower counts. Expand Advanced to edit the detected name, badge size, vertical offset, check color and emoji or SF Symbol. These changes are visible only on your device.
- Facebook and Facebook Plus artwork now identifies the version rows. Only an explicit icon selection requests a system icon change. iOS can still show a system notice when an icon changes.

## Changes in 1.10.2

- The globe opens separate K37Face and Facebook language lists. A checkmark shows the saved preference. Facebook applies supported languages on relaunch.
- A smaller illustrated header, category icons and short groups leave more room for settings. Version and model information appears below About.
- Appearance includes optional theme colors for switches, undo buttons and supported post actions. Disable this option to remove the tint.
- Per-item reset controls were added in this version. Resetting all preferences still asks for confirmation.

## Changes in 1.10.1

- Each settings page uses the selected illustration and its own title. Profile contains the local badge controls. The Telegram group opens only on a tap.
- Notifications shows the current iOS permissions, APNs registration and readable signing flags. The JSON report excludes notification text, push tokens and keychain contents. Reading a flag does not grant an entitlement.
- Optional logs keep counts per category in 15-minute buckets for up to 12 hours. Export a TXT or erase the log under Management and logs.
- Choose the language independently for Facebook and K37Face. The app language preference applies on relaunch and depends on the language packs included with the installed app.
- Import one TTF or OTF up to 32 MB, hide the Reels tab or seek bar separately, keep other audio playing, and open external links in the default browser.
- Additional filters cover product banners, surveys and Marketplace suggestions. The optional call setting stops VoIP registration only inside Facebook on the next launch. It is off by default.
- HD video uploads depend on Facebook's upload service. The iOS upgrade reminder switch only covers prompts inside Facebook. It does not change device update settings.
- Liquid Glass needs iOS 26 and compatible Facebook navigation. The alternate icon picker uses installed icon names. It rechecks a confirmed choice after activation and retries once per launch if iOS returns the default.
- In anonymous Story mode, enable the seen button to mark the current Story explicitly. This sends a read receipt only after confirmation.

## Updates and privacy

When update notifications are enabled, the app checks the latest public GitHub release once per launch. It shows a prompt at most once for each newer version. You can also run **Check for updates** under **Management and logs** at any time. A prompt opens the release page only after you choose to view it. Nothing is installed automatically.

The checker uses an ephemeral HTTPS session with cookies and credential storage disabled. It ignores drafts and prereleases. There is no custom feed URL. Diagnostic reports stay on the device until you choose to share them.

## Build and test

Use Theos with an iOS 16.5 SDK. Run each build in a separate clean copy of the source tree.

```sh
make -j4 all FINALPACKAGE=1 STANDALONE=1
make -j4 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
make -j4 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

Run the host checks from the repository root.

```sh
python3 Tests/check_source.py
python3 Tests/check_menu.py
python3 Tests/check_release.py
cc -std=c11 -Wall -Wextra -Werror Tests/quality.c -o /tmp/k37-quality && /tmp/k37-quality
cc -std=c11 -Wall -Wextra -Werror Tests/policy.c -lm -o /tmp/k37-policy && /tmp/k37-policy
```

Before publishing, test on a device in light and dark mode. Check the search keyboard, selection highlight, theme persistence, version display, manual update check and offline behavior. Host checks cannot validate Facebook's runtime layout.

## Credits and license

Thanks to [S. SHAJON](https://github.com/shajon-dev/Facebook-Plus) for Facebook Plus and LEM (@anhblue1102) for LEM Mod. K37Face includes work from these projects and other contributors.

Portions of the menu controls, interaction prompts, audio, navigation, links, filters, Reels and downloads were adapted for K37Face from [Facebook Plus at 4a4a777d](https://github.com/shajon-dev/Facebook-Plus/tree/4a4a777db10dd857c278394ca5e60f52638e3187).

See the [GNU GPL v3 license](LICENSE), [third-party notices](Plus/THIRD_PARTY_NOTICES.md) and [fishhook license](Plus/Core/fishhook/LICENSE).
