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
