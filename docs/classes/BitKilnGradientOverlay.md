# BitKilnGradientOverlay

**Inherits:** [BitKilnOp](BitKilnOp.md)

Washes a gradient over the image, in a few hard bands: light from above, a vignette, fog at the feet, a hurt redness rising from the bottom. No texture needed.

## Description

The gradient runs across the sprite's bounds (the same box on every frame, so it doesn't shimmer as the sprite moves) or across the whole frame. Its colors' alpha sets how strongly it shows. Each band adds at most one shade of each color; follow it with a [BitKilnQuantize](BitKilnQuantize.md) to snap them to your palette, or turn on [dither_alpha](#property-dither_alpha) to show partial alpha as a pattern of whole pixels instead. The blend modes are those of [BitKilnOverlay](BitKilnOverlay.md).

## Properties

| Type | Name | Default |
|---|---|---|
| float | [angle](#property-angle) | `90.0` |
| [BitKilnOverlay.Blend](BitKilnOverlay.md#enum-blend) | [blend](#property-blend) | `NORMAL` |
| Vector2 | [center](#property-center) | `Vector2(0.5, 0.5)` |
| bool | [clip_to_sprite](#property-clip_to_sprite) | `true` |
| [Gradient](https://docs.godotengine.org/en/stable/classes/class_gradient.html) | [colors](#property-colors) |  |
| bool | [dither](#property-dither) | `false` |
| bool | [dither_alpha](#property-dither_alpha) | `false` |
| int | [frame](#property-frame) | `-1` |
| float | [radius](#property-radius) | `0.6` |
| [Shape](#enum-shape) | [shape](#property-shape) | `LINEAR` |
| [Span](#enum-span) | [span](#property-span) | `SPRITE` |
| int | [steps](#property-steps) | `4` |

## Methods

| Return | Signature |
|---|---|
| [Gradient](https://docs.godotengine.org/en/stable/classes/class_gradient.html) | [default_colors](#method-default_colors)() static |

## Enumerations

<a id="enum-shape"></a>
### enum Shape

- **LINEAR** = `0`: Along a line, in the direction of [angle](#property-angle).
- **RADIAL** = `1`: Outward from [center](#property-center).

<a id="enum-span"></a>
### enum Span

- **SPRITE** = `0`: Across the sprite's bounds.
- **FRAME** = `1`: Across the whole frame.

## Property Descriptions

<a id="property-angle"></a>
### float angle = `90.0`

Which way a linear gradient runs, in degrees clockwise from right: 90 = top to bottom, 0 = left to right.

---

<a id="property-blend"></a>
### [BitKilnOverlay.Blend](BitKilnOverlay.md#enum-blend) blend = `NORMAL`

How the gradient combines with the image.

---

<a id="property-center"></a>
### Vector2 center = `Vector2(0.5, 0.5)`

Where a radial gradient starts, 0–1 across the area: (0.5, 0.5) is the middle.

---

<a id="property-clip_to_sprite"></a>
### bool clip_to_sprite = `true`

For Normal: only over the image's own pixels, keeping its shape.

---

<a id="property-colors"></a>
### [Gradient](https://docs.godotengine.org/en/stable/classes/class_gradient.html) colors

From start (left) to end (right). Empty = warm light at the start, nothing in the middle, cool shade at the end.

---

<a id="property-dither"></a>
### bool dither = `false`

Band edges blend into each other through an ordered pattern of pixels.

---

<a id="property-dither_alpha"></a>
### bool dither_alpha = `false`

Partial alpha becomes an ordered pattern of whole pixels instead of mixed colors, so no new colors appear.

---

<a id="property-frame"></a>
### int frame = `-1`

Draw on this frame only (counted row by row from 0); -1 = every frame.

---

<a id="property-radius"></a>
### float radius = `0.6`

How far a radial gradient reaches, relative to the area's larger side.

---

<a id="property-shape"></a>
### [Shape](#enum-shape) shape = `LINEAR`

The gradient's shape.

---

<a id="property-span"></a>
### [Span](#enum-span) span = `SPRITE`

What the gradient stretches across.

---

<a id="property-steps"></a>
### int steps = `4`

Bands of color; 0 = smooth.

## Method Descriptions

<a id="method-default_colors"></a>
### [Gradient](https://docs.godotengine.org/en/stable/classes/class_gradient.html) default_colors() static

The gradient used without [colors](#property-colors): warm light, nothing, cool shade.
