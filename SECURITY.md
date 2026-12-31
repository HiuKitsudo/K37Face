# K37Face security policy

**If a report could expose a person, an account or a private file, send it privately.** Please keep sensitive details out of public issues, pull requests, screenshots and the community chat.

## Report a vulnerability

1. Open [K37Face security advisories](https://github.com/HiuKitsudo/K37Face/security/advisories). If **Report a vulnerability** is available, use it to contact the maintainers privately.
2. If the button is unavailable, message [Kitsudo](https://t.me/Kitsudo) directly. Start with a short, non-sensitive summary and ask how to share details. The downloads channel and support group are public destinations.
3. Describe the impact, what you expected, what happened and the fewest steps that show the issue. Use a device and account you control. Stop if someone else's data appears.

Include your K37Face build or source revision, Facebook version, iOS version and installation type. If you can reproduce the issue with other tweaks disabled, mention that too. A short, redacted example is usually more useful than a full log.

**Never send** passwords, session cookies, access tokens, login codes, signing keys, provisioning profiles, device identifiers, unredacted diagnostics or a copy of the Facebook app. Review screenshots for names, private messages, faces and notification previews. If a secret was exposed, revoke it through the relevant provider.

## Scope and versions

Report suspected data leaks, unexpected network requests, permission mistakes, unsafe file handling and security issues in the K37Face code or packages. For ordinary bugs, use the [community group](https://t.me/jtisvietnamrepo) with personal details removed.

Use the [latest public release](https://github.com/HiuKitsudo/K37Face/releases/latest) as the reference build. For an older or private test build, include its exact file name and version. Builds can share a version number. A commit ID or file digest helps distinguish them. There is no guaranteed maintenance window or response deadline.

If the problem also occurs in an unmodified copy of Facebook, report it through Meta's own security channels. Report K37Face-specific problems here so upstream developers do not receive private data from unrelated builds.

## What to review before sharing data

| Area | Behavior and precautions |
| --- | --- |
| Update checks | The optional startup check and manual check contact the GitHub releases API over HTTPS. The checker uses a temporary session with cookies and credential storage disabled. GitHub receives normal network request information. Download buttons open external destinations. |
| Diagnostics and logs | The optional activity log stores local category totals in 15-minute intervals for up to 12 hours. **Management and logs** lets you export or clear it. Diagnostic exports can include device, app, bundle and signing information. Read them before sharing. |
| Photos and files | Saving media can request add-only Photos access. A selected wallpaper or imported font is copied into local app storage. Use files you trust and have permission to use. |
| Notifications | Permission and signing checks describe the installed app. They cannot grant missing entitlements. A local test does not confirm delivery from Facebook. |
| Accounts | Facebook still handles account access and server-side actions. Privacy settings can stop working after an app update. Reactions and explicit read receipts may be visible to others. |

## Installation and account risks

K37Face runs inside Facebook. A modified build or an untrusted signing service can expose sensitive data. Verify the source of the package and compare its digest with the checksum list provided for that build. Keep your signing material private.

Changes to Facebook can break features, interrupt downloads, cause crashes or lead to account restrictions. Save drafts and keep a recovery path to the original app. If something unexpected happens, disable the affected feature or remove the tweak and retest. Hiding a reminder inside Facebook does not address a system security update.

## Disclaimer

K37Face is an independent project. Meta does not sponsor or endorse it. Third-party names, logos and trademarks remain the property of their owners. The project license covers the tweak and does not grant rights to distribute Facebook or other people's content.

To the extent permitted by applicable law, K37Face comes without warranty. Compatibility, uninterrupted operation and account safety cannot be guaranteed. The warranty and liability provisions in [GNU GPL v3, sections 15–17](LICENSE) apply. Nothing here narrows your rights under that license or under mandatory law.
