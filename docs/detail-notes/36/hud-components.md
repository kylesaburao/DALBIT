# Brief 36: the shared HUD components (b3's contract)

Owner b3. Every screen HUD draws the spec's components (`docs/ui-spec/moonlight-hud/docs/design-system.md` section 5)
through these modules and never re-draws one. All are ModuleScripts in `studio/player/client` →
`ReplicatedStorage.DalbitPlayer.<Module>`, `--!strict`, beside `HudText` and `EdgeSlot`. Branch `b3-36-hud`
(worktree `../k-bbq-roblox-b3-36`); this file is the contract, the code lands on main as it's done.

## Rules every module keeps
- Sizes are the spec's px at Kit.Display.ReferenceHeight: put components under your panel's UIScale (as today).
- Every look value comes from Kit.Display (ReplicatedStorage.DalbitDisplay attributes) through `HudLook`, the only
  place that names them (b5's settled names, listed at the end).
- Every text inside a component is a `HudText` text (the screen-text gate).
- `X.new(parent, opts) -> handle`: `handle.root` is the top GuiObject (you set Position, AnchorPoint, LayoutOrder,
  and Size where the doc says the width is yours). Handles hold only connections on their own instances, so
  `handle.root:Destroy()` ends them; `X.destroy(handle)` does that.
- Callbacks are opts fields (`onActivated`, `onChange`, `onSelect`); the handle never fires them for a value set
  by code.
- `accent: Color3?`: a colour that replaces the lit LED (b4 passes Kit.Palette's violet: tab fill, switch, chip
  ring and fill, disc ring). Shared code never names Dance.
- States are names from `HudNames` (frozen tables), never strings written out.

## Requiring them (typed)
```lua
type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
local HudChips = require(ReplicatedStorage:WaitForChild(O.DalbitPlayer):WaitForChild(O.HudChips)) :: HudChipsApi
```
(add the module names to your area's names table, as `O.HudText` today).

## The modules

### HudNames: the shared names
- `State.Rest | Lit | Unavailable`: a chip, row action, footer, key, disc ring and text.
- `ChipKind.Chip` (36 px pill, 12 px padding, width from its label), `RowAction` (120 px, label centred),
  `Footer` (fills its parent's width, label centred), `Cancel` (footer-shaped, the 16% grey fill, full label),
  `Square` (36 x 36, an icon only).
- `PillSize.Small` (28 px, 12 px text) | `Large` (36 px, 14 px text).
- `Motion.Still | Breathe | Pulse` (the disc ring: still, 3.2 s at rest, 1.6 s when something is new).
- `IconSize.S | M | Default | L` (18, 22, 26, 34 px).
- `Attr.PromptOff`: a ProximityPrompt attribute; true = the house prompt renderer leaves it alone (b4's own-
  character JOIN prompt sets it).

### HudIcons: the drawn icon set (answer 4)
- `HudIcons.Name.<glyph>`: all 44 of the spec's ICONS (`source/generator/kit.py`): gear, badge, note, wave, moon,
  camera, minus, plus, meat, bottle, glass, bowl, cloche, bingsu, star, check, lock, toast, bow, point, cheer, laugh,
  heart, sparkle, chopsticks, cup, gift, dooropen, doorclose, user, run, jump, door, table, seat, pin, shuffle, glow,
  warn, eye, queue (the DJ LINE disc, brief 61 item 159), cross and info (the circled i; a Failed and an Info Notice,
  `docs/ui-spec/moonlight-hud/components.md` section 4), and deck (the DECKS disc, a turntable seen from above, brief 61
  item 198; `EdgeIcons` holds DECKS's and DANCE's glyphs apart). No chevron in the spec: draw it locally (b1).
- `HudIcons.new(parent, name, opts?) -> Frame`: opts `size` (an `IconSize` name or px; default `Default`),
  `role` (a HudText role; default Primary) or `color` + `transparency`. A square Frame of that size, the glyph's
  strokes (1.6 on the 24 grid, scaled; round caps) as child Frames.
- `HudIcons.tint(icon, role, tween?)` or `HudIcons.tint(icon, color, transparency, tween?)`.
- Shapes are data in `HudIconShapes` (generated from the spec by `tools/rs/bin/hudicons`, never hand-edited).

### HudChips: chips, actions, cancel, pills, tags, key caps
- `HudChips.chip(parent, opts) -> Chip`: opts `text?`, `icon?` (HudIcons name, `IconSize.S`), `kind` (ChipKind,
  default Chip), `state` (default Rest), `accent?`, `fill?` (true: the accent at 20% inside, b4's playing dance),
  `ink?` (true: an ink #121212 face instead of the 85% glass), `height?` (px, default ChipHeight; photo's 48),
  `maxWidth?` (px, Chip only: the chip fits its words up to maxWidth, then stays that wide and its label is cut short at the end; b1's invite picker, b2's GIFT chips),
  `size?` (the label's HudText.Size, default Chip; photo's Control), `key?` (a key cap after the label, RowGap apart:
  photo's UP [E]), `face?` (the label's `HudText.Face`, default Hud; World for an in-world chip such as the tablet's MENU
  button; the key cap and icon are unchanged), `keep?` (a `HudText.Keep` reason, as a pill's: a chip showing a player's display name keeps its case, also through `HudChips.text`; default none), `pressable?` (true: an Unavailable chip keeps its look but still fires
  onActivated, an unowned shop dance or locked item that opens the shop; default false), `onActivated?`. `root` is a TextButton; `icon` and `key` are the drawn
  icon and cap (or nil).
  On RowAction, Footer and Cancel a long label is cut short at its end inside the chip's width (one line, the room
  between ChipPaddingX each side, the icon and the key cap); `maxWidth` stays Chip-only. Corners stay fully round. The cap's ring follows the chip's state (Rest its own key ring, Lit the lit ring or
  accent, Unavailable the disabled ring); its label stays Primary.
  - `HudChips.state(chip, state, tween?)`, `HudChips.text(chip, text)`, `HudChips.fill(chip, on)`.
  - Lit = ring and text 100% (or the accent); Rest = ring 40%, text 55%; Unavailable = 20%, not clickable (unless `pressable`).
  - `HudChips.pending(chip, still) -> stop`: the chip's ring pulses (HudPulse.ring, in the accent or LED) until stop,
    which repaints the ring for the chip's state; `HudChips.state` leaves the ring alone meanwhile and the label and
    fill never change. `still` (reduce motion) holds the ring at its strong end.
- `HudChips.pair(parent, optsA, optsB) -> (Chip, Chip, Frame)`: two Footer or Cancel chips in equal halves, 8 apart
  (JOIN and NOT NOW, SWITCH and KEEP).
- `HudChips.pill(parent, opts) -> Pill`: `text`, `size` (PillSize), `icon?`, `keep?` (HudText.Keep). Glass 85%,
  ring at rest. `HudChips.show(pill, shown, tween?)`, `HudChips.text(pill, text)`.
- `HudChips.tag(parent, text, opts?) -> Tag` (`opts.keep?`, a HudText.Keep reason, as a pill's, for a tag holding a player's name): 20 px, 1 px ring 40%, 12 px text 55%.
- `HudChips.key(parent, key, opts?) -> Key`: a key cap, 28 px minimum, radius 6, ring 50%, 12 px text; `strong?`
  for over a busy scene. Real keys only (E, Q, WASD); gestures are words.

### HudTracks: tab track and list box
- `HudTracks.tabs(parent, opts) -> Tabs`: `labels: {string}`, `selected: number?`, `columns: number?` (default all
  in one row; more labels than columns wrap, radius 20), `ghost: {[string]: boolean}?` (20% with the crescent,
  not selectable), `unavailable: {[string]: boolean}?` (20%, no crescent, not selectable), `accent?` (the selected
  fill; ink text stays), `onSelect(index, label)`. Track 6% fill, 2 px
  border 10%, padding and gap 4, tabs 28 tall, no outline, 12 px label 55%; selected = solid LED (or accent) with
  ink text. Width is yours (`root.Size` X); height follows the rows.
  - `HudTracks.select(tabs, index)`, `HudTracks.ghost(tabs, label, ghosted)`,
    `HudTracks.available(tabs, label, available)`.
  - `HudTracks.pendingTab(tabs, index, still) -> stop`: an LED outline (HudPulse.outline) on that tab until stop. Tabs
    have no outline otherwise.
- `HudTracks.list(parent, opts) -> List`: `items: {{ name: string, state: string?, key: string? }}`, `selected: number?`,
  `rows: number?` (default 3), `keep?` (HudText.Keep.Track for track titles), `repress?` (default false: a press on the
  selected option reaches onSelect too, for a list whose selected option is a live action, as VISIT's act on stage;
  HudLayout.listPress), `onSelect(index)`. 32 px options 4
  apart, two-digit number and name, the selected one LED-filled with ink and its state on the right (PLAYING),
  a thin scrollbar; radius 18; no count. Height = rows x 32 + (rows - 1) x 4 + 12.
  - `HudTracks.items(list, items)`, `HudTracks.choose(list, index, state?)`, `HudTracks.scrollTo(list, index)`.
    `items` keeps each option's row by its key (`key`, default its name; HudLayout.rowPlan), so a hover or press on a
    row survives a refresh; only rows of options gone are destroyed and only new options get rows.
  - `HudTracks.pendingOption(list, index, still) -> stop`: an outline (HudPulse.outline) on that option's row until stop,
    in LED, or ink while the row is the selected, LED-filled one, its colour following the selection. Options have no
    outline otherwise. The outline stays on the row through `items`; a row destroyed takes it along.

### HudInputs: stepper, switch, slider, field
- `HudInputs.stepper(parent, opts) -> Stepper`: `value`, `max`, `min?` (0), `onChange(value)`. 120 px capsule, 30 px
  minus and plus (HudIcons), readout "2 / 10"; minus off at min, plus off at max, ring lit above 0.
  `HudInputs.setValue(stepper, value)`, `HudInputs.setMax(stepper, max)`.
- `HudInputs.switch(parent, opts) -> Switch`: `on`, `accent?`, `onChange(on)`. 44 x 24, thumb 14; off ring 40% thumb
  50%, on full ring thumb right. `HudInputs.setOn(switch, on)`.
- `HudInputs.slider(parent, opts) -> Slider`: `label`, `value` (0..1), `readout: (value) -> string`,
  `snaps: {number}?` (values it snaps to while dragged), `notches: {number}?` (0..1, drawn under the rail),
  `ticks: {{ text: string, at: number }}?` (first pinned left, last pinned right, the rest centred on their
  notch), `accent?`, `onChange(value, final: boolean)` (final on release). Label row (label left, readout right, both Primary),
  12 px rail with 1 px border, LED fill, 20 px knob; knob and fill end at 10 + (width - 20) x value. Width is yours.
  `HudInputs.setValue(slider, value)`. `HudInputs.setNotches(slider, notches?, snaps?, ticks?)` redraws the notches and
  ticks and replaces the snap list in place, no rebuild (nil = none, as at construction; the height follows the ticks).
- `HudInputs.field(parent, opts) -> Field`: `text?`, `placeholder?`, `keep?` (default HudText.Keep.Typed),
  `onSubmit(text)`. 36 px pill, ring 30%; `field.box` is the TextBox. Width is yours.

### HudLines: rule, highlight row, LED strip
- `HudLines.rule(parent, opts?) -> Frame`: 1 px at 18%; `vertical?` with `length?` (16 or 32). Width is yours.
- `HudLines.highlight(parent) -> Frame`: the 8% row, radius 12, padding 8 x 12, its -12 side margin built in; put
  the row's content inside it. `HudLines.lit(row, on)`.
- `HudLines.strip(parent, opts) -> Strip`: the LED announcement strip, 28 px, 85% glass, no ring, 1 px full bottom
  line, a faint second line as its glow (answer 14), 12 px text, `keep?` (Typed for the staff banner); `strip.label`
  is its TextLabel, one line truncated at its end. `HudLines.text(strip, text)`.

### EdgeDisc: the right-edge disc (01, 02)
- `EdgeDisc.new(parent, opts) -> Disc`: `name` (its Kit.Display.EdgeButtons name), `icon` (HudIcons name), `label`
  (the hover label, e.g. "MOON"), `accent?` (DANCE: violet ring while lit), `onActivated`. 64 px, 2 px ring,
  26 px icon; hover (mouse) shows the label as a Small pill 8 px left and lifts the ring to 75%.
  `root` is the disc; place it with `EdgeSlot.place` as today.
  - `EdgeDisc.lit(disc, on)` (panel open: full ring and icon), `EdgeDisc.motion(disc, motion)` (HudNames.Motion:
    MOON breathes at rest and pulses when something is new; still under reduce motion).
  - `EdgeDisc.state(disc, state)` (a HudNames.State: ring, icon and label at that state's strength).
  - `EdgeDisc.level(disc, level?)`: an outside level 0..1 drives the ring and glow each call instead of the motion
    (DANCE breathing with the club's Swell, brief 27), the faint second ring clear to RuleTransparency. At rest the
    ring goes RingTransparency to RingLitTransparency in its resting colour; lit, it keeps the lit colour (the accent
    when given, else RingLit) and goes HoverRingTransparency to RingLitTransparency, the glow ring in that colour too.
    Hovered, unavailable or under reduce motion it holds that look still; nil hands back to `EdgeDisc.motion` at rest
    and the still lit look while lit.
  - The "something new" signal is b2's (MoonRing / MoonHudState): b2 calls `EdgeDisc.motion(disc, Pulse)`.

### HudPulse: the one pending pulse
- `HudPulse.ring(ring, colour, still) -> stop`: drives an existing UIStroke from RingLitTransparency to
  PendingRingLowTransparency and back over PendingPulsePeriod, looped; `still` holds it at RingLitTransparency. stop
  ends the motion and leaves the stroke's paint to its owner.
- `HudPulse.outline(button, colour, still) -> (stop, stroke)`: a new RingWidth stroke inside the button's edge under
  the same pulse; stop also destroys it.
- `HudChips.pending` and `HudTracks.pendingTab`, `pendingOption` draw with these; a caller holds no look of its own.

### HudLook and HudLayout (internal; usable)
- `HudLook`: the components' Kit.Display values by name (`HudLook.Name`, `number`, `color`, `text`), and
  `HudLook.textLook(role) -> (Color3, number)`: a HudText role's colour and transparency.
- `HudLayout`: pure geometry the offline tests drive (`studio/player/tests/hud_layout.luau`): knob position,
  list height and scrollbar thumb, stepper parts, tab rows, hover label place, and the list box's press and row rules
  (listPress, rowPlan).

## The house prompt look (answer 15, panel 16)
One client script, `studio/player/client/HousePrompts.client.luau`, sets `Style = Custom` on every
ProximityPrompt in the workspace (at start and on DescendantAdded, before it shows) and draws the spec's prompt (key
cap E + action, sub-line from ObjectText) on PromptShown. Prompt makers change nothing: no tag needed. A prompt with
`HudNames.Attr.PromptOff` true is left alone (b4's own-character JOIN prompt sets it instead of drawing nothing by
Style alone).

## HudText faces
- `HudText.Face.Hud | World`: Hud (HudFont at HudFontWeight) for every screen text; World (LabelFont at
  LabelFontWeight) for an in-world SurfaceGui's text. `HudText.new` takes `face?` (default Hud). Each name is typed as
  its own singleton (`HudText.Face.World: "World"`), so callers pass it as a `HudText.Face` through the typed require
  with no cast; `export type Face = "Hud" | "World"`.
- `HudText.width(text, size, keep?, face?)`: the px width of a text as shown, for sizing a chip or a display's row.

## Kit.Display names the components read (b5's, settled)
`HudLook.Name` lists them; the values live only in Kit.Display.
- Faces and colours: HudFont, HudFontWeight, LabelFont, LabelFontWeight; Led, Glass, Button, InvertInk, PlatePanel,
  PlateSolid.
- Strengths: GlassTransparency, ButtonTransparency, RingLitTransparency, RingTransparency, RingDisabledTransparency,
  TextSecondaryTransparency, TextDisabledTransparency, PlateSolidTransparency, RuleTransparency,
  TrackFillTransparency, TrackBorderTransparency, CancelFillTransparency, HighlightTransparency,
  HoverRingTransparency, KeyRingTransparency, FieldRingTransparency, RailFillTransparency, RailBorderTransparency,
  AccentFillTransparency, StripGlowTransparency, PendingRingLowTransparency.
- Lines and padding: RingWidth, Hairline, IconStroke; TagPaddingX, KeyPaddingX, PillLargePaddingX, StripPaddingX.
- Sizes: Unit, RowGap, SectionGap, PanelPadding, LabelHeight, CornerRadius, ButtonSize, KnobSize, ChipHeight,
  ChipPaddingX, RowActionWidth, PillSmallHeight, KeyCapSize, KeyCapRadius, TagHeight, StripHeight, TabHeight,
  TrackPadding, TrackRadius, ListRadius, OptionHeight, OptionRows, ScrollBarWidth, ScrollThumbMin,
  StepperButtonWidth, SwitchWidth, SwitchHeight, SwitchThumb, RailHeight, SliderHitHeight, IconSmall, IconMedium,
  IconRegular, IconLarge, TitleTextSize.
- Motion: BreathePeriod, PulsePeriod, PendingPulsePeriod.
