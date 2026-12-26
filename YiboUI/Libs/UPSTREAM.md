# Embedded libraries

Copied 2026-12-25; upstream sources are unmodified.

- LibStub, CallbackHandler-1.0: identical copies of `YiboCore/Libs` (Ace3 40f4cc1, see `YiboCore/Libs/UPSTREAM.md`). License: `Ace3-LICENSE.txt`.
- LibSharedMedia-3.0 MINOR 12000005 (revision 189): copied from the copy bundled with EllesmereUI 10.2.3 (`EllesmereUI/Libs/LibSharedMedia-3.0/LibSharedMedia-3.0.lua`), https://www.curseforge.com/wow/addons/libsharedmedia-3-0. License: LGPL v2.1, `LibSharedMedia-3.0/LICENSE.txt` (copied verbatim from another installed copy of the same library, since the EllesmereUI copy ships no license file).

LibStub picks the newest loaded version of each library, so these copies yield to newer ones loaded by other addons.

# Fonts

- `Media/Fonts/BarlowSemiCondensed-SemiBold.ttf`: Barlow Semi Condensed SemiBold, from https://github.com/google/fonts/tree/main/ofl/barlowsemicondensed (downloaded 2026-12-25). License: SIL Open Font License 1.1, `Media/Fonts/OFL.txt`.
