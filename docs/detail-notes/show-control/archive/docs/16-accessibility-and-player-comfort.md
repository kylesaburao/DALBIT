# Accessibility and player comfort

## Scope and limits

Virtual lasers and sparks avoid the physical equipment issues of a real show, but flashing, moving contrast, camera shake and visual obstruction remain player-comfort concerns. This document defines product behavior and tests, not a medical guarantee or formal certification.

W3C's flash guidance is a useful reference, including aggregate visual area and general/red-flash conditions [S10](22-sources-and-evidence.md#s10). It is written for web content and does not become a complete game assessment merely by copying a “three flashes per second” constant. The final rendered image, camera, bloom, display behavior and exposure matter.

## Player controls

Provide separate persistent settings for reduced flashes, reduced moving effects, camera shake off, lower haze/obscuration and lower visual intensity. A single reduced-motion toggle can map to a conservative combined mode for compatibility, but expose independent controls when practical. Defaults and prompts should not require a player to first endure an intense show before finding the setting.

Reduced flashes replace short high-contrast pulses with steady/slow envelopes, disable strobes and reduce rapid red/white alternation. Reduced moving effects hold or slow broad formations and reduce high-contrast beam crossings. Camera shake off completely disables that consumer, not merely reduces it. Lower haze changes local presentation without changing other players' logical show.

Settings apply immediately before rendering and cannot be overridden by staff, event mode or imported presets. They persist per player through venue changes. A local “suppress show visuals” action is a separate last-resort option; gameplay navigation and UI remain usable.

## Scheduling guards

Plan a shared impact-cluster stream rather than independent per-fixture flash schedules. Suppress excess onsets in a rolling window, cap contrast and avoid forcing saturated red flashes. A very brief pulse is still a flash; making it shorter is not a general safety solution. Simultaneous groups form one timed impact but may cover more of the view, so counting clusters is not sufficient either.

The reference `flash_schedule` tests timing only. Its documentation explicitly excludes luminance, red flash, area and moving-pattern analysis. Do not label its output “WCAG compliant.” Per-fixture rate, room-wide event rate and screen-space measured flashing are three different metrics.

## Capture validation

Record representative and adversarial cameras: inside a fan, close to a lens, looking through intersecting lasers, directly facing the LED wall, high stadium overview, sudden camera turns, first-person, third-person and photo mode. Include bloom/exposure/HDR configurations that will ship. Evaluate loops across clip boundaries and mode transitions, not only stable cue interiors.

Use a suitable final-image flash-analysis tool or qualified review for formal accessibility claims. Store capture conditions and findings. This archive does not bundle or implement that validator. The acceptance plan requires it before making such claims.

## Avoid secondary hazards to playability

Preserve enough visibility for navigation and interaction, especially during show blackout or high haze. Do not alter global camera/Lighting settings without a scoped host contract. UI and critical gameplay signals should not depend on music color or flash interpretation. NPC/dance behavior continues when visuals are reduced. Audio volume/muting is independent from semantic transport so a muted client does not lose all functionality, but the adapter may choose calmer visually beat-critical behavior when the player requests it.
