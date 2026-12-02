# BitKilnReflection

**Inherits:** [BitKilnOp](BitKilnOp.md)

Mirrors the sprite below itself, as on water, ice or a polished floor: squashed, tinted, fading with distance and rippling.

## Description

The reflection hangs from a fixed [ground](#property-ground) line (by default just below the sprite's lowest pixel on any frame), so a jumping sprite's reflection moves away from it as it should. It fades out half transparent, for drawing over water or floor tiles; [dither](#property-dither) fades with whole pixels instead. The ripple goes [wave_cycles](#property-wave_cycles) times through the frames, so an animation still loops. With [grow](#property-grow), frames get taller to fit the reflection.

## Properties

| Type | Name | Default |
|---|---|---|
| bool | [dither](#property-dither) | `false` |
| float | [fade](#property-fade) | `0.8` |
| int | [gap](#property-gap) | `0` |
| int | [ground](#property-ground) | `-1` |
| bool | [grow](#property-grow) | `true` |
| float | [opacity](#property-opacity) | `0.7` |
| float | [squash](#property-squash) | `0.6` |
| Color | [tint](#property-tint) | `Color(0.3, 0.45, 0.9, 0.5)` |
| float | [wave_amount](#property-wave_amount) | `1.0` |
| float | [wave_cycles](#property-wave_cycles) | `1.0` |
| float | [wave_length](#property-wave_length) | `6.0` |

## Property Descriptions

<a id="property-dither"></a>
### bool dither = `false`

Fade with whole pixels in an ordered pattern instead of half-transparent ones, for a reflection that keeps to the image's colors.

---

<a id="property-fade"></a>
### float fade = `0.8`

Over how much of its length the reflection fades out, 0–1 (0 = no fade).

---

<a id="property-gap"></a>
### int gap = `0`

Empty rows between the ground line and the reflection.

---

<a id="property-ground"></a>
### int ground = `-1`

The row of the frame the sprite stands on (the reflection starts under it); -1 = just below the lowest visible pixel of any frame.

---

<a id="property-grow"></a>
### bool grow = `true`

Make frames taller when the reflection doesn't fit below the sprite.

---

<a id="property-opacity"></a>
### float opacity = `0.7`

How strongly the reflection shows at the ground line, 0–1.

---

<a id="property-squash"></a>
### float squash = `0.6`

The reflection's height relative to the sprite's (0.5 = half as tall).

---

<a id="property-tint"></a>
### Color tint = `Color(0.3, 0.45, 0.9, 0.5)`

Mixed into the reflection's colors by its alpha.

---

<a id="property-wave_amount"></a>
### float wave_amount = `1.0`

How far rows ripple sideways, in pixels; 0 = still water.

---

<a id="property-wave_cycles"></a>
### float wave_cycles = `1.0`

How many times the ripple moves through over the frames (whole numbers loop).

---

<a id="property-wave_length"></a>
### float wave_length = `6.0`

Rows per ripple.
