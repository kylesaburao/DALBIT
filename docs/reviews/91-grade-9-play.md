# Brief 91 · TestPlace2 Play images · ce47f71ac

**Item 24 A. Item 25 B.** One minor finding in the visible work.

1. **Low — North drive visibility.** The brief asks to “Show how the leaves are carried, driven, guided and stopped” (docs/prompts/91-data-centre.md:209). From inside, the risers are visible but the lower belt disappears into its backing. A player can see the trucks change position without seeing what drives them. In both northInside frames, a Pillow grayscale sample at x=800 across y=240–298 spans just 1–4 out of 255 between the upper line and lower track. At ce47f71ac, studio/build/Build/DataCentreDoors.luau:221 uses “P.Grate” for “Backplate” and lines 280–287 use “P.Black” for “Belt”. Increase local contrast between belt and backing while preserving the dim room.

I inspected the JPEGs in docs/91-captures/play9 and checked the brief and finishes with git show.

- **Guard A.** hanger.jpg shows a matching return with a continuous top rail, horizontal bars and supports closing the exposed edge by the suspension post. Open grating continues in front. Both south views show the rail ends clear of the entrance.
- **North B.** northInsideClosed.jpg and northInsideOpen.jpg show framed, marked leaves meeting centrally and retracting with their overhead trucks along the fixed rail. The central floor stays clear around the avatar. northClosed.jpg is occluded and ungraded.
- **South A for visible exterior.** southClosed.jpg and southOpen.jpg show the centre seam, glass bands, framing and symmetric retraction behind the jambs. Neither leaf nor a raised track visibly crosses the open path.

Ungraded where unseen or indeterminate in stills are the remaining equivalent corners, hidden attachments, individual seals, sensors, guides and stops, precise floor levels, collision, automatic approach from each direction, occupied hold and reopening. I reviewed supplied images only and did not run Play.
