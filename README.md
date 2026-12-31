<p align="center">
  <img src="layout/Library/Application%20Support/FK3VNPlus.bundle/logo@3x.png" width="92" height="92" alt="K37Face purple crown logo">
</p>

<h1 align="center">K37Face</h1>

<p align="center">
  <strong>Choose what you see, hear and save in Facebook for iOS.</strong><br>
  iOS 15+ · arm64 · Rootless · RootHide · Standalone · TrollFools
</p>

<p align="center">
  <a href="https://github.com/HiuKitsudo/K37Face/releases/latest">Releases</a> ·
  <a href="#install">Install</a> ·
  <a href="#inside-the-menu">Features</a> ·
  <a href="SECURITY.md">Security</a> ·
  <a href="LICENSE">GPL v3</a>
</p>

K37Face adds a searchable settings menu to Facebook. You can open the app on recent posts, keep a podcast playing while you scroll, save a Reel at a chosen quality, or carry a favorite wallpaper across the app.

The home wordmark defaults to **K37Face**. Your saved text takes priority. Clear the wordmark text to restore K37Face.

**Open the menu** by pressing and holding a Facebook tab or the Facebook logo for about half a second. Tap the globe to pick a language. Search works across names and descriptions, including Vietnamese without accents. Try `tai tin` to find Story downloads.

> **Project origin**
>
> Kitsudo maintains K37Face as an independent modification of [Facebook Plus by S. SHAJON](https://github.com/shajon-dev/Facebook-Plus), incorporating [LEM Mod by LEM](https://github.com/vclbeanh-hash/LEM-Facebook). This tree includes changes through **31 December 2026**. It is distributed under the [GNU GPL v3](LICENSE), without warranty to the extent permitted by law. See [credits and changes](THIRD_PARTY_NOTICES.md).

## Install

Start with [GitHub Releases](https://github.com/HiuKitsudo/K37Face/releases). Choose **one** package for your setup and check the release notes for the Facebook build you use. See [what changed in v1.20.1](releases/v1.20.1.md).

| Your setup | File for 1.20.1 | What to do |
| --- | --- | --- |
| Rootless jailbreak | `K37Face-1.20.1-Rootless.deb` | Open the package in Sileo or another compatible package manager. |
| RootHide environment | `K37Face-1.20.1-RootHide.deb` | Use the package manager for your RootHide environment. |
| TrollFools | `K37Face-v1.20.1-TrollFools.zip` | Import the intact ZIP once. It includes the standalone dylib and both resource bundles at the archive root. |
| Standalone arm64 | `K37Face.dylib` | Use the library with your own compatible installation and signing workflow. It includes the menu resources. |
| Reviewing or rebuilding | `K37Face-1.20.1-Source.zip` | Use the source archive that accompanies the exact build you downloaded. |

1. Compare the file's SHA-256 digest with `SHA256SUMS-release.txt` from the same release. A matching digest checks the file against the published list. Verify the publisher separately.
2. Save drafts and let transfers finish. Install one build, then fully close and reopen Facebook.
3. Hold a tab to open K37Face. Check the versions and device information below **About & Licenses**.

Upgrading from FK3VN? The Debian packages keep `com.kitsudo.fk3vn` and the existing preference keys. For a standalone upgrade, replace the old library so the app loads only one copy.

## Inside the menu

### Three settings worth trying first

- **Brighter videos than the rest of the feed?** Search for **Disable HDR**. It limits brightness on supported photo and video paths.
- **Music stops when you scroll?** Enable **Keep Other Apps' Audio**. Feed videos can start quietly while a tap lets you switch to their audio.
- **Want a quieter background?** Open **Appearance → Themes**. Choose a design, then adjust **Background visibility**. For your own image, use **Facebook wallpaper** and set the blur. Enable **Theme across Facebook** to use it on supported dark-mode screens.

### Browse by task

| Task | Controls |
| --- | --- |
| Read the feed | Start in Feeds, keep your place, limit refreshes on return, hide seen posts and filter by word. |
| Cut down clutter | Filter ads, AI-labeled posts, surveys, product banners, Messenger prompts, Marketplace suggestions, recommended pages, groups and people. |
| Watch videos and Reels | Auto-advance in supported viewers, retain speed, use Picture in Picture, prefer the highest available playback quality or continue playback through Control Center. |
| Simplify Reels | Choose full screen, hide the tab or seek bar independently, and remove suggested searches, Follow buttons and extra cards. |
| View Stories | Hide the tray and suggestions, pause automatic progression, limit view receipts or explicitly mark a Story as seen. |
| Save media | Choose a resolution before saving videos, Reels and Stories. Check Photos permission, monitor progress, cancel or retry from Download Manager. |
| Post and comment | Set HD preferences separately for photos and videos or Stories. Show all comments by default and trim product banners and quick reactions. |
| Avoid accidental taps | Ask before liking, commenting, sharing, posting, following, sending a friend request, reporting or messaging. |
| Adjust privacy and calls | Limit selected activity reports and Reels watch history. Silence calls in Facebook independently of Messenger. |
| Style the app | Explore 35 themes, falling effects, matching button colors, OLED surfaces, dividers, alternate icons and glass controls on supported devices. Change the wordmark, font, text size or color, or import a TTF or OTF file. |
| Preview a profile | Style a name, title, frame and badge. Preview follower counts, custom colors and shimmer locally. Other people still see the actual account. |
| Manage links and languages | Open supported Facebook destinations in the app and websites in your default browser. Set separate languages for K37Face and Facebook. |
| Check notifications | Sort newest first, expand the list, review permissions and signing capabilities, send a local test and export a diagnostic report. |
| Maintain the app | Schedule cache cleanup, review local counters, export or clear logs, reset settings, reopen the user guide and check for updates. |

The menu includes Arabic, English, German, Indonesian, Japanese, Russian, Simplified Chinese, Thai, Turkish and Vietnamese. Facebook's language list depends on the installed app. Relaunch after changing its language.

**Playback, download and upload quality are separate choices.** Facebook decides which streams are available and how it processes uploads. Higher resolutions can use more data. Save only material you have permission to keep.

**Know what stays local.** Profile decorations do not verify an account. The Facebook Plus preview does not grant a subscription. Sending a reaction or marking a Story as seen can reach Facebook. Privacy controls cannot guarantee anonymity. Hiding an iOS reminder in Facebook leaves system updates unchanged.

## Updates and troubleshooting

Go to **Management and logs → Check for updates**. A newer stable release opens a scrollable summary with links to [GitHub](https://github.com/HiuKitsudo/K37Face/releases/latest) and [Telegram](https://t.me/jtisvn). Choose **Later** to dismiss it. If you are up to date, a short message appears at the bottom. Updates require your action to install.

| If you notice… | Try this |
| --- | --- |
| The menu does not open | Relaunch Facebook and hold a different tab. Check that only one K37Face build is loaded. |
| A download fails | Check the Photos add permission and free space, then retry an available quality. |
| A Reel repeats | Check **Auto-advance** under playback. Test a full Reel in the vertical viewer with comments closed and without scrolling. |
| A control stops working after a Facebook update | Turn off that option and retry without overlapping tweaks. Record the Facebook, iOS and K37Face versions. |

For everyday questions, use the [community group](https://t.me/jtisvietnamrepo). Include your package type and a short description of what happened. Use the [private reporting instructions](SECURITY.md) for suspected security or privacy issues. Please direct K37Face reports to Kitsudo.

## Build and check

The [Makefile](Makefile) targets arm64 with an iOS 15 deployment minimum. Use [Theos](https://theos.dev/) with the iPhoneOS 16.5 SDK and the packaging scheme for your device. The local test builds use LLVM 24. Run the command for your target from the repository root in a clean working tree.

```sh
# Rootless
make -j4 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# RootHide
make -j4 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide

# Standalone library
make -j4 all FINALPACKAGE=1 STANDALONE=1
```

Theos places the Debian packages under `packages/`. The standalone target builds `.theos/obj/K37Face.dylib`. Use separate build directories when switching targets.

<details>
<summary><strong>Run the host checks and prepare a release</strong></summary>

[Build and release](.github/workflows/release.yml) runs on GitHub Actions. Run it on `main` with the version from `control` and matching English notes in `releases/vVERSION.md`. Leave publication unchecked for a test build. With publication selected, the workflow checks the artifacts and publishes a new tag at the tested commit. Existing tags are left intact.

For local packaging, run `python3 tools/package_release.py BUILD_ROOT OUTPUT` from a clean source checkout. Use a new output directory and put the three build trees under `BUILD_ROOT/standalone`, `BUILD_ROOT/rootless` and `BUILD_ROOT/roothide`. The ZIP keeps the original resource names `FK3VN.bundle` and `FK3VNPlus.bundle`. The standalone binary can also use its embedded resources when the matching bundles are absent.

Use Python 3, a C11 compiler and a POSIX shell from the project root.

```sh
set -e
for test in Tests/check_*.py
do
    python3 "$test"
done
cc -std=c11 -Wall -Wextra -Werror Tests/quality.c -lm -o /tmp/k37-quality
/tmp/k37-quality
cc -std=c11 -Wall -Wextra -Werror Tests/policy.c -lm -o /tmp/k37-policy
/tmp/k37-policy
```

After editing the project notices, run `python3 tools/sync_notices.py` to update the Debian and in-app copies. The host checks detect stale copies.

Test the menu, media controls, offline license reader, update states and permissions on a device. Host checks cannot verify Facebook's runtime layout. For online distribution, publish the complete corresponding source, including changes and build scripts, alongside each binary at no extra charge. Keep the notices and checksum list with the same build.

</details>

## Credits and license

- **Kitsudo** maintains the K37Face menu, integrations, localization, packaging and diagnostics.
- **S. SHAJON** created [Facebook Plus](https://github.com/shajon-dev/Facebook-Plus). Copyright © 2026 S. SHAJON.
- **LEM** ([@anhblue1102](https://t.me/anhblue1102)) developed [LEM Mod](https://github.com/vclbeanh-hash/LEM-Facebook) from Facebook Plus.

You may use, study, modify and redistribute K37Face under the [GNU General Public License, version 3](LICENSE). Read the [modification record and component notices](THIRD_PARTY_NOTICES.md), [fishhook license](Plus/Core/fishhook/LICENSE) and [font licenses](Plus/OFL.txt). In the menu, open **About & Licenses** for offline copies.

K37Face is independent of Meta and the upstream maintainers. Facebook and Meta names and marks belong to their respective owners. K37Face distributes the tweak separately from the Facebook app. See [Security and disclaimer](SECURITY.md) for practical risks and reporting guidance.
