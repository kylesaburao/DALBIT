# Design system

Every value below comes from the stylesheet [`source/assets/moonlight.css`](../source/assets/moonlight.css). All 18 panels are built from these tokens and components. No panel defines its own colours, sizes or button styles.

The brief this follows is [`brief/original-brief.txt`](../brief/original-brief.txt). Rules the client added later override the brief. They are marked **(amended)** and their history is in [decisions.md](decisions.md).

---

## 1. Colour

The palette is closed. Nothing on the board uses any colour outside this table. The in-game scene art is the only exception: it is an illustration, not UI.

| Token | Value | Used for | Source |
|---|---|---|---|
| Board ground | `#0B0C0D` | Tile background (`.tile`) | Brief: "flat near-black background (#0B0C0D)" |
| Glass | `#141618` at 85% → `rgba(20,22,24,.85)` | Every panel, chip, disc and stepper fill | Brief: "colour #141618 at 85 percent opacity" |
| Glass edge | `#DEE4EC` at 30% | 2 px panel border (`.glass`) | Brief: "2 px hairline edge in cool-white LED #DEE4EC at 30 percent" |
| LED 100% | `#DEE4EC` | Titles, values, selected option, lit rings | Brief |
| LED 50% | `rgba(222,228,236,.5)` | Resting text (`.half`) | Brief |
| LED 20% | `rgba(222,228,236,.2)` | Unavailable text and rings (`.low`, `.na`) | Brief |
| Resting ring | `#DEE4EC` at 40% | Chip, disc and stepper outline at rest | Brief: "resting ring cool white at 40 percent" |
| Matte black ink | `#121212` | Text on a lit white field (selected tab or list option); the Dance panel ground | Brief: "matte black #121212 as ink on a lit white field" |
| Brass | `#B59258` | In-world labels only: place label, YOUR TABLE marker, way-back disc rim, tablet bezel | Brief: "brass #B59258 for hairline frames on in-world labels" |
| Violet | `#7640E8` | Dance panel and its disc only: active tab fill, playing dance, glowsticks switch, Dance disc ring | Brief: "one violet accent … used only on the DANCE panel and its disc" |
| Rule | `#DEE4EC` at 18% | 1 px dividers (`.rule`) | Derived, same hue |
| Track fill | `#DEE4EC` at 6% (border 10%) | Tab tracks, list boxes, the photo-mode control groups | Derived, same hue |
| Cancel fill | `#DEE4EC` at 16% | Dismiss and cancel buttons **(amended)** | Client: "make the cancel button look different such as a greyer/whiter colour" |
| Highlight row | `#DEE4EC` at 8% | The one emphasised row in a list (`.hirow`) | Review finding 12 |
| Plate | `#0A0B0C` at 95% | Photo-mode plates | Brief: "near-opaque black-glass plate (95 percent opacity…)" |

### Contrast (WCAG 2.x, computed against `#141618`)

| Pair | Ratio | Status |
|---|---|---|
| LED 100% on glass | 14.18 : 1 | Pass AAA |
| Ink `#121212` on lit white `#DEE4EC` | 14.64 : 1 | Pass AAA |
| LED on cancel fill | 9.36 : 1 | Pass AAA |
| LED 50% on glass | 4.38 : 1 | **Just under AA 4.5 : 1** for 12–14 px text |
| LED 50% on board ground | 4.41 : 1 | **Just under AA** |
| LED on violet `#7640E8` | 4.47 : 1 | **Just under AA** for the 12 px selected Dance tab |
| LED 20% (unavailable) | 1.72 : 1 | Exempt: WCAG excludes disabled controls |

**Open recommendation.** The brief fixes resting text at 50%. Raising it to 55% (`rgba(222,228,236,.55)`) gives about 5.1 : 1 and passes AA without a visible change in mood. The violet tab label could use the Dance panel's ink instead. Neither change was made, because both alter values the brief fixes. They are logged here for a decision.

---

## 2. Type

- **Family:** Montserrat 500 for all UI text. This is the closest freely licensed match to the brief's "Gotham-style, medium weight" geometric sans. Noto Sans KR 500 sets the Hangeul 달빛.
- **Case:** always upper case, applied with `text-transform:uppercase` on `.dk`. Text typed by a player, such as the staff banner, keeps its own case (`text-transform:none`).
- **Wrapping:** single line everywhere (`white-space:nowrap`). The brief says every label sits on one row and never wraps.

| Class | Size | Tracking | Line height | Use | Brief size |
|---|---|---|---|---|---|
| `.h` | 12 px | .16em | 16 px | Headings, readouts, states, meta | "headings and readouts 12 px" |
| `.sub` | 12 px | .04em | 16 px | Second line under a name (English gloss, seat count, room status) | Derived from 12 px; tighter tracking so the longest gloss fits (see calculations §3) |
| `.t` / `.chip` | 14 px | .08em | 18 px | Item names, chip labels | "chip labels 14 px" |
| `.tab`, `.opt` | 12 px | .04em | — | Tab and list option labels | 12 px (they are headings of a set, not chips) |
| `.msg` | 18 px | .08em | 22 px | Messages ("THANK YOU", "SWITCH TO SEAT 5?") | "a message 18 px" |
| `.big` | 56 px | .01em | 56 px | A panel's one big figure (MOON 1,240, floor 151) | "a panel's one big figure 56 px" |
| Photo controls | 24 px | .08em | — | Photo-mode plate | "photo-mode controls 24 px" |
| `.cap` | 11 px | .22em | — | Board tile captions (not game UI) | "tiny upper-case cool-white letters" |
| `.note` | 11 px | .16em | — | Board annotations outside panels (not game UI) | Board-only |

The UI floor is **12 px**. After review finding 8, no game text is smaller. Only the board's own captions and notes use 11 px.

---

## 3. Spacing **(amended)**

Every gap is on a 4 px grid. The scale the client approved:

| Step | Value | Where |
|---|---|---|
| xs | 4 px | Inside tab tracks and list boxes (cell to cell, track padding) |
| s | 8 px | Icon to its label; control to control; row to row; heading to its first row |
| m | 16 px | **Text to any control** (built into `.sb`); section to section; label to its value in a header row |
| l | 20 px | Panel padding (`.panel`) |
| Edge | 16 px | Screen edge to any HUD (brief) |
| Discs | 16 px | Between edge discs (brief) |

Rules the layout check enforces (see [rendering-and-verification.md](rendering-and-verification.md)):

- Text sits ≥ 12 px from any neighbouring control, and gets 16 px by construction.
- An icon, key cap or tag sits ≥ 8 px from its label.
- Two controls side by side sit ≥ 6 px apart, and get 8 px by construction.
- A label inside a button keeps ≥ 10 px to the outline on both sides.
- Nothing comes within 10 px of a panel's inner edge or 8 px of a tile edge.

---

## 4. Shape

| Element | Radius |
|---|---|
| Panels, plates, brass labels | 12 px |
| Tile frames (board) | 16 px |
| Chips, pills, steppers, fields, single-row tab tracks | fully round (999 px) |
| Multi-row tab tracks | 20 px (inner 16 px radius + 4 px padding, so the corners are concentric) |
| List boxes | 18 px |
| Key caps | 6 px |
| Discs, knobs | circle |

Borders are 2 px for all glass, rings, steppers and keys. Exceptions: 1 px for rules, tags and brass frames, which the brief calls hairlines.

---

## 5. Components

Each entry gives the class, its exact size, its states and why it exists. How many of each a panel contains is listed in that panel's doc, under "Element inventory".

### 5.1 Panel `.glass.panel`
Smoked-glass card: 2 px edge at 30%, 12 px radius, 20 px padding, children stacked 16 px apart, 16 px backdrop blur. Width is set per panel: 240 Settings, 384 MOON, 440 Menu, Send and Orders, 460 Staff, 232 Lift. Panels never carry close buttons: the brief says the disc toggles its panel.

### 5.2 Chip `.chip`
A 36 px pill with a 2 px ring and 14 px label (12 px padding at rest).

| State | Ring | Label |
|---|---|---|
| Resting | 40% | 50% |
| Lit (`.on`: selected, queued, active, primary) | 100% | 100% |
| Unavailable (`.na`, `disabled`) | 20% | 20% |
| Violet (`.vio` / `.vfill`, Dance only) | `#7640E8` | 100% (+20% violet fill when playing) |

Chips are used for **item buttons**: dances, wheel slots, teleports, floors and player names.

### 5.3 Action button `.chip.act` **(amended)**
A chip whose label is always **centred** with 16 px side padding. There are two size patterns:

- **Row action** `.rowact`: fixed **120 px** wide, sitting at the right end of a list row. Examples: BOOK, RELEASE, PICK, SEND, EQUIP, WORN, the MOON prices, and the menu title's SEND. Because the width is fixed, every row action in a panel lines up in one column.
- **Card footer** `.w`: full width, or equal halves in a `.g2` grid. Used where a card's bottom row holds one or two decisions whose copy can't fit 120 px. Examples: ORDER 3 ITEMS, CHECK and JOIN, SWITCH and KEEP TABLE 12, SEAT 3, JOIN and NOT NOW, CANCEL, SKIP and PAUSE.

### 5.4 Cancel button `.chip.cancel` **(amended)**
A solid grey fill (16% LED) with a matching border and full-strength label. It is used for every dismiss action: CANCEL in send mode and in the invite card, NOT NOW, KEEP SEAT 3, KEEP TABLE 12, SEAT 3 and photo-mode EXIT. Because it is filled rather than outlined, it can't be confused with a selectable item.

### 5.5 Tab track `.tabs` / `.tab` **(amended)**
A one-of-N choice that **owns** the content beneath it. The track has a 6% fill, a 2 px border at 10%, 4 px padding and 4 px gaps. Tabs inside it have **no outline**: 28 px tall, 12 px label at 50%.

- **Selected:** solid LED fill with ink text (`.tab.on`), or solid violet in the Dance panel (`.tab.vio`).
- **Hidden until unlocked:** `.tab.ghost`, at 20% with a crescent icon. AFTER DARK uses it.

Uses: Menu categories, MOON tabs, Dance CLUB, HARD and MORE, and the Staff one-of-N settings (time of day, rain, crowd).

*Why:* the client asked for section buttons to look distinct from the buttons inside them. A track with no outline and a filled selection reads as navigation. Ringed chips read as items.

### 5.6 List box `.listbox` / `.opt` **(amended)**
A one-of-N choice over a list of **any length**: music tracks, visiting acts. It is a fixed-height box showing 3 rows of 32 px, 4 px apart, with a thin scrollbar on the right. Each option shows a two-digit number and a name. The selected option uses the same fill as a selected tab and carries its state on the right (PLAYING, PAUSED, ON STAGE). Section headers deliberately show no "X OF N" count, by client instruction.

### 5.7 Stepper `.stepper` **(amended)**
A single **120 px** capsule: 2 px ring, a 30 px − button, a centred readout ("2 / 10") and a 30 px + button. − is disabled at zero. The ring lights when the quantity is above zero. At 120 px it shares a column with the row actions, so a menu's SEND button and its steppers align.

### 5.8 Disc `.disc`
A **64 px** circle with a 2 px ring and a 26 px line icon. Edge discs are stacked 16 px apart and 16 px from the screen edge.

| State | How it's drawn |
|---|---|
| Lit | Its panel is open: full ring and icon |
| Breathing | MOON at rest: 3.2 s ring glow |
| Pulsing | MOON when something is new: 1.6 s |
| Violet | Dance, when the Dance panel is open |

**Labels appear only on hover** **(amended)**. The label is a 28 px glass pill 8 px left of the disc, and at opacity 0 the rest of the time.

### 5.9 Key cap `.key`
A 28 × 28 px minimum, 6 px radius, 2 px ring at 50%, 12 px label. Real keys only: E, Q, P, Z, X, WASD. Gestures (DRAG, WHEEL, CLICK, STICK, TAP) are written as words, not drawn as keys. Proximity prompts and photo-mode hints use the same cap (review finding 14).

### 5.10 Tag `.tag`
A 20 px pill with a 1 px ring at 40% and a 12 px label at 50%. It marks an attribute next to a name, for example UNBROKEN or GIFT FROM MINJI.

### 5.11 Highlighted row `.hirow`
An 8% fill with 12 px radius and 8 × 12 px padding. Its −12 px side margin keeps the text on the panel's text edge. It marks the one row needing attention: the order line currently cooking, the opened shop item.

### 5.12 Slider `.rail`
A 12 px glass rail with a 1 px border, a lit LED fill with a soft glow, and a 20 px knob with a 2 px ring. The knob's travel is inset by its radius, so it never leaves the rail (calculations §6). A label row sits above with the readout right-aligned. Optional notches and tick labels sit under each stop.

### 5.13 Switch `.switch`
44 × 24 px with a 14 px thumb. Off: ring at 40%, thumb at 50%. On: full ring, thumb right. Violet variant in the Dance panel.

### 5.14 Text field `.field`
A 36 px pill with a 2 px ring at 30%, 14 px text. It keeps the player's typed case.

### 5.15 Pill `.pill`
Two sizes only (review finding 21):

- 36 px tall, 14 px text, 16 px padding: toasts such as +20 MOON MEAL and GIFT FROM MINJI.
- 28 px tall (`.sm`), 12 px text, 12 px padding: the place note, tipsy level labels, hover labels.

### 5.16 LED announcement strip
A 28 px strip in 85% glass with **no ring**. It has a 1 px full-strength bottom line and a soft glow beneath, 12 px text in the typed case. It is deliberately not a pill, so a staff banner never reads as a toast.

### 5.17 In-world label `.brassbox`
Black glass at 90% with a 1 px brass frame and 12 px radius. Examples: "TABLE 12 | SEAT 3", "YOUR TABLE". It appears only in the world, never on screen-space HUD.

### 5.18 Icons
Inline SVG on a 24-unit grid, stroke-only, 1.6 stroke, round caps and joins. Sizes:

| Size | px |
|---|---|
| s | 18 |
| m | 22 |
| default | 26 |
| l | 34 |

There are 40 glyphs, including the warning glyph that signals saving is off in the MOON header, all drawn for this kit and listed in `ICONS` in [`source/generator/kit.py`](../source/generator/kit.py). A few (eye, glow, seat, shuffle) are defined but not used in the current panels. There is no pixel art and there are no digital fonts, per the brief.

### 5.19 Separators
The middle-dot character is never used. Inline separators are a vertical bar with spaces ("TABLE 12 | SEAT 3"). Visual separators are `.rule` (1 px horizontal) and `.hsep` (1 px vertical, 16 px or 32 px tall).

---

## 6. Interaction states (one meaning each)

| Meaning | Treatment |
|---|---|
| Resting, available | Ring 40%, text 50% |
| Selected item, active toggle, primary action | Ring and text 100% |
| Selected tab or list option | Solid LED fill, ink text, no ring |
| Unavailable | Ring and text 20%, `disabled` |
| Cancel or dismiss | Solid 16% fill, text 100% |
| Needs attention (row) | 8% fill (`.hirow`) |
| Dance active | Violet |
| Hover | Disc ring rises to 75%, and its label appears |

---

## 7. Accessibility as built

- Every control is a real `<button>`, never a clickable `<div>`. Icon-only buttons carry `aria-label`.
- Tab tracks are `role="tablist"` with `role="tab"` and `aria-selected`.
- List boxes are `role="listbox"` with `role="option"`.
- Steppers are `role="group"` labelled "Quantity".
- Switches carry `aria-pressed`. Decorative SVGs are `aria-hidden`. Composite visuals (photocards, wheels) are `role="img"` with labels.
- Touch targets: chips and action buttons 36 px, discs 64 px, photo controls 48 px. Tabs (28 px) and list options (32 px) sit below 44 px. That is acceptable on desktop and tight for touch, so it is an open item if mobile is a priority.
