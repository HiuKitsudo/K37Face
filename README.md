# K37Face

K37Face is a customization tweak for Facebook on iOS 15 and later. It is maintained by Kitsudo. Version **1.10.0** introduces a new settings screen and keeps the existing preference keys so that your choices carry over from FK3VN.

[Get the latest release](https://github.com/HiuKitsudo/K37Face/releases/latest)

## Choose a build

| File | Environment |
| --- | --- |
| `K37Face-1.10.0-RootHide.deb` | RootHide |
| `K37Face-1.10.0-Rootless.deb` | Rootless |
| `K37Face.dylib` | Standalone arm64 build with embedded settings translations |
| `K37Face-1.10.0-Source.zip` | Source code for this release |

Use one build at a time. For a standalone upgrade, remove the old FK3VN library from the app before adding K37Face. The Debian builds keep the package identifier `com.kitsudo.fk3vn` for continuity. The marketing version has not changed, so a package manager may require an explicit reinstall. Compare your download against `SHA256SUMS-release.txt`.

## Settings

Press and hold the tab bar, Facebook logo or settings button for about half a second. On supported Facebook layouts you can also select **K37Face** from the menu.

- Search across settings and their descriptions. Vietnamese input works without accents. For example, type `tai tin` to find the story download switch, then tap the result to go directly to it.
- Pick one of six illustrated themes for the settings screen. The four quick switches share their values with the full settings pages.
- Choose a download quality, manage active transfers, and adjust playback, Reels and story controls.
- Customize feed filters, interaction confirmations, typography and local profile appearance. Local profile changes are visible only on your device.
- Open **About & Licenses** for credits and license texts.

Feature availability depends on the Facebook version, the device and other installed tweaks. Save drafts and finish transfers before quitting the app.

## Updates and privacy

When update notifications are enabled, the app checks the latest public GitHub release once per launch. It shows a prompt at most once for each newer version. You can also run **Check for updates** under **Manage K37Face** at any time. A prompt opens the release page only after you choose to view it. Nothing is installed automatically.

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

Before publishing, test on a device in light and dark mode. Check the search keyboard, selection highlight, theme persistence, quick switches, version display, manual update check and offline behavior. Host checks cannot validate Facebook's runtime layout.

## Credits and license

Thanks to [S. SHAJON](https://github.com/shajon-dev/Facebook-Plus) for Facebook Plus and LEM (@anhblue1102) for LEM Mod. K37Face includes work from these projects and other contributors.

See the [GNU GPL v3 license](LICENSE), [third-party notices](Plus/THIRD_PARTY_NOTICES.md) and [fishhook license](Plus/Core/fishhook/LICENSE).
