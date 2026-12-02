# BitKilnScatter

**Inherits:** [BitKilnOp](BitKilnOp.md)

Stamps a small texture at random spots: cracks, moss, rust, bullet holes, sparkles on armour, stars around a sprite. The same [seed](#property-seed) always gives the same spots.

## Description

Stamps go anywhere on the frame, on the sprite (kept [inset](#property-inset) pixels inside its edge), or in the empty space around it, at least [spacing](#property-spacing) apart. A texture cut into [texture_frames](#property-texture_frames) gives each stamp a random frame of it, for variety. With [variants](#property-variants) above 1, the op makes that many versions with different spots, each baked to its own files: tiles that don't repeat, a set of damaged crates.

## Properties

| Type | Name | Default |
|---|---|---|
| [BitKilnOverlay.Blend](BitKilnOverlay.md#enum-blend) | [blend](#property-blend) | `NORMAL` |
| bool | [clip_to_sprite](#property-clip_to_sprite) | `true` |
| int | [count](#property-count) | `5` |
| bool | [flip_h](#property-flip_h) | `true` |
| bool | [flip_v](#property-flip_v) | `false` |
| int | [frame](#property-frame) | `-1` |
| int | [inset](#property-inset) | `1` |
| [Place](#enum-place) | [place](#property-place) | `ON_SPRITE` |
| int | [seed](#property-seed) | `1` |
| int | [spacing](#property-spacing) | `3` |
| [Spots](#enum-spots) | [spots](#property-spots) | `SAME` |
| [Texture2D](https://docs.godotengine.org/en/stable/classes/class_texture2d.html) | [texture](#property-texture) |  |
| Vector2i | [texture_frames](#property-texture_frames) | `Vector2i(1, 1)` |
| int | [variants](#property-variants) | `1` |

## Enumerations

<a id="enum-place"></a>
### enum Place

- **ANYWHERE** = `0`: Anywhere in the frame.
- **ON_SPRITE** = `1`: On the sprite's pixels, [inset](#property-inset) pixels in from its edge.
- **AROUND_SPRITE** = `2`: In the empty space, at least [inset](#property-inset) pixels away from the sprite.

<a id="enum-spots"></a>
### enum Spots

- **SAME** = `0`: The same spots on every frame, picked on the first: marks that stay put on an animation.
- **NEW** = `1`: New spots on every frame: sparkles that twinkle.

## Property Descriptions

<a id="property-blend"></a>
### [BitKilnOverlay.Blend](BitKilnOverlay.md#enum-blend) blend = `NORMAL`

How stamps combine with the image (see [BitKilnOverlay](BitKilnOverlay.md)).

---

<a id="property-clip_to_sprite"></a>
### bool clip_to_sprite = `true`

For Normal stamps On Sprite: stamps only cover the image's own pixels, so a mark at the edge is cut to the sprite's shape.

---

<a id="property-count"></a>
### int count = `5`

Stamps per frame (fewer when there isn't room for them all). Stamps always fit inside the frame.

---

<a id="property-flip_h"></a>
### bool flip_h = `true`

Flip each stamp left to right at random.

---

<a id="property-flip_v"></a>
### bool flip_v = `false`

Flip each stamp upside down at random.

---

<a id="property-frame"></a>
### int frame = `-1`

Stamp this frame only (counted row by row from 0); -1 = every frame.

---

<a id="property-inset"></a>
### int inset = `1`

On Sprite: how far inside the sprite's edge a spot must be. Around Sprite: how far from it.

---

<a id="property-place"></a>
### [Place](#enum-place) place = `ON_SPRITE`

Where stamps may go. Stamps are centered on their spot.

---

<a id="property-seed"></a>
### int seed = `1`

Changes every random choice.

---

<a id="property-spacing"></a>
### int spacing = `3`

The least distance between two stamps' spots.

---

<a id="property-spots"></a>
### [Spots](#enum-spots) spots = `SAME`

Whether stamps stay in the same spots on every frame.

---

<a id="property-texture"></a>
### [Texture2D](https://docs.godotengine.org/en/stable/classes/class_texture2d.html) texture

The stamp.

---

<a id="property-texture_frames"></a>
### Vector2i texture_frames = `Vector2i(1, 1)`

Columns and rows of [texture](#property-texture); each stamp uses one of its frames, at random.

---

<a id="property-variants"></a>
### int variants = `1`

Versions with different spots, each its own variant ("v1", "v2"…) with its own files.
