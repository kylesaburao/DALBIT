# 6e dance HUD: design note (hud-design)

The dance HUD speaks ECLIPSE's own language (README §6/§9 ECLIPSE, §7 palette, §15; BRAND.md
"The Darkness": refined, not loud), not the restaurant's brass-and-off-white UI.

## Choices

- **Eclipse button.** A dark disc (club Black, glass transparency) with a thin LedWhite rim: the
  moon over the sun, the corona round it. "춤" over "DANCE" inside (Korean above Latin, §15's
  bilingual mark; no middle dot, per the user's rule). The rim turns UvViolet while the panel is
  open or a dance plays.
- **Rim breath.** The rim glows like the halo's glow lines: at the halo's own `GlowMin` (read off
  the ClubRig script, so it follows `HALO_GLOW_MIN`) at no swell, full at full swell, from the
  Rig's client-local `Swell`. One Heartbeat read, only while the HUD shows; with no Rig streamed
  in the rim stays full.
- **Panel.** Near-black glass with rounded corners and one LedWhite hairline round it (the LED
  frame of the flush door), LED rules between sections. It fades in over `FadeTime` as a whole
  (a CanvasGroup; the sheet is inset by the hairline so its stroke is not clipped).
- **Type.** The plaque's GothamMedium throughout. Headings ("ECLIPSE", "SPEED", "SHAKE") are
  tracked capitals; Roblox text has no letter spacing, so `Tracking` (a string) goes between the
  letters. Move names are plain uppercase (tracking would not fit "HANDS-UP WAVE" in a chip).
- **One accent.** UvViolet marks the active state only: the playing move's chip (violet rim and a
  faint violet fill), the shake switch when on, the button's rim. The slider is monochrome LED
  (dim rail, bright fill, a small eclipse knob). Blue LED and brass are unused: brass is the
  restaurant's UI and ECLIPSE's trim, not its light.
- **Round forms.** Disc button, pill chips, pill switch, round knobs: the halo, corona and round
  tables. No emoji, no shadows, no bright fills.
- **Place.** Right edge, vertically centred (clear of the thumbstick and jump button); the panel
  opens to its left, away from the screen centre.

## Behaviour

Unchanged except: "in the club" is now inside `ClubMin..ClubMax` and not inside
`VestibuleMin..VestibuleMax` (as ClubShake does). The shake switch is now a whole-row toggle with
a switch graphic instead of an "on/off" text button; the attribute contract is the same.
