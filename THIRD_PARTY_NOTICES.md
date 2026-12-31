# K37Face credits and notices

**K37Face is a modified version of Facebook Plus and incorporates changes from LEM Mod.** Kitsudo maintains this independent distribution. Please send K37Face bug reports to the K37Face project.

- Facebook Plus © 2026 S. SHAJON.
- LEM Mod adaptations by LEM (@anhblue1102).
- K37Face changes © 2026 Kitsudo and the respective contributors. Last modified on 31 December 2026.

K37Face is free software. You may redistribute and modify it under the [GNU General Public License, version 3](LICENSE). It comes without warranty to the extent permitted by law, including without implied warranties of merchantability or fitness for a particular purpose. Open **About & Licenses → GNU GPL v3.0** in K37Face to read the full license offline.

## Source and changes

[Facebook Plus](https://github.com/shajon-dev/Facebook-Plus) was created by S. SHAJON (@SHAJON-404, @shajon-dev). [LEM Mod](https://github.com/vclbeanh-hash/LEM-Facebook) builds on that work. K37Face preserves their credits and maintains its own settings, integrations, translations, diagnostics and packages.

- **Facebook Plus, revision [4a4a777d](https://github.com/shajon-dev/Facebook-Plus/tree/4a4a777db10dd857c278394ca5e60f52638e3187).** K37Face adapted menu controls, confirmations, audio focus, navigation, link handling, filtering, Reels and media downloads.
- **Facebook Plus, revision [8e385622](https://github.com/shajon-dev/Facebook-Plus/tree/8e385622f5e4c4c372c8c2df8945daccab7cc35a).** K37Face adapted the Feeds launch option, Messenger banner controls and playback quality selection.
- **LEM Mod 1.1.25.** Profile styling, seasonal artwork, themes, notification diagnostics and other interface components build on LEM's work. On 29 December 2026, Kitsudo adapted `LEMSeasonButtons.xm` as `K37ThemeButtons.xm`, adding palette mapping, support for more tab bars and restoration of prior colors.
- **LEM Mod 1.1.30, revision [69b827d6](https://github.com/vclbeanh-hash/LEM-Facebook/tree/69b827d669782b83e99789c9d3db468ec0230303).** K37Face adapted the welcome layout and Reel completion handling from `FBPWelcomeController.m`, `LEMExtras.xm` and `LEM130.m`. K37Face adds its own branding, duplicate-event checks and diagnostics.
- **K37Face, 31 December 2026.** Kitsudo revised the update screen and its download links, refreshed the menu artwork and synchronized the license information across the source tree, package and in-app reader. K37Face 1.20.1 also changes the default home wordmark in `LEMWordmark.xm`, resolves matching resource bundles for standalone installs and adds TrollFools packaging and a GitHub Actions release workflow.

The [K37Face repository](https://github.com/HiuKitsudo/K37Face) contains the working source. When redistributing a binary online, provide the complete corresponding source for that exact build, including build scripts, at no additional charge. Keep the copyright, license and warranty notices. Identify further modifications and their dates. See sections 4–6 of the GPL for the full terms.

## Other contributors and dependencies

- **fishhook** by Facebook, Inc. provides symbol rebinding. It retains its [three-clause BSD license](Plus/Core/fishhook/LICENSE).
- **Fonts** include Bangers, Be Vietnam Pro, Comfortaa, Dancing Script, Lobster, Mali, Pacifico, Patrick Hand and Quicksand. The 14 bundled TTF files retain the [SIL Open Font License 1.1 and individual copyright notices](Plus/OFL.txt). This notice does not cover files a user imports separately.
- **Media downloads.** The original Facebook Plus notices credit [ttlongdl](https://github.com/ttlongdl/Facebook-Plus) for the earlier downloader and S. SHAJON for the replacement introduced in Facebook Plus 1.0.5.
- **Marketplace filtering.** Facebook Plus credits [adamsardo's MarketplaceAdBlock](https://github.com/adamsardo/MarketplaceAdBlock) for the original approach and S. SHAJON for extending that work.
- **Compatibility work.** Facebook Plus credits [zxPluginsInject](https://github.com/asdfzxcvbn/zxPluginsInject) and its contributors. LEM also acknowledges choco for the original implementation.

The [preserved Facebook Plus notices](Plus/THIRD_PARTY_NOTICES.md) describe the upstream project, including its own Safari extension and historical package layout. They are a record of origin. K37Face packages contain the tweak and its resources. Facebook, Meta and other marks belong to their respective owners. Their inclusion does not imply endorsement or grant a trademark license.
