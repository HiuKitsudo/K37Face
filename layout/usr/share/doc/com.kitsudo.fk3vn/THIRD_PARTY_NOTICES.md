# K37Face credits and notices

**K37Face is a modified version of Facebook Plus and incorporates changes from LEM Mod.** Kitsudo maintains this independent distribution. Please send K37Face bug reports to the K37Face project.

- Facebook Plus © 2026 S. SHAJON.
- LEM Mod adaptations by LEM (@anhblue1102).
- K37Face changes © 2026 Kitsudo and the respective contributors. Last modified on 31 December 2026.

K37Face is free software. You may redistribute and modify it under the GNU General Public License, version 3. It comes without warranty to the extent permitted by law, including without implied warranties of merchantability or fitness for a particular purpose. Open **About & Licenses → GNU GPL v3.0** in K37Face to read the full license offline.

## Source and changes

[Facebook Plus](https://github.com/shajon-dev/Facebook-Plus) was created by S. SHAJON (@SHAJON-404, @shajon-dev). [LEM Mod](https://github.com/vclbeanh-hash/LEM-Facebook) builds on that work. K37Face preserves their credits and maintains its own settings, integrations, translations, diagnostics and packages.

- **Facebook Plus, revision [4a4a777d](https://github.com/shajon-dev/Facebook-Plus/tree/4a4a777db10dd857c278394ca5e60f52638e3187).** K37Face adapted menu controls, confirmations, audio focus, navigation, link handling, filtering, Reels and media downloads.
- **Facebook Plus, revision [8e385622](https://github.com/shajon-dev/Facebook-Plus/tree/8e385622f5e4c4c372c8c2df8945daccab7cc35a).** K37Face adapted the Feeds launch option, Messenger banner controls and playback quality selection.
- **LEM Mod 1.1.25.** Profile styling, seasonal artwork, themes, notification diagnostics and other interface components build on LEM's work. On 29 December 2026, Kitsudo adapted `LEMSeasonButtons.xm` as `K37ThemeButtons.xm`, adding palette mapping, support for more tab bars and restoration of prior colors.
- **LEM Mod 1.1.30, revision [69b827d6](https://github.com/vclbeanh-hash/LEM-Facebook/tree/69b827d669782b83e99789c9d3db468ec0230303).** K37Face adapted the welcome layout and Reel completion handling from `FBPWelcomeController.m`, `LEMExtras.xm` and `LEM130.m`. K37Face adds its own branding, duplicate-event checks and diagnostics.
- **K37Face, 31 December 2026.** Kitsudo revised the update screen and its download links, refreshed the menu artwork and synchronized the license information across the source tree, package and in-app reader. K37Face 1.20.1 also changes the default home wordmark in `LEMWordmark.xm`, resolves matching resource bundles for standalone installs and adds TrollFools packaging and a GitHub Actions release workflow.

The [K37Face repository](https://github.com/HiuKitsudo/K37Face) contains the working source. When redistributing a binary online, provide the complete corresponding source for that exact build, including build scripts, at no additional charge. Keep the copyright, license and warranty notices. Identify further modifications and their dates. See sections 4–6 of the GPL for the full terms.

## Other contributors and dependencies

- **fishhook** by Facebook, Inc. provides symbol rebinding. It retains its three-clause BSD license.
- **Fonts** include Bangers, Be Vietnam Pro, Comfortaa, Dancing Script, Lobster, Mali, Pacifico, Patrick Hand and Quicksand. The 14 bundled TTF files retain the SIL Open Font License 1.1 and individual copyright notices. This notice does not cover files a user imports separately.
- **Media downloads.** The original Facebook Plus notices credit [ttlongdl](https://github.com/ttlongdl/Facebook-Plus) for the earlier downloader and S. SHAJON for the replacement introduced in Facebook Plus 1.0.5.
- **Marketplace filtering.** Facebook Plus credits [adamsardo's MarketplaceAdBlock](https://github.com/adamsardo/MarketplaceAdBlock) for the original approach and S. SHAJON for extending that work.
- **Compatibility work.** Facebook Plus credits [zxPluginsInject](https://github.com/asdfzxcvbn/zxPluginsInject) and its contributors. LEM also acknowledges choco for the original implementation.

The preserved Facebook Plus notices describe the upstream project, including its own Safari extension and historical package layout. They are a record of origin. K37Face packages contain the tweak and its resources. Facebook, Meta and other marks belong to their respective owners. Their inclusion does not imply endorsement or grant a trademark license.

## fishhook · BSD 3-Clause

```text
// Copyright (c) 2013, Facebook, Inc.
// All rights reserved.
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//   * Redistributions of source code must retain the above copyright notice,
//     this list of conditions and the following disclaimer.
//   * Redistributions in binary form must reproduce the above copyright notice,
//     this list of conditions and the following disclaimer in the documentation
//     and/or other materials provided with the distribution.
//   * Neither the name Facebook nor the names of its contributors may be used to
//     endorse or promote products derived from this software without specific
//     prior written permission.
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Font copyrights and SIL OFL 1.1

```text
Copyright (c) 2012 Patrick Wagesreiter (mail@patrickwagesreiter.at)
Copyright 2010 The Bangers Project Authors (https://github.com/googlefonts/bangers)
Copyright 2010 The Lobster Project Authors (https://github.com/impallari/The-Lobster-Font), with Reserved Font Name "Lobster".
Copyright 2011 The Comfortaa Project Authors (https://github.com/alexeiva/comfortaa), with Reserved Font Name "Comfortaa".
Copyright 2016 The Dancing Script Project Authors (https://github.com/googlefonts/DancingScript), with Reserved Font Name "Dancing Script".
Copyright 2018 The Mali Project Authors (https://github.com/cadsondemak/Mali)
Copyright 2018 The Pacifico Project Authors (https://github.com/googlefonts/Pacifico)
Copyright 2019 The Quicksand Project Authors (https://github.com/andrew-paglinawan/QuicksandFamily.git), with Reserved Font Name "Quicksand"
Copyright 2021 The Be Vietnam Pro Project Authors (https://github.com/bettergui/BeVietnamPro)

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
https://openfontlicense.org


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded,
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
```
