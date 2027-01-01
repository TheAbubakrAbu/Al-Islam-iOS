# Al-Islam Stickers

An iMessage sticker pack of nineteen: sixteen drawn for it (2026-12-29) and the three Al-Islam-family app icons, last.

| Stickers | What they are drawn on |
|---|---|
| Assalamu Alaikum, Alhamdulillah, MashaAllah, InshaAllah, JazakAllahu Khayran, Ameen | a doorway, a sun, an eight-pointed star, a sky at dawn, a flower, a ring of 33 beads |
| Praying, On My Way, Friday | a prayer mat, a map pin, a cave with the Quran open in it |
| Ramadan Mubarak, Eid Mubarak, Hajj Mabrur | a lantern, a crescent, a luggage tag |
| Makkah, Madinah, Al-Aqsa | the buildings of the app icons, one height and one floor in all three |
| Palestine | the flag of the Al-Adhan icon |
| Al-Islam, Al-Quran, Al-Adhan | `Resources/Images.xcassets/Apps`, 618×618, corners 138 |

Rules the set keeps:

- **No ayah is a sticker.** A sticker can be peeled onto any message, at any angle.
- **The Arabic has no vowel marks** (only the tanwin of خيرًا): جزاك then reads right to a man and to a woman.
- **A cream edge goes round every shape**, so it stays clear on a white chat, a black one and a colored bubble.

The four wallpapers that used to be here went on 2026-12-29: nobody could read them at sticker size.

## How it is wired up

This ships as the **`Stickers`** target, product type `com.apple.product-type.app-extension.messages-sticker-pack`,
bundle ID `com.Quran.Elmallah.Islamic-Pillars.Stickers`. It is source-less: one Resources build phase carrying
[`Stickers.xcassets`](Stickers.xcassets), and nothing else.

- Info.plist: [`Resources/Info-Stickers.plist`](../Resources/Info-Stickers.plist), which declares the
  `com.apple.message-payload-provider` extension point with the system `StickerBrowserViewController`.
- The `iPhone` target depends on it and embeds `Stickers.appex` through **Embed Foundation Extensions**,
  so it rides along in every app build; there is no separate scheme to remember.
- `INFOPLIST_KEY_NSStickerSharingLevel = OS` lets stickers be shared out of Messages.
- `MSSupportedPresentationContexts` names both contexts, Messages and Media: the second is what puts the pack
  with the stickers of the emoji keyboard, in FaceTime and in the Messages camera (Apple, "Adding Sticker packs
  and iMessage apps to the system Stickers app").

## The iMessage app icon

`iMessage App Icon.stickersiconset` is the icon Messages shows in its app drawer, and App Store
validation rejects a sticker extension without it. It needs **12 sizes**, most of them 4:3 rather than
square, so it cannot just reuse the app icon file.

All twelve are generated from the picture the app draws of its own icon (`al-islam.jpg`, square 1024²). The square art is
aspect-fit and centred, and the letterbox bars are filled by **stretching the source's own edge columns**
outward rather than with a flat colour: the app icon's background is a left-to-right orange→green gradient,
so a single pad colour matches one side and clashes with the other. Extending the edges continues the
gradient and the floor strip seamlessly, and the letterboxing is invisible.

Regenerate them with `Stickers/mkstickericon.swift`:

```bash
xcrun swiftc -O Stickers/mkstickericon.swift -o /tmp/mkstickericon
S="Stickers/Stickers.xcassets/iMessage App Icon.stickersiconset"
sips -s format png "Resources/Images.xcassets/Apps/Al-Islam.imageset/al-islam.jpg" --out "$S/icon-marketing-1024.png"
/tmp/mkstickericon "$S/icon-marketing-1024.png" "$S"
```

The first line also writes `icon-marketing-1024.png`, the one square picture the script does not make.
`AppIcon Phone.appiconset` still holds the old flat icon, so do not start from that one.

## Sizes

iMessage caps a sticker at **500 KB** and 618×618. Every sticker here is 618×618 and between 79 and 288 KB.
`grid-size` is `regular`, three to a row; `large` is two and `small` four. Each is a PNG, since the outline is cut
to transparency.

## Drawing the sixteen again

[`generator/stickers.py`](generator/stickers.py) draws them: each sticker is one short function that returns SVG,
and `kit.py` cuts the cream edge, fits the shape to 618 and adds the shadow. The Arabic is
[Rakkas](generator/fonts/rakkas-OFL.txt) and the English [Nunito](generator/fonts/nunito-OFL.txt), both under the
Open Font License; the letters go into the picture as outlines, so no font ships.

```bash
cd Stickers/generator
python3 stickers.py            # all, or name some: python3 stickers.py eid salam
python3 touch.py               # the gap between every two lines of a phrase
```

Copy what changed from `generator/out/` over the PNG in its `.sticker` folder, then `oxipng -o 4 --strip safe` it.

## Drawing the three icons again

The app icons are cut to the home screen's continuous corner, 138 px (22.37% of 618), with `mkroundsticker.swift`:

```bash
xcrun swiftc -O Stickers/mkroundsticker.swift -o /tmp/mkroundsticker
P="Stickers/Stickers.xcassets/Al-Islam.stickerpack"
/tmp/mkroundsticker "Resources/Images.xcassets/Apps/Al-Islam.imageset/al-islam.jpg" "$P/Al-Islam.sticker/Al-Islam.png" 138
oxipng -o 4 --strip safe "$P"/*.sticker/*.png
```
