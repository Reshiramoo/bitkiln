# BitKilnDither

**Inherits:** [BitKilnOp](BitKilnOp.md)

Reduces the image to a few colors and dithers between them: retro shading, smooth gradients and glows in a small palette, soft edges turned into pixel patterns.

## Description

The colors come from a palette texture, are picked from the image itself, or are a number of levels per channel. Ordered (Bayer) patterns stay put from frame to frame, so animations don't crawl; error diffusion (Floyd–Steinberg, Atkinson) looks more organic but changes wherever the image changes. With [keep_palette_colors](#property-keep_palette_colors) and [dither_flat_areas](#property-dither_flat_areas) off, only the soft parts get a pattern and the flat colors of hand-drawn art stay clean. Patterns line up with each frame, not the sheet. Add a Palette output to save the colors it used.

## Properties

| Type | Name | Default |
|---|---|---|
| [Alpha](#enum-alpha) | [alpha](#property-alpha) | `CUT` |
| float | [alpha_threshold](#property-alpha_threshold) | `0.5` |
| [Colors](#enum-colors) | [colors_from](#property-colors_from) | `PICK` |
| int | [count](#property-count) | `8` |
| bool | [dither_flat_areas](#property-dither_flat_areas) | `true` |
| bool | [keep_palette_colors](#property-keep_palette_colors) | `true` |
| int | [levels](#property-levels) | `4` |
| [Texture2D](https://docs.godotengine.org/en/stable/classes/class_texture2d.html) | [palette](#property-palette) |  |
| [Pattern](#enum-pattern) | [pattern](#property-pattern) | `BAYER_4` |
| bool | [serpentine](#property-serpentine) | `true` |
| float | [strength](#property-strength) | `1.0` |

## Enumerations

<a id="enum-colors"></a>
### enum Colors

- **PALETTE** = `0`: The colors of [palette](#property-palette).
- **PICK** = `1`: [count](#property-count) colors picked from the image (median cut).
- **LEVELS** = `2`: [levels](#property-levels) steps per red, green and blue channel: posterized, retro.

<a id="enum-pattern"></a>
### enum Pattern

- **NONE** = `0`: No dithering: every pixel takes its nearest color.
- **BAYER_2** = `1`: Ordered 2×2: a coarse checkerboard.
- **BAYER_4** = `2`: Ordered 4×4: the classic.
- **BAYER_8** = `3`: Ordered 8×8: the finest ordered gradients.
- **FLOYD_STEINBERG** = `4`: Error diffusion: smooth and organic, noisier.
- **ATKINSON** = `5`: Error diffusion that keeps more contrast: crisp, a little blown out, as on early Macs.

<a id="enum-alpha"></a>
### enum Alpha

- **KEEP** = `0`: Transparency stays as it is.
- **CUT** = `1`: Pixels below [alpha_threshold](#property-alpha_threshold) become transparent, the rest opaque.
- **DITHER** = `2`: Partial transparency becomes an ordered pattern of opaque and empty pixels.

## Property Descriptions

<a id="property-alpha"></a>
### [Alpha](#enum-alpha) alpha = `CUT`

What happens to partial transparency.

---

<a id="property-alpha_threshold"></a>
### float alpha_threshold = `0.5`

For Cut: pixels with at least this alpha become opaque.

---

<a id="property-colors_from"></a>
### [Colors](#enum-colors) colors_from = `PICK`

Where the colors come from.

---

<a id="property-count"></a>
### int count = `8`

How many colors to pick, across all frames.

---

<a id="property-dither_flat_areas"></a>
### bool dither_flat_areas = `true`

Dither areas of one flat color too, to show colors between the palette's. Off: only pixels next to a different color (gradients, glows, soft edges) get a pattern; flat areas just take their nearest color.

---

<a id="property-keep_palette_colors"></a>
### bool keep_palette_colors = `true`

Pixels that already have one of the colors stay as they are.

---

<a id="property-levels"></a>
### int levels = `4`

Steps per channel (2 = 8 colors in all, 4 = 64).

---

<a id="property-palette"></a>
### [Texture2D](https://docs.godotengine.org/en/stable/classes/class_texture2d.html) palette

Every distinct color in this image is a palette color (a Lospec palette imported by BitKiln works).

---

<a id="property-pattern"></a>
### [Pattern](#enum-pattern) pattern = `BAYER_4`

The dither pattern.

---

<a id="property-serpentine"></a>
### bool serpentine = `true`

Error diffusion: go back and forth along the rows, which avoids diagonal streaks.

---

<a id="property-strength"></a>
### float strength = `1.0`

How strongly colors mix, 0–1: 0 = flat bands, 1 = the full pattern.
