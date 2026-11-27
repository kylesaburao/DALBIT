# Brief 86: bug fixes (2026-11-27)

The user reported these bugs from MOONLIGHT. Each numbered item is the spec; fix only what it names (no other changes
in the same pass). Never change `HttpEnabled`, never load code over HTTP.

## 1. Hall music muffled in the hall; heard in the outdoor stretch

The user: "Hall music is muffled in the hall area, but seemingly fine further away. Furthermore, the hall music is
audible in the "outdoor" hall stretch of the bbq area."

The user's captures (local, not committed): `muffled.heic` on the user's Desktop shows the player beside the hall DJ
booth (the JOIN DJ LINE prompt) where the music sounds muffled; `fine.heic` on the user's Desktop shows the player
further off, between the hall floor and the BBQ tables, where it sounds fine.

Done when: in the hall the hall music plays clear (not muffled); in the outdoor hall stretch of the BBQ area the hall
music is not heard; everywhere else is unchanged.

## 2. Scissors handles placed wrong (table and tool icon)

The user: "scissors mesh on table and in tool icon is still incorrectly constructed with the handles placed
incorrectly". Earlier attempt: 2400c3842 (after the user's "Scissors weren't constructed correctly").

The user's capture (local, not committed): `Screenshot 2026-11-27 at 12.56.30 PM.heic` on the user's Desktop, the
scissors on the table's tool tray from above. It shows the two finger loops sitting apart from the blades, with a gap
and no shank joining them, and the pivot screw near the blade tips instead of where the handles meet the blades.

Done when: the table scissors, the held scissors and the tool icon are all built like real scissors: each finger loop
joins its own shank, the shanks cross at one pivot, and each blade runs from that pivot to its tip.

### Item 1 answers

- 1.1 (2026-11-27) The builder found the cause: the open-air stretch between the hall and the dining floor (the wind
  portal with the six terrace grills) is listed as a hall music room on purpose (README section 14, the Kit comment),
  so it plays the hall music. Asked what plays there once the hall music is gone, the user chose "Dining's quiet
  music". The rest of the main floor outside the restaurant's rooms (which also falls back to the hall music today) was
  not asked separately; the director's call: it takes the same fallback, Dining's quiet music, not the hall's.

### Item 2 answers

- 2.1 (2026-11-27) The builder measured the cause: the scissors model is right, but Roblox shows every uploaded table
  mesh turned 180 degrees about vertical in its slot (ids current, the mesh showing, not the parts). Asked how far the
  fix goes, the user chose "Fix all table items": one turn written into every table mesh's frame in the shared data,
  no re-uploads; the scissors, kettle, chopsticks and every other asymmetric item change in game, with a check that
  cooking, eating and gripping still act on the right end. The cosmetics share the exporter; whether they are turned
  too is unchecked and outside this item.
