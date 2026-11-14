# The house UI component hierarchy

Brief 61 items 112, 171, 173, 175, 176 and 177; `docs/ops/ui-loop.md` section 2. The user: "There HAS to be a clear component
hiearchy that is reused rather than a random lazy list", "There are A LOT of button sizing inconsistences", and, on
the item pane: "everything is literally crammed together and there is no visual hiearchy".

Every HUD screen is built from the components below, in the boards and in the code. The drawing is
[`Components.dc.html`](Components.dc.html), which shows each component once with its anatomy, sizes and states. A
screen board draws instances of these and never its own variant. A screen that needs something new adds a component
or a variant here first, then draws it.

Sizes are px at `Kit.Display.ReferenceHeight` (720), on the 4 px `Unit`. Each `Kit.Display` name in `code` is the
single source of its number; the px beside it is only a reading aid. Names marked **new** are missing from Kit today
(section 8 lists them).

## The tree

```
tokens          Kit.Display: colours, text tiers, the spacing ladder, heights, widths, radii, motion
└─ primitives   Text (on a tier) · Icon · Amount (coin or R$ and number) · Tag · KeyCap · Rule
   └─ controls  Button (6 roles, 1 height, 5 widths) · Toggle · Pill · Disc · Stepper · Slider · Field
      └─ groups ActionStack · PriceBlock · PaneHeader · Notice · Track · ListRow
         └─ containers  Pane · EdgePanel · Card · SlotPill (Emergency, Status, Toast, Bar) · Strip
            └─ screens  compose containers; own only their listed instruments (section 6)
```

Rules at every level:

- A level uses only the levels above it. A group places controls and never restyles one. A container places groups.
  A screen places containers.
- Each look has one owner. A colour, size or gap comes from the component that owns it, never from a screen.
- The spacing ladder doubles at each step, so the room around a group is twice the room inside it.
- A view has at most one filled button (`ButtonRoles.oneFilled`).
- A container keeps one height in all its states, its tallest. Its spare room stays at the bottom (item 177.2).
- A panel never lays out under its reference size, on any input (`PanelMinScale`).

## 1. Tokens

### 1.1 Colours

These are the existing `Kit.Display` colours. There is no new colour.

| Use | Token | Value |
|---|---|---|
| Glass | `Glass`, `GlassTransparency`, `GlassTransparencyDay` | #141618 at 85 %, 95 % by day |
| Glass edge | `GlassEdge`, `GlassEdgeTransparency` | Led at 30 % |
| Led (text, rings) | `Led` | #DEE4EC |
| Ink on a lit field | `InvertInk` | #121212 |
| SPEND | `ButtonSpend*` from `Palette.Brass` | #B59258 |
| ROBUX | `ButtonRobux*` from `Palette.RobuxGreen` | #3FA66B |
| DANGER | `ButtonDanger*` from `Palette.DangerRed` | #D24A3A |
| Selected or pressed tint | `SelectedFillTransparency` | Led at 14 % |
| Hover tint | `HighlightTransparency` | Led at 8 % |

Text strengths are `TextPrimary` 100 %, `TextSecondary` 55 % and `TextDisabled` 20 %. Ring strengths are `RingRest`
40 %, `HoverRingTransparency` 75 %, `RingLit` 100 % and `RingDisabled` 20 %.

### 1.2 Text tiers (the hierarchy)

There are seven tiers, told apart by size and strength. Roblox text has no letter-spacing (item 136), so boards draw
every tier at one letter-spacing, 0.04 em, and never use spacing as a cue. Every tier uses one face, `HudFont` at
`HudFontWeight`, in capitals.

| Tier | Size token | px | Strength | Used for | Rank (item 177.4) |
|---|---|---|---|---|---|
| FIGURE | `TitleTextSize` | 56 | Primary | the one large number of a view (balance, lift floor) | — |
| TITLE | `MessageTextSize` | 18 | Primary | a pane's subject: the item name, a confirm's question; a list's section title (GOALS, STATS, EVENTS) | 1 name |
| VALUE | `ChipTextSize` | 14 | Primary | the key value: the price Amount, BPM, a time, a list row's name, a fact row's number | 2 price |
| ACTION | `LabelTextSize` | 12 | the role's | a Button's words | 3 actions |
| HEADING | `LabelTextSize` | 12 | Primary | a Notice's words, a SlotPill's words; a row name stepped down to fit | — |
| META | `LabelTextSize` | 12 | Secondary | tags, counts, a reward, status words, field names, hints | 4 meta |
| CONTROL | `ControlTextSize` | 24 | Primary | photo mode's overlay only | — |

Each step down the rank is smaller, or (meta) dimmer: name 18, price 14, actions 12, meta 12 at 55 %. A button's fill
or ring sets it apart from the price; its words never outsize the price. Strength modifiers are Full (the tier's own),
Rest (Primary to Secondary, 55 %) and Dim (Disabled, 20 %).

### 1.3 Spacing ladder

The ladder has four steps, each double the one before.

| Step | Token | px | Between |
|---|---|---|---|
| Tight | `TightGap` **new** (= `Unit`) | 4 | coin and number; a name and its own meta line; price and its META line |
| Inner | `RowGap` | 8 | buttons in a stack; list rows; label and value |
| Group | `SectionGap` | 16 | groups inside a container (header to body, PriceBlock to stack) |
| Block | `BlockGap` **new** (= 8 `Unit`) | 32 | a container's blocks (preview to price; a compact Pane's columns) |

Container insets: `PanelPadding` is 20 inside a Pane, `ScreenMargin` is 16 from the screen edge, and `ButtonGap` is 16
between discs and between a disc and its panel. A Track's `TrackPadding` (4) is inside a control and is not a gap
between groups.

### 1.4 Heights, widths and radii

| Token | px | Owner |
|---|---|---|
| `ButtonHeight` **new** (= `TargetHeight`) | 44 | every Button of every role (item 177.1); Pill, ListRow, Notice, SlotPill |
| `StackWidth` **new** (= 70 `Unit`) | 280 | every ActionStack; a Half is (280 − 8) / 2 = 136 |
| `PaneWidth` **new** (= `StackWidth` + 2 `PanelPadding`) | 320 | every stack-holding Pane: its content is the stack's width |
| `RowActionWidth` | 120 | a Stepper; a Button in a wide list's own action column |
| `PillSmallHeight` | 28 | a compact Button's face (inside a SlotPill only) |
| `SlotBarHeight` **new** (= `ButtonHeight` + 2 `TrackPadding`) | 52 | the hall strip Bar |
| `TagHeight` | 20 | a Tag |
| `ButtonSize` | 64 | a Disc |
| `CornerRadius` | 12 | Pane, Card, EdgePanel |
| fully round | — | Button, Pill, ListRow, Tag, Disc, SlotPill |
| `CoinMin` **new** | 10 | the coin's smallest height |

`StackWidth` fits the longest stacked label, BUY R$ 10,000 at ACTION (about 133 px at `TextAdvanceEstimate`). A Half
fits LEAVE DECKS (about 116 px).

### 1.5 Scale

Every component scales with its screen's UIScale `s` = height / 720, clamped to `MinScale`..`MaxScale` (0.7..1.4). A
panel and everything in it lays out at `max(PanelMinScale, s)` (`PanelMinScale` **new** = 1) on every input, so text
never drops under 12 device px and no target under 44. A panel too narrow for its wide layout at that scale goes
compact (5, Pane), never smaller. Discs keep `s`, so at the minimum scale a disc is 64 × 0.7 = 45. The board's
section 6 tabulates every component on the full screen matrix (ui-loop metric 1): 1280 x 720, 1280 x 600, 1366 x 768,
1920 x 1080, 1024 x 768, 844 x 390 and 667 x 375.

### 1.6 Motion

| Token | Value | What it times |
|---|---|---|
| `InvertFade` | 0.25 s | state fades |
| `PendingDelay` **new** | 0.3 s | the wait before a pending state shows; today it is `Kit.MoonPanel.PendingDelaySeconds` |
| `PendingPulsePeriod` | 0.5 s | the pending pulse |
| `ConfirmGuard` **new** | 0.4 s | how long a CONFIRM ignores input after it appears; today it is `Kit.MoonPanel.ConfirmGuardSeconds` |

With reduce motion on there are no tweens, and the pending pulse holds steady.

## 2. Primitives

Every component is a Fusion function `(scope, props) -> root`. `scope` is a Fusion scope the caller makes with
`Fusion.scoped(Fusion)`; everything the component makes is cleaned with it (`Fusion.doCleanup(scope)`). Props are
`HudProps.luau`'s. A prop typed `UsedAs<T>` is a plain value or a Fusion state object: the component follows every
change of a state it was given and keeps nothing the caller must set again. The caller places the root with
`scope:Hydrate(root)({ LayoutOrder = ..., Position = ... })` or by parenting it under a layout. The types of the
spec records are `HudTypes.luau`'s, the names `HudNames.luau`'s.

```luau
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local scope = Fusion.scoped(Fusion)
local text = scope:Value({ tier = "Title", text = "Gift to" })    -- a state the caller owns
local label = HudType.Label(scope, { spec = text })               -- text:set(...) updates the label in place
label.Parent = body
-- on close: Fusion.doCleanup(scope)
```

### Text

```luau
export type TextSpec = { tier: Tier, strength: Strength?, text: string, keep: string?, align: Align? }
-- Tier: "Figure" | "Title" | "Value" | "Action" | "Heading" | "Meta" | "Control"; Strength: "Full" | "Rest" | "Dim"; Align: "Left" | "Right"

HudType.Label(scope: Scope, props: { spec: UsedAs<TextSpec>, fit: { width: UsedAs<number>? }? }) -> TextLabel
HudType.look(tier: Tier, strength: Strength?) -> { size: HudNames.TextSizeName, role: HudNames.TextRole }  -- pure
```

Tokens: the tier's size token (1.2), `Text<Role>` and `Text<Role>Transparency`, `HudFont`, `HudFontWeight`. The words are
capitals unless `keep` names a `HudText.Keep` reason. Pure rules: `HudTypeRules`. It is built on `HudText`, which
stays the only way any text is made.

Without `fit` a label is as wide and tall as its words. With `fit` (item 186.3) it is one line in a width: `fit.width`
(px at `ReferenceHeight`), or with none the width its parent lays it out at; its size is then its parent's to set.
`HudTypeRules.fit` is the one owner of how a text fits a width. The words take the spec's tier where they fit, else the
next tier down (TITLE to VALUE, VALUE to HEADING), and past that they are cut in code to whole words before `...`
(a single word too wide on its own to whole characters), measured by `HudFontMetrics` (the HUD face's Studio-measured
advances) with `HudTypeRules.box`'s one px of slack. The words a label is given then fit it whole, so its `TextFits`
holds: a text never wraps and never uses the engine's `TextTruncate`. The DJ panel's rows fit the same way
(`MixPanelText`).

### Icon

`HudIcons.new(parent, name, { size: IconSize, role: TextRole })` stays as it is today. Sizes are S 18, M 22,
Default 26 and L 34 (`IconSmall` to `IconLarge`), with `IconStroke` 1.6. An icon takes the text role of the words
beside it.

### Amount (item 171)

The currency coin and its number make one unit that never splits.

```luau
export type AmountSpec = {
	currency: "Moon" | "Robux",
	value: number,             -- thousands commas; 10,000,000 and up as 10.0M
	tier: Tier,                -- "Figure" | "Title" | "Value" | "Meta"
	strength: Strength?,
	sign: boolean?,            -- a leading + or − (rewards, pay)
}
HudAmount.Amount(scope: Scope, props: { spec: UsedAs<AmountSpec> }) -> Frame
```

A new `value` updates the number in place; a new tier or strength draws the run anew. Pure rules: `HudAmountRules`.

- **Moon:** the coin image comes before the number. It is `MoonCoinImage` **new**: a round coin with a crescent cut
  out, white so it tints. Its height is the tier's cap height (`HudFontCapHeight` **new**, Montserrat's 700 / 1000),
  but never under `CoinMin` (10). It is tinted the text's colour and transparency, sits `TightGap` before the number,
  and its accessible name is MOON. Until `MoonCoinImage` is set, the word MOON stands in its place.
- **Robux:** R$, a space, then the number, in the same tier. R$ appears nowhere else.
- An Amount never wraps. A column of Amounts right-aligns on the end of the number.
- An Amount is as wide as its model (`HudAmountRules.width`, `HudFontMetrics`) from its first frame, so a column sized
  from that model keeps `SectionGap` either side of it (GOALS' count, reward and action columns). Each word is measured
  at the size it is drawn at and its box rounded up to the whole px (`AmountRules.layout`), so the engine's text fits it.

### Tag, KeyCap, Rule

- **Tag** (`HudChips.tag`): `TagHeight` 20, META words, `TagPaddingX` 8 each side, fully round. It has a `Hairline`
  ring at `RingTransparency`, or no ring for a plain status word. It is status only, never pressed: NEW, OWNED, PASS,
  a clock.
- **KeyCap** (`HudChips.key`): `KeyCapSize` 28, `KeyCapRadius` 6, a ring at `KeyRingTransparency`. It is a key hint
  (E, LB, RB) beside a Button's words or a world prompt.
- **Rule** (`HudLines.rule`): a `Hairline` at `RuleTransparency`.

## 3. Controls

### Button

There is one button. Every pressable word or icon in a HUD panel is a Button.

```luau
export type Role = "Primary" | "Secondary" | "Tertiary" | "Spend" | "Robux" | "Danger"
export type Width = "Stack" | "Half" | "Row" | "Fit" | "Panel"
export type State = "Rest" | "Lit" | "Unavailable" | "Pending"
export type ButtonSpec = {
	role: Role,
	main: boolean?,          -- Spend and Robux only: the view's main action, filled (Primary is always filled)
	text: string?,           -- ACTION words
	price: AmountSpec?,      -- after the words: a Robux price as words (BUY R$ 199, GIFT R$ 199), or a MOON price as
	                         -- the coin Amount (DJ LINE's UNLOCK, the coin, 2,500: state 17)
	icon: string?,           -- a HudIcons.Name at IconSize.S before the words; alone, a square ButtonHeight button
	key: string?,            -- a KeyCap after the words
	state: State?,           -- default Rest
	onActivated: () -> (),
}
HudButton.Button(scope: Scope, props: { spec: UsedAs<ButtonSpec>, width: Width, compact: boolean? }) -> TextButton
```

A price follows the words in the same line: Robux as its words (`RobuxActionFormat`), MOON as the Amount run, the coin
then the figure (`SpendActionFormat`; `HudAmountRules.action`). A spend CONFIRM still reads CONFIRM alone: its amount
is the PriceBlock's (item 179.3).

The button follows its `spec` state: role, words, price, icon, key and state all change in place. Pending starts the
pulse after `PendingDelay`; any other state stops it. `onActivated` runs only in a state that takes a press (Rest,
Lit). `width` and `compact` are fixed for the button's life; the placing group sets them, never the screen. Pure
rules: `ButtonRoles`.

Anatomy, from the outside in:

- the hit box: `ButtonHeight` tall and as wide as the width rule;
- the face (fill);
- the ring, `RingWidth` inside the edge;
- the words: ACTION, centred, or left-aligned when there is an icon;
- the focus ring: `RingWidth`, `ButtonFocusGap` outside the edge, in the role's `Focus` colour;
- the pending outline (`HudPulse.outline`).

Roles (item 112, collapsed to six; item 177.1, one height):

| Role | Face | Ring | Words | Focus | Use |
|---|---|---|---|---|---|
| PRIMARY | solid Led | Led | ink | Led | the view's one main action that spends nothing: EQUIP, ACCEPT, REJOIN DJ LINE |
| SECONDARY | glass | Led 40 %, lit 100 % | 55 %, lit 100 % | Led | the default; every pair's keep or back-out half: GIFT, CANCEL, NO, STAY, DECLINE |
| TERTIARY | none | none | 100 % | Led + 14 % tint | minor and navigation, outside stacks: BACK, MORE |
| SPEND | ring: glass; `main`: solid Brass | Brass 100 % | ring: Brass; `main`: ink | Brass | spends MOON or leads to it: BUY, CONFIRM, SEND (a gift), GET MOON, TRY AGAIN (a buy) |
| ROBUX | ring: glass; `main`: solid green | green 100 % | ring: green; `main`: ink | green | spends Robux: BUY R$ 199, a MOON pack, a pass |
| DANGER | glass | DangerRed 100 % | 55 %, lit 100 % | DangerRed | risky or irreversible: SKIP DJ, the vote YES, LEAVE DECKS, CLOCK OUT |

`main` is the filled look of SPEND and ROBUX. A view's one filled button is PRIMARY, SPEND `main` or ROBUX `main`,
never two.

Every role is `ButtonHeight` (44) everywhere. The role shows by fill, ring and colour only.

Widths:

| Width | px | Placed by |
|---|---|---|
| Stack | `StackWidth` 280 | ActionStack |
| Half | (`StackWidth` − `RowGap`) / 2 = 136 | ActionStack's pair row |
| Row | `RowActionWidth` 120 | a wide list's own action column (GOALS CLAIM); the Bar. Never in a 320 Pane |
| Fit | its words + 2 `ChipPaddingX`, at least `ButtonHeight` | PaneHeader (BACK, MORE); SlotPill (compact) |
| Panel | the lift-slot Pane's content width: `Kit.Lifts.Hud.Width` less 2 (`RingWidth` + `PanelPadding`), 188, or the Pane's wider content | the lift HUD's floor chips; the sky car panel (brief 68) |

**Compact** is for SlotPill only (item 173). The face is `PillSmallHeight` 28 tall with `ChipPaddingX` 12 each side
and ACTION words in the role's colours. The hit box is the SlotPill's full `ButtonHeight`.

States:

| State | Ring roles (SECONDARY, SPEND, ROBUX, DANGER) | Filled (PRIMARY, `main`) | TERTIARY |
|---|---|---|---|
| Rest | role's ring | solid face | words only |
| Hover (mouse) | 8 % Led tint; SECONDARY ring to 75 % | 8 % ink overlay | 8 % Led tint |
| Pressed | 14 % Led tint | 14 % ink overlay | 14 % Led tint |
| Focus (gamepad, keyboard) | role's focus ring outside | role's focus ring outside | Led focus ring and 14 % tint |
| Lit (SECONDARY, DANGER: GIFT open, WORN) | ring 100 %, words 100 % | — | — |
| Unavailable | glass, `RingDisabled`, 20 % words; no press | the same (the fill goes) | 20 % words |
| Pending | after `PendingDelay` the outline pulses every `PendingPulsePeriod`; the words stay; no press | an `InvertInk` outline `RingWidth` inside the face's edge pulses, so it shows on the fill | the words pulse (it has no outline) |

Drawn with `HudChips.dress` (face and ring) and `HudChips.focus` (the gamepad focus ring), `HudPulse`, and
`ButtonRoles`.

### Toggle

On or off: REDUCE MOTION, a staff switch. It is `HudInputs.switch`: a `SwitchWidth` 44 x `SwitchHeight` 24 track
with a `SwitchThumb` 14 thumb, on the right of a `ButtonHeight` row whose whole width is the hit area. The label is
HEADING, on the left. States: off, on, hover (8 % tint, ring 75 %), pressed (14 % tint), focus (Led ring round the
row), unavailable (20 %), and pending (the ring pulses until the server answers).

```luau
export type ToggleSpec = { label: string, on: boolean, onChange: (boolean) -> () }
HudToggle.Toggle(scope: Scope, props: { spec: UsedAs<ToggleSpec> }) -> TextButton
```

The caller owns `on`: the switch follows `spec`. A press anywhere on the row flips the switch at once and calls
`onChange` with the new value. It has no maths of its own, so no rules module.

### Pill

A Pill is one choice in a Track, picking one of N: tabs, ON ME / ON SHOW, slots, filters. It is never a button with a
role. It is `ButtonHeight` 44, fully round, as wide as its words plus 2 `ChipPaddingX` and at least 44, with HEADING-size
words. States:

- rest: 55 % words;
- hover: 8 % tint;
- pressed: 14 % tint;
- selected: 14 % tint, 100 % words;
- focus: Led ring outside;
- unavailable: 20 %;
- ghost: 20 % with the crescent, not selectable;
- pending: the Led outline pulses (`HudTracks.pendingTab`).

Pills are made by a Track (`HudTracks`), never alone.

### Disc

The right-edge disc is `EdgeDisc` as today: `ButtonSize` 64, a glass face, a `RingWidth` ring and an `IconRegular`
icon, with its word shown on hover only. States: rest (40 %), hover (75 % and its word), pressed (14 %), open (lit),
focus, and breathe or pulse. A disc is never unavailable or pending: a disc that can't open is hidden
(`EdgePresence`). `EdgeSlot` places it.

### Stepper, Slider, Field

These stay as `HudInputs` draws them:

- **Stepper:** `RowActionWidth` x `ButtonHeight`, its minus and plus `StepperButtonWidth`. The minus is off at the
  minimum, and the ring is lit above 0.
- **Slider:** a `SliderHitHeight` band, a `RailHeight` rail and a `KnobSize` knob, with a HEADING label and value row
  above.
- **Field:** a `ButtonHeight` box with its ring at `FieldRingTransparency`, lit on focus.

Each takes the shared states: hover (8 %), focus, unavailable (20 %).

## 4. Groups

### ActionStack

This is the only way buttons stand together in a container (item 175).

```luau
export type StackRow =
	{ kind: "One", button: ButtonSpec }
	| { kind: "Pair", keep: ButtonSpec, commit: ButtonSpec }  -- two choices; the filled one, if any, is `commit`
	| { kind: "Notice", notice: NoticeSpec }
HudActionStack.ActionStack(scope: Scope, props: { slots: number, rows: UsedAs<{ StackRow }> }) -> Frame
HudActionStackRules.height(slots: number, buttonHeight: number, rowGap: number) -> number  -- pure
HudActionStackRules.check(rows: { StackRow }, slots: number) -> (boolean, string?)        -- pure: the first house rule broken
```

`slots` is fixed for the stack's life. `rows` is a state: rows swap in place and the size never changes. Rows that
break `check` warn with the rule; the first `slots` rows are drawn.

- The stack is `StackWidth` wide. Every button in it is Stack wide or, in a pair row, Half wide.
- Pairs (item 177.3) are two equal halves filling the width. A pair is any two choices with at most one filled, and
  the filled half stands on the right, so a confirm reads CANCEL | CONFIRM. The left half is the `keep` spec: a ring
  button (SECONDARY CANCEL, NO, STAY, DECLINE, or another ring role) or, with no filled half, either choice. The
  right half is `commit`, in its role (CONFIRM, YES, LEAVE DECKS, ACCEPT). Focus lands on the left half.
- A Notice takes one row (slot). A follow-up action is a Stack Button in the next row.
- Rows are `ButtonHeight` tall and `RowGap` apart. The height is `slots × ButtonHeight + (slots − 1) × RowGap` and is
  fixed: a state with fewer rows leaves its room empty at the bottom.
- Order: the filled button, if any, on top, then ring roles. TERTIARY never stands in a stack.
- A stack holds at most one filled button.

### PriceBlock

What a spend costs and what it leaves. It sits right above the stack that pays it (item 171, purchase integrity).

```luau
export type PriceSpec = {
	price: AmountSpec?,                 -- VALUE tier; none: the META line alone (a held pass)
	meta: { kind: "Left", amount: AmountSpec }    -- on a confirm: LEFT and the balance after
		| { kind: "Need", amount: AmountSpec }    -- when short: NEED and the shortfall
		| { kind: "Have", amount: AmountSpec }    -- YOU HAVE and the balance
		| { kind: "Becomes", amount: AmountSpec } -- BECOMES and the balance with a pack
		| { kind: "Status", text: string }?,      -- OWNED, NOT ON SALE YET
}
HudPriceBlock.PriceBlock(scope: Scope, props: { spec: UsedAs<PriceSpec> }) -> Frame
```

Both lines follow `spec` in place. Pure rules: `HudPriceBlockRules`.

It has two lines `TightGap` apart: the price (a VALUE Amount) and one META line. Its height is fixed, so the META
line's room stays when that line is empty: VALUE line box 20, `TightGap` 4, META line box 16, which is 40. A text
line's box sits on the grid: `ceil(size × LineHeight / Unit) × Unit`, so 24 for TITLE, 20 for VALUE and 16 for
LABEL. It sits
`SectionGap` above the ActionStack. A MOON CONFIRM half reads CONFIRM; the amount it spends is this block's price
(open item 3).

### PaneHeader

```luau
export type HeaderSpec = {
	title: string,                 -- TITLE
	back: (() -> ())?,             -- a TERTIARY Fit BACK at the left
	tag: string?,                  -- a META status word on the right content edge
	trailing: ButtonSpec?,         -- one TERTIARY Fit button at the right (MORE), or a Disc's lit copy on a phone
}
HudPaneHeader.PaneHeader(scope: Scope, props: { spec: UsedAs<HeaderSpec> }) -> Frame
```

A part is made or ended as `spec` gains or drops it. A `trailing` button that isn't TERTIARY warns. Pure rules:
`HudPaneHeaderRules`.

The header is `ButtonHeight` tall, so BACK and MORE fit. The tag and trailing button end on the content edge that the
stack and right-aligned values share. `SectionGap` follows it.

### Notice

A Notice shows a result or a state in place of an action. It is never a disabled button ("Status is plain text").

```luau
export type NoticeSpec = { kind: "Done" | "Failed" | "Info", text: string, detail: string? }
HudNotice.Notice(scope: Scope, props: { spec: UsedAs<NoticeSpec> }) -> Frame
```

A new `kind` swaps the icon. Pure rules: `HudNoticeRules`.

It is one stack slot, `ButtonHeight` tall: an `IconSmall` icon in the words' role, then `RowGap`, then HEADING words
and optional META detail (a state or a number, never an explanation). It has words only. Its follow-up action (TRY AGAIN, PICK AGAIN) is a Stack Button in the
next slot. Examples: BOUGHT, GIFT SENT, BUY FAILED, ECLIPSE ONLY.

### Track

A Track holds Pills. It is `HudTracks.tabs` and `HudTracks.track` as today: a `TrackFill` well with a `TrackBorder`
line, `TrackPadding` 4 inside and between the pills, fully round on one row and `TrackRadius` on more. It is only as
wide as its pills, each pill as wide as its words and its padding (never under `TargetHeight`). The MOON panel's tab
track sizes each pill from its words' measured width (`HudFontMetrics`, the track's `widths`), so the drawn track is
the one its fit reads: compact, the pills keep `CompactTabPaddingX` however narrow the room beside the balance and
SAVING OFF's Tag, which always shows its words (`MoonLayout.headerFit`; PhoneStats, PhoneGoals). Where the track is
wider than its room it scrolls across inside it: the room keeps the track's well, line and round caps
(`HudTracks.frame`) and the pills scroll inside the line (a `bare` track, `MoonLayout.scrollTrack`, its canvas the
model's width) with a `ScrollFade` (24) fade at each end where more lies past, the least that shows the selected pill
whole and clear of those fades (`MoonScrollRules.tabScroll`). Each faded end cuts an unselected pill's words by half the
fade or more, as the phone boards draw it (PhoneItem at 667, PhoneStats), so the next pill always shows: the room is
narrowed where it would cut none (`MoonScrollRules.trackView`, one width for every selected tab) and the scroll moves to
the nearest that cuts so (`MoonScrollRules.trackScroll`); never the track's own ends. The phone slot Track (PhoneShop) keeps its well, line and round caps on a fixed strip (`HudTracks.frame`) and
scrolls its pills inside the line (a `bare` track), the fades inside the caps, the chosen slot in view; each slot Pill
is its words' measured width and `ChipPaddingX` each side, `TrackPadding` apart (`MoonShopRules.stripPills`).

### ListRow

One row of a list. A list holds three kinds of row (`HudListRules.kind`): pick, action and fact. The moments queue
draws a fourth, read-only two-line Queue row.

```luau
export type ListRowSpec = {
	name: string, detail: string?, keep: string?, state: "Rest" | "Selected" | "Unavailable",
	count: string?, amount: AmountSpec?, action: ButtonSpec?, tag: string?,  -- an action row
	value: string?,   -- a fact row (Selected: the current one, its label at full)
}
export type ListColumns = { count: number, amount: number, action: number }
HudList.List(scope: Scope, props: {
	rows: UsedAs<{ ListRowSpec }>, onPick: (index: number) -> (), columns: ListColumns?,
}) -> ScrollingFrame
```

The caller owns the rows' states: a pick sets its own row Selected. `onPick(index)` fires for a pick row that takes a
press. Pure rules: `HudListRules`, which is also the one home of the list's tiers (`HudListRules.Tier`) and its column
gap (`HudListRules.columnGap`).

Every list's rows are `RowGap` (8) apart, in a scroller padded `RowGap` so a focus ring is never clipped. Action and
fact rows have no pill, so their list stands flush: the rows meet the list's edges, and the scroller reaches `RowGap`
out past them to hold a focus ring. Every row's name steps down a tier and then cuts whole words (Text's `fit`, item
186.3, the one owner of a name's fit; no engine truncation).

**Section titles.** A list's section title sits over it in a TITLE row: `ListLineHeight` (24) tall, its words TITLE
(18, Primary), so it outranks the rows' 14 px names. Its META words or Amount stand at its right: at the content edge
(STATS' and EVENTS' state; EVENT's ON or OFF is a Tag), or ending at the action column (GOALS' all-done bonus, as the
Tabs board draws it). The title stands `RowGap` (8) over the first action or pick row and `SectionGap` (16) over the
first fact row. Sections stand `BlockGap` (32) apart. In the MOON panel, at a scroller's top or bottom edge a title is
whole or not shown: a title row partly past the edge shows nothing until it scrolls whole into view (`MoonHeadings`),
never cut through its letters; its row keeps its place.

- **Pick (GIFT TO):** pressed whole, with no button inside. It is `ButtonHeight` tall and as wide as the list, its words
  `ChipPaddingX` in from its pill's ends. The name is VALUE, left; one META detail is right-aligned on the content edge.
  States: rest, hover (8 %), pressed (14 %), selected (14 % with the lit Led ring inside its edge and all words 100 %,
  so it reads apart from hover and pressed), focus (Led ring outside) and unavailable (20 %). GIFT TO: tap a row
  (selected), then the stack's CANCEL | SEND.
- **Action (GOALS):** never pressed itself, with no inset. Every action row is `ButtonHeight` (44) tall with the action
  column always reserved, so rows with a button (SWAP, INVITE) and without one (DONE, or nothing) share one pitch: 44 +
  `RowGap` = 52, and two buttons in a row stand `TargetSpacing` apart. Its name (VALUE; at Rest on a settled row whose
  action column holds words) fills the left. Then come its columns, `SectionGap` (16) apart: the META count and the
  signed META reward Amount, each as wide as the widest value in the list (the Amount as drawn: the coin and figure)
  and right-aligned in it, then the action column (`RowActionWidth`, 120), holding a SECONDARY Row Button, a META
  status word (DONE) right-aligned, or nothing. The reward never draws bigger or brighter than the name and count.
  Lists stacked in one column (a GOALS group's sections) pass one shared `columns`, so all their values end on the
  same edges.
- **Fact (STATS, EVENTS):** read-only, never pressed or tinted, with no inset. Nothing is pressable, so no 44: it is
  one VALUE line box, `ValueRowHeight` (20) tall, so with `RowGap` the rows stand on a 28 px pitch. A META label (Rest;
  the current row's at full, tonight's night) fills the row; its number is VALUE (14, Full) on the column's right edge,
  `RowGap` after the label.
- **Queue (the moments queue in the item pane; Shop, PhoneItem; item 191.5):** read-only, not pressable, two lines.
  It is `ButtonHeight` (44) tall, rows `RowGap` apart, inset like a pick row. The position (NOW, NEXT, 3) is a Tag in a
  column as wide as the list's widest Tag; `RowGap`; then the moment's name VALUE (14) over the player META (12), the
  player's name in its own case (`keep`, item 191.4). A one-line row can't hold both facts (the worst case is 332 px
  against the pane's 244); the longest moment and a 20-letter player fit the pane's row.

## 5. Containers

### Pane

The glass plate everything else sits on.

```luau
export type PaneSpec = {
	layout: "Tall" | "Compact",      -- Tall: one column; Compact: header over three columns
	height: number,                  -- fixed: the tallest of its states
	plate: "Panel" | "Solid"?,       -- HudText.plate role; default Panel (day and night glass)
}
HudPane.new(parent: Instance, spec: PaneSpec) -> Pane  -- pane.header, pane.preview, pane.price, pane.stack slots
```

It has glass (`PlatePanel`, day and night), a `RingWidth` edge at `GlassEdgeTransparency`, `CornerRadius` corners and
`PanelPadding` inside.

**Plate roles** (`HudText.plate`, `Kit.Display.PlateRoles`): Panel, the day and night glass; Solid, near opaque behind
text read over a busy scene (photo mode's overlay); Opaque (`PlateOpaqueTransparency` 0), an overlay that sits over moving
content, such as the DJ panel's LOAD list, its MORE menu and the LEAVE THE DECKS? confirm over the lit lanes.

- **Width:** a stack-holding Pane is `PaneWidth` (320), so the stack fills its content width. The stack, the header
  tag and every right-aligned value share one right edge. The preview, name, PriceBlock and stack share one left edge.
- **Tall:** the content flows from the top: PaneHeader, `SectionGap`, preview, `BlockGap`, PriceBlock, `SectionGap`,
  ActionStack. The spare room of the fixed height lies under the stack.
- **Compact** (a phone, or any panel under its wide breakpoint): the PaneHeader spans the top. Under it, `SectionGap`
  below, are two columns `BlockGap` apart. The preview takes the rest of the width (358 at 844 x 390, 243 at
  667 x 375). Then comes a `StackWidth` column holding the PriceBlock, `SectionGap`, then the ActionStack. Its height
  is `ButtonHeight + SectionGap` plus the column (PriceBlock 40 + 16 + stack 96): 212 with slots 2. That fits the
  compact panel's body of 239 at 844 x 390 and 229 at 667 x 375 (item 168.1's 86 px of chrome). An item open alone
  (the Phone room) sizes the panel to it, 86 + 212 = 298 (PhoneItem, PhoneShort: `MoonPaneCompact.sizing`).
- **Nested:** a Pane that is an EdgePanel's body is not a second plate. There is no glass on glass and no padding of
  its own; the EdgePanel's plate and padding apply.

A Pane also stands alone in a fixed screen slot for a screen's card: the job card and the PASS card (`WorkCard`), and
the DJ moments (rating, set end, B2B). The same rules apply.

**The lift slot.** A Pane for a ride stands in the lift HUD's slot (`LiftHudLayout.place`): `ScreenMargin` in from the
safe area's left, centred in the usable height, or under `Kit.Lifts.Hud.SmallBelow` its bottom `SmallBottom` of the
usable height up. It is `Kit.Lifts.Hud.Width` (232) wide with its edge line, wider only when its widest content needs
it, and its Buttons are Panel wide. The lift HUD and the sky car panel (brief 68,
`docs/ui-spec/sky-car-hud/Parts.dc.html`) use it; they never show together.

### EdgePanel

An EdgePanel is a Pane that a Disc opens.

- It sits `ButtonGap` from the disc column and `ScreenMargin` from the screen edges.
- It reports its box (`EdgeBox`), so the hotbar and SlotPills keep clear of it.
- One is open at a time (`EdgeOpenAttribute`). The disc toggles it; there is no close button.
- Its first block is a PaneHeader, then a Track of tabs at `BlockGap`.
- Its size is fixed per tab set (MOON's `PanelHeightFull`).

### Card

A Card is one item in a grid, pressable as a whole.

```luau
export type CardSpec = { preview: Instance, name: string, amount: AmountSpec?, tag: string?, state: "Rest" | "Selected" | "Unavailable", onActivated: () -> () }
HudCard.new(parent: Instance, spec: CardSpec, size: Vector2) -> Card  -- size is the grid's (MOON: CardHeight 208), the same for every card
```

On a phone (`EdgeSlot.phone`) MOON's SHOP and OWNED grids are PhoneShop's and PhoneOwned's: the slot Track picks the
slot and the grid holds that slot's Cards alone, two across with no heading, each `PhoneCardHeight` 128 tall with its
`PhoneCardPicture` 64 preview over its name and Amount (`MoonCard.new`). Off a phone a compact grid keeps the Tablet
board's 84-tall tiles (`CompactCardHeight`) under each slot's heading.

It is glass at `TrackFillTransparency` (Led, the boards' .06 fill) with `CornerRadius` corners, its `RingWidth` ring
inside its box (border-box: a grid's gap shows whole between two rings; MOON's Card is 128 on a phone and its tile 84
off one, rings included) and `RowGap` padding. The name (VALUE) and the
Amount (META, Rest) sit `TightGap` apart under the preview. States: rest (40 % ring), hover (75 %), pressed (14 %
tint), selected (lit), focus (outside) and unavailable (20 %). A Card has no pending state; its actions pend in its
Pane.

### SlotPill (Emergency, Status, Toast, Bar)

A SlotPill is one row of glass, fully round, held in a fixed screen slot.

```luau
export type Slot = "Emergency" | "Status" | "Toast" | "Bar"
export type SlotPart = { kind: "Text", text: string } | { kind: "Value", text: string } | { kind: "Amount", amount: AmountSpec }
HudSlotPill.show(slot: Slot, spec: {
	words: { SlotPart },        -- HEADING words, VALUE clocks, Amounts
	actions: { ButtonSpec }?,   -- Emergency, Status: at most one, compact; Bar: up to two Row, keep first; Toast: none
	confirm: { keep: ButtonSpec, commit: ButtonSpec }?,  -- Status only, in its action's place (item 178.8)
	tag: string?,               -- Status: the goal message, a Tag RowGap off the pill
	seconds: number?,           -- the slot clears itself when this runs out
}) -> SlotPill
HudSlotPill.clear(slot: Slot)
HudSlotPillRules.place(slot: Slot, screen: Screen, boxes: Boxes) -> Rect  -- pure: keeps clear of the jump button, thumbstick, rail and EdgeBox
```

- **Emergency** (item 173.1): above the tools' hotbar. It holds at most one action at a time (REJOIN DJ LINE, TAKE
  THE DECKS), stays above an open EdgePanel and keeps clear of the jump button, the thumbstick and the rail.
- **Status** (item 173.2): bottom left and quiet: ON SHIFT, the role, and a compact DANGER CLOCK OUT. On a touch
  phone it sits at the left edge just above the thumbstick area. Its Tag row (`RowGap + TagHeight`) is reserved
  whether or not a goal shows, so a goal's arrival never moves the pill. Its one exception to "at most one action"
  (item 178.8): CLOCK OUT confirms in place, so Status takes one action or one confirm pair: CLOCK OUT? with STAY
  (SECONDARY, the keep, left, focused) and CLOCK OUT (DANGER) as two equal compact halves RowGap apart, in the same row
  and place; B is STAY, and it reverts after 5 s.
- **Toast:** `PillToastHeight` 36, with no ring and no action, and its glyph. It sits `ScreenMargin` under the top
  bar.
- **Bar** (the hall strip at the top edge): `SlotBarHeight` 52, with up to two full Row Buttons, the keep one left
  (SKIP DJ? NO | YES).

Anatomy:

- height `ButtonHeight` 44 (Toast `PillToastHeight`, Bar `SlotBarHeight`);
- glass at 85 % with its 30 % edge;
- `SectionGap` before the first words, between word groups and before the action;
- `RowGap` between a label and its value;
- the compact Button concentric in the round end, (44 − 28) / 2 = 8 px clear.

The left-edge turn-end card is retired into the Emergency slot.

### Strip

The staff's LED announcement banner, as `HudLines.strip` draws it: `StripHeight` and `StripPaddingX`, a Hairline
bottom line and its glow, with MESSAGE-size words. It is the one container with no ring and no round ends.

## 6. Screens and their instruments

A screen is a list of containers plus the state machine that fills them (`docs/ops/rules.md` "Code quality",
item 174). It sets words, Amounts and button roles, and calls `set` on its groups. It creates no Frame, UIStroke,
UICorner or TextLabel of its own, except for its listed instruments.

An instrument is a domain control with no house equivalent. Its screen owns it, and it is built only from tokens,
primitives and HudText. Instruments are listed here; a new one is added here first.

| Screen | Instruments |
|---|---|
| Hall DJ panel (`MixPanel*`) | jog (`MixPanelJog`), the tempo, channel and crossfader faders, the transport and hot cue pads, the wave strip (below), level meters |
| Lift HUD | floor figure and arrows (`LiftGui`) |
| Emote wheel | the wheel |
| Photo mode | the CONTROL-tier overlay |
| Tipsy edge | the screen-edge effect |

### Wave strip (Hall DJ panel instrument, item 217)

Both decks' scrolling waveforms stacked on one playhead (a third of the 16 s window) with a 21-cell phase meter beneath,
full lane width (a cell is 1/40 beat; the lit run grows toward the deck whose beat lands first) and a TO PHRASE count per
deck (one phrase is 32 beats; the strip counts and draws only that unit). Deck
tags: A solid chip, B outlined; A hangs its beat lines from its lower edge, B raises them from its upper edge. It has no
target and no focus stop. Drawn in Components.dc.html section 8; states and metrics in
`docs/detail-notes/61/dj-ui/WaveStrip.dc.html`. Each deck keeps its slim whole-track overview row. The deck face (hot cues
and TOOLS; LOAD, CUE, PLAY, SYNC, LOOP, BRAKE) and its TOOLS page are ordinary Buttons on the 44 px height.

Example: the MOON item pane (desktop).

```
EdgePanel MOON
├─ PaneHeader  MOON · FIGURE balance Amount · Track (SHOP OWNED STORE ALBUM ...)
├─ Track (slots) · grid of Card
└─ Pane Tall, PaneWidth 320, fixed height
   ├─ PaneHeader  TITLE name · META tag
   ├─ preview (Track ON ME / ON SHOW over it)          SectionGap above
   ├─ PriceBlock                                        BlockGap above
   └─ ActionStack slots 2                               SectionGap above
        rest       [SPEND main BUY]          [SECONDARY GIFT]
        confirm    [SECONDARY CANCEL | SPEND main CONFIRM]
        short      [SPEND main GET MOON]     [SECONDARY GIFT]
        owned      [PRIMARY EQUIP]           [SECONDARY GIFT]
        worn       [SECONDARY WORN lit]      [SECONDARY GIFT]
        robux      [ROBUX main BUY R$ 199]   [ROBUX GIFT R$ 199]
        bought     Notice Done BOUGHT        [PRIMARY EQUIP]
        failed     Notice Failed BUY FAILED  [SPEND main TRY AGAIN]
        gift to    ListRow list in the body  [SECONDARY CANCEL | SPEND main SEND]
```

## 7. Code: one client module per component

| Component | Module (ReplicatedStorage.DalbitPlayer) | Becomes from / fed by |
|---|---|---|
| tokens | `HudLook` (reads Kit.Display, no fallback) | unchanged; gains the new names |
| Label | `HudType` over `HudText`; `HudTypeRules` (pure) | `MoonType` generalised to the seven tiers; `HudText` stays the only text maker |
| Icon | `HudIcons` | unchanged |
| Amount | `HudAmount`; `HudAmountRules` (pure) | the coin of item 171; `Kit.MoonPanel.SpendActionFormat` and `RobuxActionFormat` fold in |
| Tag, KeyCap, Rule | `HudChips.tag`, `HudChips.key`, `HudLines.rule` | unchanged |
| Button | `HudButton`; `ButtonRoles` (pure) | `HudChips.chip`, `pair`, `focus`, `pending`, `dress`; `HudPulse` |
| Toggle | `HudToggle` (thin) | `HudInputs.switch` |
| Pill, Track | `HudTracks` | unchanged API |
| Disc | `EdgeDisc`, `EdgeSlot` | unchanged |
| Stepper, Slider, Field | `HudInputs` | unchanged |
| ActionStack | `HudActionStack`; `HudActionStackRules` (pure) | `MoonPaneChrome`'s button rows, `MixPanelView`'s confirms, `WorkCard`'s actions |
| PriceBlock | `HudPriceBlock`; `HudPriceBlockRules` (pure) | `MoonPane`'s price and balance lines |
| PaneHeader | `HudPaneHeader`; `HudPaneHeaderRules` (pure) | `MoonLook`'s header, `MixPanelView`'s header row |
| Notice | `HudNotice`; `HudNoticeRules` (pure) | `MoonPane`'s result lines |
| ListRow | `HudList`; `HudListRules` (pure) | `HudTracks` list box, `HudLines.highlight`, the GIFT TO list |
| Pane | `HudPane` (new) | `HudText.plate`, `MoonPaneChrome`, `MoonPaneCompact`, `WorkCard`, `MixLineCardView`'s plate |
| EdgePanel | `HudEdgePanel` (new) over `EdgeSlot`, `EdgeBox` | `MoonPanel`, `MixPanel`, `Settings`, `DanceHud`, `SkyPanel` frames |
| Card | `HudCard` (new) | `MoonCard` |
| SlotPill | `HudSlotPill` (new) and `HudSlotPillRules` (pure) | `WorkPills` (Status), `MixLineCardView` (into Emergency), `MoonToast` (Toast), the hall strip (Bar), `HudChips.pill` |
| Strip | `HudLines.strip` | unchanged |

Each new module is `--!strict`. Its header is its contract; it takes names from `HudNames` and values from `HudLook`,
and keeps any maths in a pure `*Rules` module with offline tests in `studio/player/tests/`. `HudChips` shrinks to Tag
and KeyCap once `HudButton` takes over its buttons.

## 8. Kit.Display changes

New tokens:

| Name | Value | Why |
|---|---|---|
| `ButtonHeight` | `TargetHeight` (44) | one height for every role (item 177.1); every `Button<Role>Height` reads it |
| `StackWidth` | 70 `Unit` (280) | one ActionStack width (item 175) |
| `PaneWidth` | `StackWidth + 2 PanelPadding` (320) | a stack-holding Pane |
| `SlotBarHeight` | `ButtonHeight + 2 TrackPadding` (52) | the hall strip Bar |
| `TightGap` | `Unit` (4) | the ladder's first step |
| `BlockGap` | 8 `Unit` (32) | the ladder's last step (item 177.4) |
| `PanelMinScale` | 1 | a panel never lays out under its reference size, on any input |
| `CoinMin` | 10 | the coin's smallest height |
| `MoonCoinImage` | "" until the user uploads it | the coin (item 171; `USER_REQUIRED_ACTIONS.md`) |
| `HudFontCapHeight` | 700 / 1000 | Montserrat's cap height over its em: the coin's height |
| `PendingDelay` | 0.3 | from `Kit.MoonPanel.PendingDelaySeconds`, house-wide |
| `ConfirmGuard` | 0.4 | from `Kit.MoonPanel.ConfirmGuardSeconds`, house-wide |
| `TextTiers`, `Tier<Name>Size`, `Tier<Name>Role` | the table in 1.2 | the tiers as data, as `ButtonRoles` are |
| `ValueRowHeight` | `LabelHeight + TightGap` (20) | a fact row; with `RowGap` the 28 px pitch (item 189.1) |

Retired:

- `MainButtonHeight`, `ButtonPrimaryHeight`, `ButtonSpendMainHeight` and `ButtonRobuxMainHeight`: all become
  `ButtonHeight`.
- The role names `SpendMain` and `RobuxMain`, which become Spend and Robux with `main`.
- The role names `SpendRing` and `RobuxRing`, which become Spend's and Robux's ring look.
- `ButtonSpend`'s 70 % ring with resting words (open item 1).
- `Kit.MoonPanel.MainButtonWidth`, `ConfirmWidth` and `SpendButtonWidth`, which become `StackWidth` or Half.
- `Kit.MoonPanel.FactHeight` (24), which becomes `ValueRowHeight`; `ListLineHeight` (24) is now a list's TITLE row.

Changed: a Button's words read `LabelTextSize` (ACTION 12), not `ChipTextSize` (open item 4).

## 9. Open, for the user through the director

1. **The Spend ring changes.** It goes from a 70 % Brass ring with resting words to a full Brass ring with Brass
   words, the look of the MOON States board's roles row. This collapses two ring looks into one.
2. **The compact Button.** It is a 28 px face with a 44 px hit box, inside a SlotPill only, beside item 177.1's "Every
   button has one height, 44 px". Item 173 asks for "one small action" and "a small DANGER control", and this
   reconciles the two.
3. **CONFIRM without its amount.** A MOON CONFIRM half reads CONFIRM, and the amount sits in the PriceBlock right
   above it, because CONFIRM and a five-digit coin amount don't fit a half (item 177.3). This replaces the CONFIRM
   MOON 450 label.
4. **Button words at 12 px** (ACTION on `LabelTextSize`, as the DJ boards already draw them), so the price (14) and
   the name (18) outrank them (item 177.4). The MOON boards drew them at 14.
5. **One letter-spacing.** Boards draw every tier at 0.04 em, since Roblox text has none (item 136). The older boards'
   per-tier spacings go when they are redrawn.
6. **GIFT TO by ListRow.** Picking a recipient is a ListRow, then the stack's SEND, then CONFIRM: 7 taps from a closed
   panel (disc, slot, card, GIFT, row, SEND, CONFIRM), one more than a per-row SEND. A per-row SEND does not fit a
   320 Pane beside a 20-letter name.

## 10. Sky car additions (brief 69)

Made here first; drawn on `docs/ui-spec/player-sky-car/` and sampled in Components.dc.html section 8.

- **KeyCap** grows to its words: 28 tall, at least 28 wide, `ChipPaddingX` 6 each side (SHIFT, RT, L3). A **Lit** state
  marks a held key: a 14 % tint and a 100 % Led ring.
- **Button, Unavailable, with a clock:** the 20 % words may be followed by a VALUE clock at 55 % (the time until the button
  returns: SUMMON SKY CAR 0:24). A clock never replaces the words.
- **Fact row with a KeyCap:** a fact row whose value is a KeyCap, 28 tall (a held-key hint: UP, E).
