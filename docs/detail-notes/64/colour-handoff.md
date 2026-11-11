
# MOONLIGHT 2100 — Supertall Tower Colour Handoff

**Project:** HANMADANG / MOONLIGHT district, Seoul, 2100 (Roblox)  
**Scope:** Three independent luxury supertalls: GUST (바람), NEEDLE (바늘), SKY GATE (하늘문).  
**Status:** Palette proposal and implementation guidance; no geometry modifications authorized.  
**Primary design objective:** Preserve the existing Korean neo-monumental architectural vocabulary while providing four distinct, executable material palettes that read as one family with HANMADANG.

## 1. Non-negotiable constraints

- **Do not change** silhouettes, roof shapes, tier counts, rotation, setbacks, openings, lattice geometry, eaves, bracket clusters, terraces, fins, piers or structural dimensions.
- These are **three separate luxurious office/residential supertalls**, not stages of one building's evolution. Generic, if shown nearby, is a separate ordinary tower and is not part of the luxury recolouring scope.
- All towers must remain visibly habitable: varied lit interior rooms behind glass, dark and lit windows in irregular distribution, louvred mechanical floors approximately every 25–35 floors, planted setbacks, and upper balconies.
- Solid structural piers, frame members, chamfer corners, lintels, buttresses and fins must read as solid **concrete**, not glass. Recessed dark glass occupies their openings.
- Stadium family: smooth architectural concrete (no granite or marble), warm oak banding, dark steel/trusses, crisp cool-white light strips including X braces and rings, and black or dark tinted glass.
- Korean architectural references remain integral to **existing geometry**: upturned giwa-inspired eave corners, gongpo-inspired stepped bracket clusters, sal-lattice screens, and a red dojang seal near each crown with its name in seal-script Hangul.
- **Never add** gradients, flashy rainbow/neon treatments, traditional multicolour obangsaek/dancheong schemes, golden full facades, stone mountain textures, or an ordinary flat-glass office grid.
- Red is a rare, highly localized **seal colour**, not a repeating accent throughout the facade.
- All hex codes are digital design targets. Roblox materials, lighting, tonemapping, environmental conditions and device quality settings will alter perceived output; verify in-engine.

## 2. Material and feature hierarchy

1. **Primary solid structural concrete:** largest readable mass, generally light or mid-grey, unpolished smooth architectural concrete. Includes piers, roof stones, podium masses, corners, legs, lintels and fins.
2. **Black/dark tinted glass:** recessed behind frames; almost black by day, reflective/tinted where appropriate, with independent interior lighting visible at night.
3. **Dark steel:** blades, structural picture frames, lattice, truss accents, louvres and discreet fittings.
4. **Oak timber-toned bands:** eave lips, gongpo/bracket clusters, spandrels and selective border elements. Use warm organic hue rather than bright yellow/orange.
5. **Dark giwa/gunmetal:** roofing, joints and prominent underside recesses.
6. **Cool-white linear emission:** thin continuous strips, tier-edge outlining, X accents, vertical lines and gateway/ring details; emphasize architectural order, not an all-over glowing outline.
7. **Warm interior/hanji glow:** distinguish occupied rooms, hospitality joints, terraces and select lattice screens.
8. **Tower-specific single metal accent:** titanium for GUST, aged bronze for NEEDLE, muted brass for SKY GATE. Restrict to select edges, trims, fixtures and signature details.
9. **Dojang red:** one localized seal near each crown, with tower name in stylized Hangul; avoid introducing red elsewhere.

## 3. Four coherent palette alternatives

Each scheme supplies a **complete base palette for all three towers**. Select exactly one as the master district palette; then apply the corresponding per-tower signature metal from §4.

| Surface/material | 01 Moonlit Seoul | 02 Porcelain & Smoked Bronze | 03 Blue Hour Seoul | 04 Seoul Nocturne |
|---|---|---|---|---|
| Architectural concrete | `#A6A9AA` | `#B6B5AF` | `#999FA7` | `#888F92` |
| Oak banding/brackets | `#96683A` | `#9C7048` | `#86613F` | `#805B3C` |
| Dark steel | `#343A41` | `#393936` | `#303B48` | `#292E33` |
| Giwa / gunmetal roofs | `#292F36` | `#30312F` | `#252D39` | `#22282C` |
| Recessed dark glass | `#171C23` | `#1C2023` | `#141C28` | `#11181E` |
| Cool-white light line | `#F2F8FF` | `#F2F8FF` | `#F2F8FF` | `#F2F8FF` |
| Warm room / hanji illumination | `#F3C28B` | `#FFC88F` | `#F0BA80` | `#FFC58A` |
| Dojang seal red | `#C92F23` | `#C92F23` | `#D32D22` | `#C92F23` |

### 01 — Moonlit Seoul (best continuity)

Neutral-cool grey architecture alongside warm oak and blackened glass. Retains maximum visual consistency with HANMADANG's stated concrete/wood/steel identity and makes the towers read as prestigious without excessive metallic ornament. Safest default and easiest to tune under daylight and night lighting.

### 02 — Porcelain & Smoked Bronze (strongest luxury)

Warm, porcelain-like pale-grey concrete **without ceramic or marble gloss**; richer smoked steel, medium honey oak, soft bronze-family trim, black charcoal glass. Historical reference is Korean white porcelain as a *tonal inspiration* rather than literal cladding. Excellent for a flagship upscale district; watch for excessive beige in sunset lighting.

### 03 — Blue Hour Seoul (strongest futuristic personality)

Blue-grey concrete, graphite-blue steel, subdued amber oak and near-navy glass. Strongest cool/warm contrast against illuminated interiors and stadium lighting. Avoid raising blue saturation; it should still read as mineral grey, not a blue-painted facade.

### 04 — Seoul Nocturne (most dramatic nighttime skyline)

Mid-tone neutral concrete, blackened steel, deep glass, restrained dark oak. Night illumination carries more visual hierarchy, and a few bright living spaces become strongly legible. Test carefully in daylight so piers remain clearly visible and the towers do not merge into opaque black silhouettes.

## 4. Single signature accent per tower

| Tower | Accent material | Moonlit Seoul | Porcelain & Bronze | Blue Hour | Nocturne |
|---|---|---|---|---|---|
| GUST | Brushed titanium / satin titanium-grey | `#969CA4` | `#A5A6A1` | `#8497A8` | `#798C96` |
| NEEDLE | Aged bronze / softly patinated bronze | `#9C6E3E` | `#A17B52` | `#94704D` | `#987049` |
| SKY GATE | Muted architectural brass | `#B08C48` | `#B59B67` | `#A28B5E` | `#AD9361` |

Use the signature metal sparingly, primarily for narrow edge strips, reveal borders, selected hardware, crown emblems and entry/sky garden details. **Avoid using the metal as primary concrete replacement.** Signature hue should distinguish towers in close views and at night without disrupting the shared skyline family.

### GUST — 바람 / wind

**Fixed geometry:** Four chamfered rectangular blocks, each rotated 30° relative to its neighbor; horizontal tiers each 8–12 floors; upturned oak eaves; leaning steel blades alternating lean across tiers; concrete chamfer corners with illuminated bitsal diagonal-lattice slots; warm enclosed MOONLIGHT hospitality storey at the **600 m block joint**, X accents, fully roofed.

**Assignment:**
- Solid chamfer corners, main piers, bases, and structure: selected master concrete.
- Recessed curtain wall zones: selected dark glass; never flatten blades or erase inhabited rooms.
- Tier-by-tier slanted wind blades: master dark steel, with isolated satin-titanium reveal lines; maintain opposite lean across alternating tiers.
- Every horizontal eave: master oak, with dark-giwa roof cap and thin `#F2F8FF` strip under the projecting lip.
- Under-eave stepped bracket clusters: oak, with shadow gaps in dark steel.
- Diagonal bitsal slots at chamfer corners: dark steel grille against warm interior light or sharply controlled cool-white highlights, depending on location; do not illuminate all slots equally.
- Signature 600 m MOONLIGHT joint: noticeably warmer glazed occupied storey, `#F3C28B` or palette equivalent inside; maintain cool-white X structural line accents outside. Keep roof solid.
- Terraces: deep green planting (not neon), oak furniture details; avoid decorative colour on major masses.
- Dojang: single red square near crown with stylized `바람`; no repeats down the body.

**Desired impression:** Cooler, kinetic and high-tech; warm eaves and the hospitality joint establish richness and occupancy.

### NEEDLE — 바늘 / needle

**Fixed geometry:** Tapering octagonal obelisk; four substantial buttress fins; three pagoda-tier roof stones; upper three-tier pagoda crown; short thick bronze finial; full-height tapering concrete piers in the spirit of 111 West 57th Street, feathering back at tier transitions; dark-steel verticals and black glazing; oak spandrel bands; illuminated ajasal (亞-shaped) screens on chamfer faces.

**Assignment:**
- Continuous tapering piers, buttresses, fins, roof stones, base and crown's solid structure: master concrete. Make them obviously massive and opaque.
- Glass intervals: dark selected glazing with individual occupied rooms, not undifferentiated black fill.
- Narrow verticals: master dark steel, set back from concrete piers.
- Repeated course spandrels: oak but narrower than structural concrete, creating quiet rhythmic warmth.
- Fin edges and select crown outlines: aged bronze metal; leave main fin surfaces concrete. Keep the short finial bronze as the clearest signature.
- Pagoda-tier stone caps: solid concrete with dark giwa/gunmetal recessed surfaces; do not imply an actual stone mountain.
- Chamfer ajasal screens: master dark steel or deep bronze in small areas, illuminated from behind in warm hanji amber. Maintain fine visual scale and vertical reading.
- White linear lights: restrained vertical strips and under-tier eaves, not all edges glowing simultaneously.
- Dojang: one red square near crown with stylized `바늘`.

**Desired impression:** Tall, regal, precise and expensive; strongest daytime monumentality through concrete and bronze, nighttime liveliness through recessed occupied rooms and lattice glow.

### SKY GATE — 하늘문 / sky gate

**Fixed geometry:** Tall slab with a huge gate-like rectangular void, concrete legs and lintel; deep dark-steel picture frames, roughly four bays wide and ten storeys tall; irregular alternation of large square tteulsal screens and open black glass; oak spandrels at frame divisions and blank panels; inner Korean sky garden with stone walkway, reflecting pool, jeongja tea pavilion, stacked terraces, pine, maple, bamboo, observation deck, and occupied cantilever terraces with seating; dark lintel underside that glows at night.

**Assignment:**
- Gate legs, lintel and main solid facade sections: master concrete; for 02 allow warmest pale-grey interpretation and for 03 cooler light-grey.
- Deep picture frames: master dark steel, not gold or wood all over.
- Infill: recessed dark glass, with alternating large tteulsal screens in dark steel, selective warm amber backlighting, and occasional privacy shades.
- Horizontal spandrels, selected blanks, eave/bracket details: master oak, concentrated at authentic visible structural divisions.
- Muted brass signature: slim frame inserts, gate entrance/sky garden rail hardware, selected lantern details and crown emblem edging.
- Inside gateway: dark-giwa lintel underside, with discreet cool-white perimeter lines and selective **warm bounce light** from the garden. Do not make the entire underside a pure glowing plane.
- Sky garden: concrete/stone-like walkway material only where appropriate for landscaping, real-looking dark water surface, warm timber pavilion, understated deep-green plantings. The general tower facade remains smooth architectural concrete.
- Cantilevered patios: preserve recessed seating and occupancy, emphasize select warm room lights and terrace lighting.
- Dojang: one red square near crown with stylized `하늘문`.

**Desired impression:** Most welcoming, cultural and civic in presence, but still a premium inhabitable tower rather than a public monument or a traditional temple replica.

## 5. Day and night presentation

### Day

- Concrete must be the clearest mass carrier, with distinct shading at chamfers, ribs, giant piers and eave projections.
- Oak is visible as a warm architectural material, not orange or highly saturated brown.
- Glazing reads dark, slightly reflective, visibly set behind solid structure.
- Signature metal is distinguishable only where intentionally placed, especially Needle's finial and edge highlights.
- White light strips remain present but are much less dominant in bright daylight. Do not compensate by recolouring the entire facade white.
- Garden greenery and occupied balconies should be visible, with believable depth and shadow.

### Night

- Cool-white linear strips communicate tower geometry: Gust's tier edges/X, Needle's tapered vertical order and selected tier edges, Sky Gate's gateway perimeter and frame hierarchy.
- Warm room lighting must be varied, not uniform; some rooms dark, some dim, some bright, with small differences in warmth.
- Lattice screens should resemble warm illuminated hanji panels in selective locations only.
- The MOONLIGHT 600 m joint at Gust should have a clearly concentrated hospitality glow; it must remain enclosed and fully roofed.
- The illuminated underside of Sky Gate's lintel should have spatial depth, with **dark base material remaining visible**.
- NEEDLE's crown should have a controlled bronze-and-white highlight hierarchy rather than becoming a glowing white spire.
- Avoid clipping and bloom that obliterate lattice geometry, text, concrete edges or the red seals.

### Suggested occupancy lighting distribution (art direction, not a fixed simulation rule)

For a reference nighttime frame, aim for roughly 35–55% of visible window bays to show some interior illumination; vary by floor, tower purpose, viewpoint and time. Avoid floor-wide repetition or chessboard patterns. A few floors can be mostly dark, while residential portions show more individual lighting variation. Do not apply emissive light to every transparent glass panel.

## 6. Roblox implementation guidance

Material suggestions are practical starting points and should be tuned under the actual Roblox lighting environment.

| Component | Roblox material starting point | Implementation note |
|---|---|---|
| Main solid structure | `Concrete` or `SmoothPlastic` | Use `Concrete` if subtle roughness reads well; `SmoothPlastic` when consistent flat architectural finishes are needed; no rock/granite pattern. |
| Oak bands / brackets | `Wood` only if grain reads subtle, otherwise `SmoothPlastic` | Keep warm tone consistent; avoid exaggerated repeating wood texture at megatall scale. |
| Structural dark steel | `Metal` / `SmoothPlastic` | Metal for controlled reflectance, SmoothPlastic for dark clean blades/lattice where metal reflections wash out detail. |
| Dark roof caps / giwa | `Metal` / `SmoothPlastic` | Low-key, gunmetal-black silhouette; no bright glazed roof-tile colours. |
| Recessed glass | `Glass` or transparent `SmoothPlastic` | Tune transparency/reflections and layering against actual interior rooms. Never force a single transparent skin that obscures depth. |
| Accent titanium / bronze / brass | `Metal` | Use on selective slim pieces; avoid overusing reflective surfaces on every band. |
| Light-strip covers | `Neon` or `SmoothPlastic` with actual light sources where needed | Thin geometry and controlled glow. Keep small lights performative; account for mobile/low quality settings. |
| Warm window/lattice glow | Low-intensity `Neon`, warm interior surfaces, or actual interior lights | Prioritize window-by-window variety; avoid bright flat amber walls masquerading as habitable floors. |
| Dojang red block | `SmoothPlastic` / emissive as appropriate | Seal-script Hangul should be legible; one crown seal per tower. |

**Important:** Hex values can be converted to Roblox `Color3.fromRGB(r,g,b)` using their RGB components. Roblox PBR shading, post-processing and exposure mean that the final appearance must be matched perceptually, not numerically alone.

### Practical lighting safeguards

- Create independent categories for structural line lights, warm interiors, lattices, crown details, and garden/patio lighting, so brightness can be adjusted without changing palette.
- Prefer short purposeful light segments over one giant universally bright emissive mesh.
- Validate silhouette and visibility with bloom both enabled and reduced.
- Check glancing angles so dark blades do not disappear against dark glass.
- Check low graphics settings for missing illumination or overly dark major structure.
- Keep the visual separation between **cool exterior light** and **warm inhabitable interiors** in all four alternatives.

## 7. Implementation sequence

1. Freeze source geometry; save a baseline night/day camera setup and record material assignments.
2. Define the shared palette as swappable constants rather than editing hundreds of parts individually.
3. Classify parts into structural concrete, dark glass, dark steel, giwa, oak, white linear light, warm interior, seal red, and tower signature metal. Use attributes or clear folder naming.
4. Apply the same selected **master palette** across Gust, Needle and Sky Gate.
5. Apply only each tower's designated signature metal, with less coverage than major base materials.
6. Tune day exposure and reflections first: preserve solid-versus-void readability.
7. Tune night presentation second: cool linear lights, varied warm occupancy, distinct lattice/sky-garden emphasis.
8. Capture the same camera views for all four proposals, both day and night, including a district-wide view with HANMADANG.
9. Choose a master palette based on visual comparisons; if necessary adjust values within the selected palette rather than mixing random parts of all four.

## 8. Acceptance criteria

- [ ] All three towers remain geometrically unchanged and independently identifiable.
- [ ] All three look luxurious and part of the same family as HANMADANG.
- [ ] Concrete piers, corners, fins, lintels and frames are visibly solid and distinct from recessed glass.
- [ ] Oak and cool-white line lighting echo the stadium without overwhelming tower facades.
- [ ] Gust's rotating blocks, reversed steel-blade tier leans, bitsal slots, and enclosed 600 m MOONLIGHT joint remain clear.
- [ ] Needle's slender taper, concrete buttress fins, pagoda tiers, bronze finial, and ajasal chamfer screens remain clear.
- [ ] Sky Gate's monumental opening, framed tteulsal facade, Korean sky garden and dark glowing lintel underside remain clear.
- [ ] Each tower has exactly one signature metal identity: Gust/titanium, Needle/bronze, Sky Gate/brass.
- [ ] Seals remain limited to crown-level dojang-red identity blocks, with Hangul `바람`, `바늘`, `하늘문`.
- [ ] Rooms, mechanical floors, planted setbacks, recessed balconies and garden/patio occupancy remain visible.
- [ ] No five-colour dancheong treatment, gradients, generic glass grids, marble/granite or unrestrained neon effects.
- [ ] Day and night reference renders maintain architectural legibility at district and close-up scale.

## 9. Decision recommendation

Start with **01 Moonlit Seoul** as the baseline because it most directly preserves the stated HANMADANG material family. Test **02 Porcelain & Smoked Bronze** as the premium rival, **03 Blue Hour Seoul** for cool-futurist emphasis, and **04 Seoul Nocturne** for dramatic nighttime skyline presence. The district-wide palette should remain consistent across all three luxury towers; their personalities come from the geometry already present, the one reserved signature metal per tower, and the distribution of warm interior versus cool structural illumination.

---

**Implementation directive:** **Recolour only.** Do not redesign, simplify or redistribute architectural forms or Korean motifs. Prioritize visual coherence with HANMADANG, luxury, strong solid-versus-glass hierarchy, realistic inhabitation, and legibility of the existing architecture under Roblox day/night lighting.
