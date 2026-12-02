# BitKilnSplit

**Inherits:** [BitKilnOp](BitKilnOp.md)

Splits a sprite sheet into separate images, each baked to its own files: one per frame, per row (a walk cycle per direction), per column, or per block of frames (a sheet with several characters on it).

## Description

Each piece becomes a variant named from [names](#property-names), so with the default output path `hero.png` gives `hero_down.png`, `hero_up.png`… Ops after this one run on every piece, and outputs write each one (a Sprite Frames output makes a [SpriteFrames](https://docs.godotengine.org/en/stable/classes/class_spriteframes.html) per piece).

## Properties

| Type | Name | Default |
|---|---|---|
| Vector2i | [block](#property-block) | `Vector2i(2, 2)` |
| [By](#enum-by) | [by](#property-by) | `ROWS` |
| bool | [keep_whole](#property-keep_whole) | `false` |
| PackedStringArray | [names](#property-names) | `[]` |
| bool | [skip_empty](#property-skip_empty) | `true` |

## Methods

| Return | Signature |
|---|---|
| String | [piece_name](#method-piece_name)(index: int) |
| Array[Rect2i] | [pieces](#method-pieces)(frames: Vector2i) |

## Enumerations

<a id="enum-by"></a>
### enum By

- **FRAMES** = `0`: Every frame on its own.
- **ROWS** = `1`: Every row of frames as its own strip.
- **COLUMNS** = `2`: Every column of frames as its own strip.
- **BLOCKS** = `3`: Blocks of [block](#property-block) frames, left to right, then top to bottom.

## Property Descriptions

<a id="property-block"></a>
### Vector2i block = `Vector2i(2, 2)`

For Blocks: columns and rows of frames in each piece.

---

<a id="property-by"></a>
### [By](#enum-by) by = `ROWS`

How the sheet is split.

---

<a id="property-keep_whole"></a>
### bool keep_whole = `false`

Also keep the whole sheet as it is (written without a piece name), besides the pieces.

---

<a id="property-names"></a>
### PackedStringArray names = `[]`

The pieces' names, in order: "down", "left", "right", "up". Missing names are "frame_0", "row_0", "column_0" or "block_0", counting from 0.

---

<a id="property-skip_empty"></a>
### bool skip_empty = `true`

Leave out pieces with no visible pixels (empty cells at the end of a sheet). Names still count them, so they stay matched to their pieces.

## Method Descriptions

<a id="method-piece_name"></a>
### String piece_name(index: int)

The name of piece number `index`.

---

<a id="method-pieces"></a>
### Array[Rect2i] pieces(frames: Vector2i)

The pieces of a sheet of `frames`, as rectangles of frames.
