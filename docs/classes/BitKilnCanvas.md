# BitKilnCanvas

**Inherits:** [BitKilnOp](BitKilnOp.md)

Changes the canvas size: adds transparent space or crops, on every frame or on the whole sheet. Give the new size and where the old image sits in it ([anchor](#property-anchor)), how much to add or cut on each edge (negative cuts), or the region to keep.

## Description

On the whole sheet, cropping to a region that lines up with the frame grid keeps the frames that are inside it: cut rows 2–3 out of a 4-row sheet and they stay a 2-row sheet. To turn a sheet into several files instead, use a [BitKilnSplit](BitKilnSplit.md).

## Properties

| Type | Name | Default |
|---|---|---|
| Vector2 | [anchor](#property-anchor) | `Vector2(0.5, 0.5)` |
| int | [bottom](#property-bottom) | `0` |
| int | [left](#property-left) | `0` |
| Rect2i | [region](#property-region) | `Rect2i(0, 0, 16, 16)` |
| [Resize](#enum-resize) | [resize](#property-resize) | `SIZE` |
| int | [right](#property-right) | `0` |
| [Scope](#enum-scope) | [scope](#property-scope) | `FRAMES` |
| Vector2i | [size](#property-size) | `Vector2i(32, 32)` |
| int | [top](#property-top) | `0` |

## Methods

| Return | Signature |
|---|---|
| Rect2i | [new_rect](#method-new_rect)(old: Vector2i) |

## Enumerations

<a id="enum-scope"></a>
### enum Scope

- **FRAMES** = `0`: Every frame gets the new size; the frames stay in their grid.
- **SHEET** = `1`: The whole image gets the new size.

<a id="enum-resize"></a>
### enum Resize

- **SIZE** = `0`: A new [size](#property-size), with the old image placed by [anchor](#property-anchor).
- **EDGES** = `1`: Pixels added (positive) or cut off (negative) on each edge.
- **REGION** = `2`: Keep [region](#property-region); parts of it outside the image become transparent.

## Property Descriptions

<a id="property-anchor"></a>
### Vector2 anchor = `Vector2(0.5, 0.5)`

Where the old image sits in the new size: (0, 0) top left, (0.5, 0.5) centered, (0.5, 1) bottom middle (growing upward, cropping from the top).

---

<a id="property-bottom"></a>
### int bottom = `0`

Pixels added at the bottom; negative cuts them off.

---

<a id="property-left"></a>
### int left = `0`

Pixels added on the left; negative cuts them off.

---

<a id="property-region"></a>
### Rect2i region = `Rect2i(0, 0, 16, 16)`

The part to keep, in pixels of a frame (or of the sheet, with Scope on Sheet).

---

<a id="property-resize"></a>
### [Resize](#enum-resize) resize = `SIZE`

How the new size is given.

---

<a id="property-right"></a>
### int right = `0`

Pixels added on the right; negative cuts them off.

---

<a id="property-scope"></a>
### [Scope](#enum-scope) scope = `FRAMES`

What gets resized.

---

<a id="property-size"></a>
### Vector2i size = `Vector2i(32, 32)`

The new size, in pixels.

---

<a id="property-top"></a>
### int top = `0`

Pixels added at the top; negative cuts them off.

## Method Descriptions

<a id="method-new_rect"></a>
### Rect2i new_rect(old: Vector2i)

The new canvas as a rectangle in the old one's pixels, for an old canvas of `old` pixels: its position is where the new top-left corner lies.
