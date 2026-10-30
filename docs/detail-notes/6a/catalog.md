# 6a NPC catalogue: Roblox-made free avatar items for staff uniforms and 40 customer looks

Status: research notes for phase 6a (NPCs). Date of search: 2026-10-30. Nothing was placed in Studio, nothing committed.

## 1. How I searched, and what I could and could not confirm

Endpoints (public, no login):

- Discovery: `https://catalog.roblox.com/v1/search/items?Category=<c>&Subcategory=<s>&CreatorName=Roblox&Limit=120&IncludeNotForSale=true` (ids only), paged by cursor, for these subcategories: T-Shirts 58, Shirts 59, Sweaters 62, Jackets 61, Pants 60, Shorts 63, Dresses & Skirts 65, Shoes 64, Classic Shirts 56, Classic T-Shirts 55, Classic Pants 57, Hair 20, Classic Heads 15, Classic Faces 10, Face accessories 21. Without `IncludeNotForSale=true` the search returns only on-sale items (for example 9 Roblox T-Shirts instead of 72); that flag is the key to finding the older Roblox-made items the club already uses.
- Keyword probes: `.../v1/search/items/details?Category=1&CreatorName=Roblox&Limit=30&IncludeNotForSale=true&Keyword=<word>` for apron, chef, waistcoat, vest, blazer, suit, tuxedo, dress shirt, smock, overalls, lab coat, scrubs, robe, hanbok, kimono, cardigan, turtleneck, polo, bow tie, tie, scarf, glasses, towel, waiter, bartender, barista, cook, baker, kitchen, butler, sash. The details search is limited to 12 requests per minute (so I paced it at one every 6 s) and only accepts Limit 10, 28 or 30.
- Verification of every item named below: `https://economy.roblox.com/v2/assets/<id>/details` (creator, name, asset type, price, IsForSale). All 135 pool items plus the uniform extras were checked live on 2026-10-30: creator is "Roblox" for every one.
- Shoes: `.../v1/bundles/details?bundleIds=...` for the four free shoe bundles.
- Pictures: `https://thumbnails.roblox.com/v1/assets?assetIds=...` (the item alone on a mannequin), downloaded and viewed as contact sheets in the session scratchpad. The judgements below come from those pictures; nothing was tried on an R15 rig, so the fit of layered pieces over each other is not verified.

Status meaning (important). Two kinds of item pass "Roblox-made and costs nothing":

- **Free, on sale**: IsForSale true at 0 Robux (the modern Roblox hair series, Knit Sweaters, Business Coats, Trench Coat - White, and so on).
- **Off-sale, Roblox**: not purchasable at all, price none or 0 (for example Basic T-Shirt - Black, Pants-StraightLeg-Black, Chiffon Skirt - Black, every classic face and head). This is the same status as most of the items the club already uses, so I treat them as allowed, but the user's rule says "free", so this is the one point to confirm with the user. In practice they load in Studio (the club proves it); I could not test a published experience.

Priced items (more than 0 Robux while on sale) are excluded from every table below. Findings about the club's own items (they are not free):

| Club item | Id | Now |
|---|---|---|
| Black Slacks (classic pants) | 129459077 | on sale at 5 Robux |
| Black Long and Straight Hair | 1772372988 | on sale at 65 Robux |
| Black Messy Bun | 80922251 | on sale at 75 Robux |
| Thick Rimmed Glasses 3.0 | 62690529 | on sale at 95 Robux |
| Good Intentioned (face) | 7317793 | off sale, but lists a price of 75 |
| Black Headphones | 10467314620 | off sale, but lists a price of 150 |

For the customers I used the free replacements: Black Jeans (382537569) as the classic base instead of Black Slacks, other hair, other glasses.

Limits of this research:

- The search is not exhaustive (for example, Woman Head and Man Head did not appear in the Classic Heads listing although they exist). The pool is what the search surfaced plus what the club already uses; more Roblox-made items may exist.
- Roblox-made layered tops, skirts and dresses that are plain, logo-free and on the palette are scarce: most Roblox button-downs and fleeces carry a small ROBLOX chest patch, and the only free dress is a red one. I excluded logo items from the customer looks.
- Layered shoes are bundles, not single assets (see 3.9); ClubLooks.luau has no shoe slot.

## 2. Staff uniforms

Every piece that exists is listed with its id; three pieces (apron, black waistcoat, chef coat) do not exist as free Roblox-made items, and the black suit jacket and white shirt have only near matches. Proposals at the end of this section.

### 2.1 Black shirt (long sleeve)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 8044136238 | Fancy Button Down - Gray | ShirtAccessory | Off-sale, Roblox | Near-black long-sleeve button-up, collar, no logo; the best black shirt (name says Gray). |
| 6984737673 | LC_Shirt_LongSleeve-Black_001_Accessory | ShirtAccessory | Off-sale, Roblox | Near-black long-sleeve shirt with a small ROBLOX patch on the chest pocket: a logo, so second choice. |
| 9240757332 | Knit Sweater - Black | SweaterAccessory | Free, on sale | Black knit sweater, ribbed; the club already wears it. |
| 9118511264 | Basic T-Shirt - Black | TShirtAccessory | Off-sale, Roblox | Plain black crew tee, no logo; the club already wears it. |
| 78370767598792 | Shirt | TShirtAccessory | Off-sale, Roblox | Plain black tee, slightly boxier; no logo (generic name "Shirt"). |

Best: Fancy Button Down - Gray (8044136238), which reads black, has a collar and no logo.

### 2.2 Black trousers

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 7272465495 | Pants-StraightLeg-Black | PantsAccessory | Off-sale, Roblox | Black straight-leg trousers, clean, no logo; the best black trousers. |
| 8721962419 | Motorcycle Pants - Black | PantsAccessory | Off-sale, Roblox | Black slim trousers with a thin brown belt and cargo seam; usable as black trousers. |
| 382537569 | Black Jeans | Classic Pants | Free, on sale | Black jeans; the free base under layered trousers and skirts (Black Slacks, which the club uses, costs 5 Robux). |
| 667684668 | Black Cuffed Pants | Classic Pants | Off-sale, Roblox | Black cuffed pants; an alternative base. |

Best: Pants-StraightLeg-Black (7272465495). Black Slacks (129459077) costs 5 Robux and is not used. Under any layered trousers or skirt, set Black Jeans (382537569) as the classic Pants base.

### 2.3 Long charcoal apron: NOT AVAILABLE

No Roblox-made apron exists in the catalogue (keyword apron: 0 results for creator Roblox, off-sale included). Closest free items:

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9274510026 | Chiffon Skirt - Black | DressSkirtAccessory | Off-sale, Roblox | Long black chiffon skirt, drawstring waist; the club already wears it; also the nearest long dark apron. |
| 6984783250 | LC_Skirt_Chiffon-Blue_001_Accessory | DressSkirtAccessory | Off-sale, Roblox | Long black chiffon skirt with a blue drawstring (LC_ name); reads black/charcoal. |

Chiffon Skirt - Black over black trousers reads as a long dark waist wrap, but it goes all the way round and is flared, so it looks like a skirt, not an apron, and it is black rather than charcoal. Second proposal, which needs the user's approval because it is not a catalogue item: build the apron in Studio from a few Parts or a wedge (a charcoal panel from chest or waist to the knee with a waist tie), welded to the rig's torso; that is neither an upload nor a catalogue item, but it is outside the rule "avatar items from the catalogue".

### 2.4 Black suit jacket / blazer

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 8516648620 | Business Coat - Striped Gray | JacketAccessory | Free, on sale | Charcoal pinstripe notch-lapel blazer; the best suit jacket. |
| 8516638468 | Business Coat - Gray | JacketAccessory | Free, on sale | Dark grey-olive single-button blazer; plain, no stripes. |
| 18536299665 | Jacket of Inspiration | JacketAccessory | Off-sale, Roblox | Black fitted jacket with a collar and a lining; reads more like a denim or work jacket than a suit jacket. |
| 7192549218 | Leather Jacket - Black | JacketAccessory | Free, on sale | Black leather jacket; the club already wears it; casual-smart. |

No plain black blazer exists. Best: Business Coat - Striped Gray (8516648620), a charcoal pinstripe notch-lapel blazer, free on sale; it reads near black in a dark room. The HWA host and ECLIPSE security can wear it, with the caveat that it is pinstriped charcoal, not black.

### 2.5 White chef coat: NOT AVAILABLE

No chef coat exists (keyword chef: hats and costumes only). Closest white outer pieces:

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 8648380153 | Trench Coat - White | JacketAccessory | Free, on sale | Cream-white double-breasted trench, knee length; also the closest long white coat. |
| 8516612751 | Denim Jacket - White | JacketAccessory | Free, on sale | White denim jacket; short, clean; a possible white top layer. |
| 9620971739 | Roblox Button Down - White | ShirtAccessory | Off-sale, Roblox | White long-sleeve button-up with a ROBLOX chest patch (a logo); reads as a chef's white shirt from a distance, but it has the logo. |

Best: Trench Coat - White (8648380153), a double-breasted cream-white coat; it is knee length, longer than a chef coat, but it is the one piece that reads as a white double-breasted coat; under it, a white tank (11599979943) and black or white-and-black trousers. Shorter alternative: Denim Jacket - White (8516612751).

### 2.6 Black waistcoat: NOT AVAILABLE

No waistcoat or vest exists in the free Roblox-made set (the only vest-like items are the patterned VIP Long Sleeve Shirt with Vest 9301131553, a gold Treasure Finder vest and the classic T-Shirt decal named Vest, which is a white tank print). Workaround that needs a test on the rig: wear a black sleeveless tank over a white shirt, with the tank later in the look's layer order, so it reads as a waistcoat:

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 11625093004 | Tank Top - Gray | TShirtAccessory | Off-sale, Roblox | Renders near black (catalogue name says Gray); fitted tank, works as a waistcoat over a shirt. |
| 11600029136 | Tank Top - Gray | TShirtAccessory | Off-sale, Roblox | Second Tank Top - Gray id, also reads black/charcoal. |

### 2.7 White shirt

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9620971739 | Roblox Button Down - White | ShirtAccessory | Off-sale, Roblox | White button-up with a ROBLOX chest patch; the only white button-up, so the logo is the cost. |
| 8044144258 | Shirt - Dress Shirt - Pastel Blue | ShirtAccessory | Off-sale, Roblox | Pale slate-blue dress shirt, plain, no logo; the nearest to a white dress shirt. |
| 9621010876 | Ruffled V-Neck - White | ShirtAccessory | Off-sale, Roblox | White ruffled-sleeve V-neck blouse, no logo; reads cream-white. |
| 9240752338 | Tie-Front Top - White | ShirtAccessory | Free, on sale | White tie-front short top; cropped, casual-chic. |
| 11599979943 | Tank Top - White | TShirtAccessory | Off-sale, Roblox | Plain white tank, no logo; light grey-white. |

No plain logo-free white long-sleeve shirt exists. Best without a logo: Shirt - Dress Shirt - Pastel Blue (8044144258), a very pale slate-blue dress shirt; it reads as a shirt, not as white. For the UMBRA bartender, the logo-free white choice is Ruffled V-Neck - White (9621010876), which is a blouse (ruffled sleeves) and does not suit a bartender as well.

### 2.8 Proposed uniform kits from the items that exist

| Role | Pieces (inner to outer) | Gap |
|---|---|---|
| HWA server | Black Jeans base 382537569; Pants-StraightLeg-Black 7272465495; Fancy Button Down - Gray 8044136238; apron: none (Chiffon Skirt - Black 9274510026 as a stand-in, or a Studio-built apron if the user approves) | No apron; the skirt stand-in is a skirt |
| HWA host | Black Jeans base; 7272465495; 8044136238; Business Coat - Striped Gray 8516648620 | Charcoal pinstripe, not plain black |
| Kitchen (chefs) | Black Jeans base; 7272465495; Tank Top - White 11599979943; Trench Coat - White 8648380153 (or Denim Jacket - White 8516612751) | No chef coat or toque (the free Chef Hat items are off-sale costume hats) |
| UMBRA bartender | Black Jeans base; 7272465495; Shirt - Dress Shirt - Pastel Blue 8044144258 (or Roblox Button Down - White 9620971739 with a logo); Tank Top - Gray 11625093004 as the waistcoat (it renders black) | No true waistcoat; no logo-free white shirt |
| ECLIPSE staff | Black Jeans base; 7272465495; Fancy Button Down - Gray 8044136238, or Knit Sweater - Black 9240757332 or Basic T-Shirt - Black 9118511264 | none |
| ECLIPSE security | Black Jeans base; 7272465495; 8044136238; 8516648620 | Charcoal pinstripe, not plain black |

Hair for staff is not decided here: plain styles from section 3.7 in black or dark brown.

## 3. Customer item pool

All ids were verified live as creator Roblox with no price. Status is "Free, on sale" or "Off-sale, Roblox" as explained in section 1.

### 3.1 Tops: t-shirts and tank tops (TShirtAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9118511264 | Basic T-Shirt - Black | TShirtAccessory | Off-sale, Roblox | Plain black crew tee, no logo; the club already wears it. |
| 78370767598792 | Shirt | TShirtAccessory | Off-sale, Roblox | Plain black tee, slightly boxier; no logo (generic name "Shirt"). |
| 9112474888 | Basic T-Shirt - Gray | TShirtAccessory | Free, on sale | Plain heather-grey crew tee, no logo. |
| 11625093004 | Tank Top - Gray | TShirtAccessory | Off-sale, Roblox | Renders near black (catalogue name says Gray); fitted tank, works as a waistcoat over a shirt. |
| 11600029136 | Tank Top - Gray | TShirtAccessory | Off-sale, Roblox | Second Tank Top - Gray id, also reads black/charcoal. |
| 11599979943 | Tank Top - White | TShirtAccessory | Off-sale, Roblox | Plain white tank, no logo; light grey-white. |
| 11572102984 | Tank Top - Blue | TShirtAccessory | Off-sale, Roblox | Deep navy tank, plain; good muted blue. |
| 11625089378 | Tank Top - Red | TShirtAccessory | Off-sale, Roblox | Tank Top - Red reads deep burgundy; plain. |

### 3.2 Tops: shirts and blouses (ShirtAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 8044136238 | Fancy Button Down - Gray | ShirtAccessory | Off-sale, Roblox | Near-black long-sleeve button-up, collar, no logo; the best black shirt (name says Gray). |
| 8044152322 | Fancy Button Down - Pink | ShirtAccessory | Off-sale, Roblox | Dusty mauve-pink button-up, plain; muted. |
| 8044130718 | Fancy Button Down - Striped Blue | ShirtAccessory | Off-sale, Roblox | Blue-grey pinstripe button-up; smart. |
| 8044122572 | Fancy Button Down - Striped Maroon and White | ShirtAccessory | Off-sale, Roblox | Reads black with purple stripes on the rig, not maroon; not used. |
| 8044144258 | Shirt - Dress Shirt - Pastel Blue | ShirtAccessory | Off-sale, Roblox | Pale slate-blue dress shirt, plain, no logo; the nearest to a white dress shirt. |
| 9620976296 | Puffy V-Neck - Brown | ShirtAccessory | Off-sale, Roblox | Deep burgundy-brown V-neck blouse with a soft drape; elegant. |
| 9728263448 | Puffy V-Neck - Tan | ShirtAccessory | Off-sale, Roblox | Renders dusty pink on the rig, not camel; elegant, muted. |
| 9621010876 | Ruffled V-Neck - White | ShirtAccessory | Off-sale, Roblox | White ruffled-sleeve V-neck blouse, no logo; reads cream-white. |
| 9240752338 | Tie-Front Top - White | ShirtAccessory | Free, on sale | White tie-front short top; cropped, casual-chic. |
| 9284547327 | Flannel - Gray | ShirtAccessory | Off-sale, Roblox | Charcoal and black check flannel; casual, usable for men. |
| 9284557034 | Flannel - Tan | ShirtAccessory | Off-sale, Roblox | Brown and tan check flannel; casual. |

### 3.3 Knitwear (SweaterAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9240757332 | Knit Sweater - Black | SweaterAccessory | Free, on sale | Black knit sweater, ribbed; the club already wears it. |
| 9240758221 | Knit Sweater - Gray | SweaterAccessory | Free, on sale | Charcoal-grey knit sweater; the club already wears it. |
| 6984769289 | Knit Sweater - Beige | SweaterAccessory | Free, on sale | Cream/oat knit sweater; the cream anchor of the palette. |
| 9274353324 | Knit Sweater - Green | SweaterAccessory | Off-sale, Roblox | Renders a vivid grass green on the rig, not forest green; not used. |

### 3.4 Outerwear (JacketAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 8516648620 | Business Coat - Striped Gray | JacketAccessory | Free, on sale | Charcoal pinstripe notch-lapel blazer; the best suit jacket. |
| 8516638468 | Business Coat - Gray | JacketAccessory | Free, on sale | Dark grey-olive single-button blazer; plain, no stripes. |
| 8516655378 | Business Coat - Salmon | JacketAccessory | Free, on sale | Coral/salmon blazer; one bold accent only. |
| 7192532009 | Trench Coat - Beige | JacketAccessory | Off-sale, Roblox | Camel double-breasted trench, knee length; excellent for the camel palette. |
| 8648380153 | Trench Coat - White | JacketAccessory | Free, on sale | Cream-white double-breasted trench, knee length; also the closest long white coat. |
| 7192549218 | Leather Jacket - Black | JacketAccessory | Free, on sale | Black leather jacket; the club already wears it; casual-smart. |
| 6984767443 | Leather Jacket - Brown | JacketAccessory | Free, on sale | Brown leather jacket; casual-smart. |
| 7192547628 | Collared Leather Jacket - Brown | JacketAccessory | Free, on sale | Brown collared leather jacket (biker cut); warm tone. |
| 8648397446 | Parka - Brown | JacketAccessory | Free, on sale | Brown parka with hood and fur-ish trim; a winter coat, casual. |
| 8516612751 | Denim Jacket - White | JacketAccessory | Free, on sale | White denim jacket; short, clean; a possible white top layer. |
| 8516609675 | Denim Jacket - Light Wash | JacketAccessory | Free, on sale | Light-wash denim jacket; casual, not evening. |

### 3.5 Bottoms: trousers (PantsAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 7272465495 | Pants-StraightLeg-Black | PantsAccessory | Off-sale, Roblox | Black straight-leg trousers, clean, no logo; the best black trousers. |
| 8721962419 | Motorcycle Pants - Black | PantsAccessory | Off-sale, Roblox | Black slim trousers with a thin brown belt and cargo seam; usable as black trousers. |
| 7192669177 | Pants-Jeans-BlackFeminine | PantsAccessory | Off-sale, Roblox | Black jeans, slightly distressed; the club already wears it. |
| 7272464582 | Pants-StraightLeg-White | PantsAccessory | Off-sale, Roblox | White/cream straight-leg trousers; a rare light trouser. |
| 7272483155 | Pants-StraightLeg-Green | PantsAccessory | Off-sale, Roblox | Olive-green straight trousers; muted. |
| 7192679765 | Pants-Tartan-Grey | PantsAccessory | Off-sale, Roblox | Charcoal grey tartan trousers; smart, restrained check. |
| 8721985925 | Motorcycle Pants - Brown | PantsAccessory | Free, on sale | Brown slim trousers with belt; warm; on sale for free. |

### 3.6 Skirts and dresses (DressSkirtAccessory)

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9274510026 | Chiffon Skirt - Black | DressSkirtAccessory | Off-sale, Roblox | Long black chiffon skirt, drawstring waist; the club already wears it; also the nearest long dark apron. |
| 9274526172 | Chiffon Skirt - White | DressSkirtAccessory | Off-sale, Roblox | Long white/cream chiffon skirt; elegant. |
| 9274520393 | Chiffon Skirt - Light Yellow | DressSkirtAccessory | Off-sale, Roblox | Long pale-yellow floral chiffon skirt; soft, a little printed. |
| 6984783250 | LC_Skirt_Chiffon-Blue_001_Accessory | DressSkirtAccessory | Off-sale, Roblox | Long black chiffon skirt with a blue drawstring (LC_ name); reads black/charcoal. |
| 9284483200 | Skirt-Jean-Black | DressSkirtAccessory | Off-sale, Roblox | Short black denim button skirt; smart-casual mini. |
| 7192693221 | Checkered Skirt - Black | DressSkirtAccessory | Off-sale, Roblox | Short charcoal check mini skirt; restrained. |
| 9240776381 | Long Ruffle Skirt - White | DressSkirtAccessory | Free, on sale | White long wrap skirt with a ruffled hem; on sale for free; cream. |
| 9274449156 | Long Ruffle Skirt - Blue | DressSkirtAccessory | Off-sale, Roblox | Blue long ruffle wrap skirt; denim-blue, brighter. |
| 13813885316 | Dancer Dress | DressSkirtAccessory | Off-sale, Roblox | Long red wrap dress with a sash (Dancer Dress); the only free dress; a single evening statement. |

Notes: the Roblox-made palette is thinner than a real wardrobe. Plain on-palette tops: black, grey and cream knits, a near-black button-up, camel, burgundy and white blouses, a slate shirt. Skirts: long chiffon in black, white and pale floral; two minis; one red dress. Logo pieces (Roblox Button Down, Fleece, Cropped Bomber, LC_ shirts) are left out. Items in the pool that the club already wears: Basic T-Shirt - Black, Knit Sweater - Black and Gray, Leather Jacket - Black, Chiffon Skirt - Black, Pants-Jeans-BlackFeminine.

### 3.7 Hair

Women's and unisex hair; every modern Roblox series style is also free in blonde and red (not all listed). A beard is a hair-slot accessory: ClubLooks.describe writes a single id into HairAccessory, so a hair plus a beard needs a comma-separated list there.

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 9244111257 | Wavy Middle Part - Black | HairAccessory | Free, on sale | Wavy middle part, shoulder length; the club wears it. |
| 7193448258 | Wavy Middle Part - Brown | HairAccessory | Free, on sale | Wavy middle part, brown; the club wears it. |
| 7193445686 | Wavy Middle Part - Blonde | HairAccessory | Free, on sale | Wavy middle part, blonde. |
| 9244114211 | Wavy Middle Part - Red | HairAccessory | Free, on sale | Wavy middle part, red/auburn. |
| 7193442167 | Pony Tail - Black | HairAccessory | Free, on sale | High ponytail, black; the club wears it. |
| 9244097555 | Pony Tail - Brown | HairAccessory | Free, on sale | High ponytail, brown; the club wears it. |
| 9244095135 | Pony Tail - Blonde | HairAccessory | Free, on sale | High ponytail, blonde. |
| 6993754725 | Straight Bangs - Black | HairAccessory | Free, on sale | Long straight with blunt bangs, black. |
| 7193449810 | Straight Bangs - Brown | HairAccessory | Free, on sale | Long straight with blunt bangs, brown. |
| 7193448988 | Straight Bangs - Blonde | HairAccessory | Free, on sale | Long straight with blunt bangs, blonde. |
| 7193454569 | Braided Hair - Black | HairAccessory | Free, on sale | Braided bob, black. |
| 9244150641 | Braided Hair - Cool Brown | HairAccessory | Free, on sale | Braided bob, cool brown. |
| 9244148336 | Braided Hair - Blonde | HairAccessory | Free, on sale | Braided bob, blonde. |
| 7193455510 | Braided Hair - Red | HairAccessory | Free, on sale | Braided bob, red. |
| 9174354743 | Top Knot - Black | HairAccessory | Free, on sale | Top knot, black; reads as a thin slice on the Woman Head (used for Kiwoo only). |
| 9244060144 | Top Knot - Brown | HairAccessory | Free, on sale | Top knot, brown. |
| 9244089488 | Medium Middle Part - Black | HairAccessory | Free, on sale | Medium middle part, black; neutral, works for women and men. |
| 7193437847 | Medium Middle Part - Brown | HairAccessory | Free, on sale | Medium middle part, brown. |
| 7193424874 | Medium Middle Part - Blonde | HairAccessory | Free, on sale | Medium middle part, blonde. |
| 7193452166 | Short Curls - Black | HairAccessory | Free, on sale | Short tight curls, black; cropped. |
| 9244137452 | Short Curls - Cool Brown | HairAccessory | Free, on sale | Short tight curls, cool brown. |
| 7193450455 | Curly Afro - Black | HairAccessory | Free, on sale | Curly afro, black; full volume. |
| 7193451306 | Curly Afro - Cool Brown | HairAccessory | Free, on sale | Curly afro, cool brown. |
| 80922343 | Black Symmetrical Bob | HairAccessory | Off-sale, Roblox | Black symmetrical bob, sleek and blunt; reads polished. |
| 77800029 | Black Bun | HairAccessory | Off-sale, Roblox | Black high bun with a tie; elegant updo. |
| 7272457755 | Hair-Female-003-Black | HairAccessory | Off-sale, Roblox | Long black hair with a centre part (Hair-Female-003); sleek. |
| 7193443526 | Hair-Female-002-Black | HairAccessory | Off-sale, Roblox | Does not load on the rig (no hair appears); not used. |
| 12272146163 | Long Brunette Hair | HairAccessory | Off-sale, Roblox | Long brunette hair with a loose parting; soft. |
| 74970636 | Brunette Bun | HairAccessory | Off-sale, Roblox | Brunette bun with a tie, glossy. |
| 9244021842 | Side Part - Black | HairAccessory | Free, on sale | Side part, swept, black; classic businesslike. |
| 7193419595 | Side Part - Brown | HairAccessory | Free, on sale | Side part, brown. |
| 7193386173 | Side Part - Blonde | HairAccessory | Free, on sale | Side part, blonde. |
| 9243987340 | Short and Sleek - Blonde | HairAccessory | Free, on sale | Short and sleek, blonde. |
| 9243995099 | Short and Sleek - Red | HairAccessory | Free, on sale | Short and sleek, red. |
| 7193397693 | Short Fringe - Blonde | HairAccessory | Free, on sale | Short fringe, blonde. |
| 9174353649 | Surfer - Black | HairAccessory | Free, on sale | Surfer: wavy to the ears, black; relaxed. |
| 9244033194 | Surfer - Brown | HairAccessory | Free, on sale | Surfer, brown. |
| 9174355709 | Sideswept Dreads - Black | HairAccessory | Free, on sale | Sideswept dreads, black. |
| 9244070571 | Sideswept Dreads - Brown | HairAccessory | Free, on sale | Sideswept dreads, brown. |
| 7193405096 | Curly Fade - Black | HairAccessory | Free, on sale | Curly fade, black; cropped sides. |
| 9244010432 | Curly Fade - Brown | HairAccessory | Free, on sale | Curly fade, brown. |
| 7272461228 | Hair-Male-001-Brunette | HairAccessory | Off-sale, Roblox | Brown swept-back hair (Hair-Male-001-Brunette); slicked, smart. |
| 7193394005 | Hair-Male-004-Blonde | HairAccessory | Off-sale, Roblox | Does not load on the rig (no hair appears); not used. |
| 12272148196 | Short Brunette Hair | HairAccessory | Off-sale, Roblox | Short brunette textured hair; casual. |
| 9243992729 | Short and Sleek - Black | HairAccessory | Free, on sale | Short and sleek, black; the club wears it. |
| 7193401217 | Short Fringe - Black | HairAccessory | Free, on sale | Short fringe, black; the club wears it. |
| 9243976603 | Short Fringe - Brown | HairAccessory | Free, on sale | Short fringe, brown; the club wears it. |
| 6993758617 | Short and Sleek - Brown | HairAccessory | Free, on sale | Short and sleek, brown; the club wears it. |
| 12795989885 | Beard Full - Brown | HairAccessory | Off-sale, Roblox | Full brown beard (a hair-slot accessory, worn with a hair item); needs a comma-separated HairAccessory list. |

### 3.8 Faces, heads and glasses

Classic faces (decals) work only on classic heads. Roblox's realistic faces (Kate, Missy, Honey, Max, Dr. Smyth, Lumber Jessie and Lumber Joe) are the most adult-looking; Pal is a wide grin. Roblox's NPC-style heads (the named heads such as Stylish May) have painted anime eyes and were not used. The dynamic-head bundles are almost all priced.

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 86487766 | Woman Face | Classic Face | Off-sale, Roblox | Realistic painted face, pink lips; the club wears it. |
| 86487700 | Man Face | Classic Face | Off-sale, Roblox | Realistic painted face, flat mouth; the club wears it. |
| 4018627046 | Classic Female - Face | Classic Face | Off-sale, Roblox | Stylised green-eyed face; the club wears it. |
| 86487722 | Kate Face | Classic Face | Off-sale, Roblox | Realistic face, rosy cheeks, soft smile. |
| 76383635 | Kate Face | Classic Face | Off-sale, Roblox | Second Kate Face id, same style, slightly different lips. |
| 86485779 | Missy Face | Classic Face | Off-sale, Roblox | Realistic face, strong brows, neutral pink lips. |
| 76385104 | Honey Face | Classic Face | Off-sale, Roblox | Realistic face, defined eyes, pink lips. |
| 86485370 | Max Face | Classic Face | Off-sale, Roblox | Realistic male face, slight smirk. |
| 86485810 | Pal Face | Classic Face | Off-sale, Roblox | Realistic male face, wide grin; too jolly for most guests, one use at most. |
| 86487660 | Dr. Smyth Face | Classic Face | Off-sale, Roblox | Realistic male face with a painted stubble beard. |
| 76382978 | Dr. Smyth Face | Classic Face | Off-sale, Roblox | Second Dr. Smyth id, same painted beard. |
| 144075659 | Smile | Classic Face | Off-sale, Roblox | The simple smile; neutral and friendly; the club wears it. |
| 7074764 | Chill | Classic Face | Off-sale, Roblox | Half-lidded, flat mouth; the club wears it. |
| 5832658029 | Lumber Jessie - Face | Classic Face | Off-sale, Roblox | Realistic female face, brown eyes, brown lips (Lumber Jessie). |
| 5830113805 | Lumber Joe - Face | Classic Face | Off-sale, Roblox | Realistic male face, blue eyes, light brows (Lumber Joe); pale tones only. |

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 86498113 | Woman Head | Classic Head | Off-sale, Roblox | Roblox Woman head (classic, takes face decals); the club wears it. |
| 86498048 | Man Head | Classic Head | Off-sale, Roblox | Roblox Man head (classic); the club wears it. |
| 4637266996 | Classic Female v2 - Head | Classic Head | Off-sale, Roblox | Classic Female v2: rounded blocky head with a decal face; softer outline. |
| 4637245706 | Classic Male v2 - Head | Classic Head | Off-sale, Roblox | Classic Male v2: rounded blocky head with a decal face. |
| 4637441617 | NeoClassic Female v2 - Head | Classic Head | Off-sale, Roblox | NeoClassic Female v2: rounded, slightly slimmer. |
| 4637163809 | NeoClassic Male v2 - Head | Classic Head | Off-sale, Roblox | NeoClassic Male v2: rounded, slightly slimmer. |

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 3757806807 | Hand Knit Frames | FaceAccessory | Off-sale, Roblox | Dark patterned wayfarer-type frames; sit at the top of a Woman Head, above the eyes (fine on the Man Head). |
| 10726961669 | Jacob's Glasses | FaceAccessory | Off-sale, Roblox | Chunky black round-square frames; smart. |
| 301820724 | Oakley's Glasses | FaceAccessory | Off-sale, Roblox | Brown rectangular frames; warm. |
| 301820642 | Casey’s Shades | FaceAccessory | Off-sale, Roblox | Aviator sunglasses with dark blue lenses; evening-incongruous, use sparingly. |

Women's body parts (all five, creator Roblox, off-sale): Woman Torso 86499666, Woman Right Arm 86499698, Woman Left Arm 86499716, Woman Left Leg 86499753, Woman Right Leg 86499793. Classic Pants bases:

| Id | Catalogue name | Asset type | Status | Judgement from the thumbnail |
|---|---|---|---|---|
| 382537569 | Black Jeans | Classic Pants | Free, on sale | Black jeans; the free base under layered trousers and skirts (Black Slacks, which the club uses, costs 5 Robux). |
| 667684668 | Black Cuffed Pants | Classic Pants | Off-sale, Roblox | Black cuffed pants; an alternative base. |
| 382538503 | Black Jeans with Sneakers | Classic Pants | Free, on sale | Black jeans with painted sneakers; shows shoes under a skirt. |
| 398633812 | Black Jeans with White Shoes | Classic Pants | Free, on sale | Black jeans with white shoes (club). |
| 144076760 | Dark Green Jeans | Classic Pants | Free, on sale | Dark green jeans (club). |
| 398634487 | Beautiful You Jeans | Classic Pants | Free, on sale | Light-wash jeans with a printed hem; casual, probably skip. |

### 3.9 Shoes

Layered shoes are bundles of a left and a right ShoeAccessory (asset types 70 and 71). ClubLooks.LAYERS has no LeftShoe/RightShoe entry, so shoes need a small extension of `describe` (Enum.AccessoryType.LeftShoe and RightShoe) before they can be used. Free Roblox-made bundles (checked by the bundle details endpoint, price 0, free, creator Roblox):

| Bundle id | Name | Left shoe id | Right shoe id | Judgement |
|---|---|---|---|---|
| 872 | Roblox Sneakers - Gray | 7193165925 | 7193166879 | Not used: a Roblox square on the side (found by the 5o street look check, 2026-10-30) |
| 896 | Sneakers - White | 9482987287 | 9482991343 | Casual white sneakers |
| 894 | Canvas Shoes - White | 9481782649 | 9481786623 | Casual canvas |
| 905 | Canvas Shoes - Gray | 9483690316 | 9483697460 | Casual canvas, the most discreet |

There are no free dress shoes: Dress Shoes - Black (bundle 907), Brown (925) and B&W (913) cost 60 Robux each, and the Flats and Boots are priced. The classic pants that paint shoes on the feet (Black Jeans with Sneakers 382538503, Black Jeans with White Shoes 398633812) are free alternatives, but they show only below a skirt or trousers that stop short of the ankle.

## 4. Forty customer looks

Skin tones are plain Color3 values for head, arms and legs (the torso base layer is the club's charcoal 38,38,42). Women use the Roblox Woman body set (86499666, 86499698, 86499716, 86499753, 86499793) and the men the default body, as in the club. Scales: height and width are given; head 0.97 (women) or 1.0 (men), proportion 0.75 or 0.4 and bodyType 0.15 as in the club. Every look's classic Pants base is Black Jeans 382537569 (free). "Layers" are innermost first. All 40 names are unique and none is used by the club. No two looks share both hair and layer set; none repeats any of the club's 13 whole looks.

Skin tones used:

| Code | Tone | Color3 (R,G,B) | Used by |
|---|---|---|---|
| S1 | Porcelain (club tone) | 245,228,214 | 5 looks |
| S2 | Light neutral (club tone) | 240,219,200 | 5 looks |
| S3 | Light warm (club tone) | 242,214,186 | 4 looks |
| S4 | Ivory (club tone) | 236,210,182 | 5 looks |
| S5 | Light beige (club tone) | 233,205,178 | 5 looks |
| S6 | Warm beige (club tone) | 230,200,168 | 4 looks |
| S7 | Honey | 214,172,128 | 2 looks |
| S8 | Tan | 196,150,108 | 2 looks |
| S9 | Caramel | 176,128,90 | 3 looks |
| S10 | Brown | 140,96,68 | 2 looks |
| S11 | Deep brown | 108,72,52 | 2 looks |
| S12 | Ebony | 78,52,40 | 1 looks |

| # | Name | Skin | H / W | Head | Face | Hair | Layers, innermost first | Glasses | The look |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Eunji | S4 | 0.95 / 0.74 | 86498113 | 86487722 | 7193437847 | 9274526172, 9728263448 | - | White chiffon skirt and a dusty pink V-neck blouse; brown shoulder-length hair. |
| 2 | Soyeon | S2 | 0.94 / 0.72 | 86498113 | 86485779 | 6993754725 | 7272465495, 6984769289, 7192532009 | - | Camel trench over a cream knit and black trousers; long black hair with bangs. |
| 3 | Nayoung | S5 | 0.96 / 0.75 | 86498113 | 76385104 | 7193442167 | 9284483200, 9621010876 | - | Black denim mini with a white ruffled blouse; high black ponytail. |
| 4 | Chaeyoung | S1 | 0.93 / 0.73 | 86498113 | 76383635 | 7193454569 | 13813885316 | - | The evening dress: long red wrap dress, black braided bob; the one saturated look. |
| 5 | Hyejin | S3 | 0.95 / 0.76 | 86498113 | 4018627046 | 9244089488 | 7272465495, 9240752338, 8516638468 | - | Grey blazer over a white tie-front top and black trousers; black medium hair with a middle part. |
| 6 | Mina | S6 | 0.97 / 0.76 | 86498113 | 5832658029 | 7272457755 | 9274510026, 9240758221 | - | Charcoal knit over a long black chiffon skirt; long sleek black hair. |
| 7 | Suhyun | S2 | 0.94 / 0.72 | 86498113 | 86487766 | 80922343 | 7272464582, 9620976296 | - | Cream trousers with a burgundy V-neck blouse; sleek black bob. |
| 8 | Yerin | S4 | 0.92 / 0.73 | 86498113 | 86485779 | 7193449810 | 9240776381, 9240757332 | - | Black knit over a white ruffled wrap skirt; brown hair with bangs. |
| 9 | Dahee | S5 | 0.95 / 0.75 | 86498113 | 86487722 | 7193452166 | 7192679765, 8044136238 | - | Black button-up with charcoal tartan trousers; cropped black curls. |
| 10 | Sunmi | S3 | 0.96 / 0.74 | 86498113 | 76385104 | 9244097555 | 9274510026, 11599979943, 8648380153 | - | Cream-white trench over a white tank and long black skirt; brown ponytail. |
| 11 | Bora | S6 | 0.94 / 0.77 | 86498113 | 76383635 | 74970636 | 8721962419, 7178738792 | - | Steel-blue long-sleeve top with black sleeves and slim black trousers; glossy brunette bun. |
| 12 | Jisoo | S1 | 0.97 / 0.73 | 86498113 | 4018627046 | 12272146163 | 6984783250, 8044144258 | - | Slate-blue shirt over a long dark chiffon skirt; long loose brunette hair. |
| 13 | Amara | S11 | 0.95 / 0.75 | 86498113 | 86487722 | 7193450455 | 9274526172, 11625093004, 8516655378 | - | Coral blazer over a black tank and cream chiffon skirt; full black afro. |
| 14 | Priya | S9 | 0.96 / 0.74 | 86498113 | 76385104 | 9244111257 | 7272465495, 9621010876, 8516648620 | - | Charcoal pinstripe blazer, white blouse, black trousers: a business dinner; wavy black hair. |
| 15 | Camille | S8 | 0.94 / 0.76 | 86498113 | 86485779 | 9244150641 | 9284483200, 6984769289 | - | Cream knit with a black denim mini; brown braided bob. |
| 16 | Elena | S7 | 0.95 / 0.75 | 86498113 | 86487766 | 9244095135 | 7272464582, 9240757332 | - | Black knit over cream trousers; blonde ponytail. |
| 17 | Noor | S10 | 0.93 / 0.73 | 86498113 | 5832658029 | 9244060144 | 9274510026, 9728263448, 7192547628 | - | Dusty pink blouse and brown leather jacket over a long black skirt; brown top knot. |
| 18 | Ingrid | S1 | 0.96 / 0.74 | 86498113 | 76383635 | 7193448988 | 7192693221, 9240758221, 8516638468 | - | Grey on grey: check mini, knit and blazer; long blonde hair with bangs. |
| 19 | Rina | S5 | 0.95 / 0.73 | 86498113 | 4018627046 | 9244111257 | 7272465495, 8044130718 | - | Blue pinstripe shirt and black trousers; wavy black shoulder-length hair. |
| 20 | Yuna | S4 | 0.93 / 0.75 | 86498113 | 76385104 | 77800029 | 9274520393, 11625093004 | - | Black tank with a soft pale floral long skirt; black bun; the softest look. |
| 21 | Hana | S2 | 0.97 / 0.74 | 86498113 | 86487722 | 7193424874 | 7272483155, 8044152322, 8516638468 | - | Olive trousers, dusty mauve shirt and grey blazer; blonde medium hair. |
| 22 | Taehyun | S3 | 1.02 / 0.86 | 86498048 | 86487700 | 9244021842 | 7272465495, 8044136238, 8516648620 | - | Charcoal pinstripe blazer over a black shirt: the sharpest dresser; black side part. |
| 23 | Joonho | S4 | 1.0 / 0.85 | 86498048 | 86485370 | 9244089488 | 7272465495, 9240758221 | - | Charcoal knit and black trousers; black medium hair. |
| 24 | Seungmin | S5 | 1.03 / 0.88 | 86498048 | 144075659 | 9174353649 | 7192679765, 9240757332 | - | Black knit with charcoal tartan trousers; relaxed wavy black hair. |
| 25 | Hyunwoo | S6 | 1.01 / 0.85 | 86498048 | 86487700 | 7193419595 | 7272465495, 8044144258, 8516638468 | - | Grey blazer over a slate-blue shirt; brown side part. |
| 26 | Jaemin | S2 | 1.02 / 0.84 | 86498048 | 86487700 | 7193452166 | 7272465495, 9118511264, 6984767443 | 3757806807 | Brown leather jacket over a black tee, dark frames; cropped curls. |
| 27 | Donghyun | S1 | 0.99 / 0.84 | 86498048 | 7074764 | 7193437847 | 7272483155, 6984769289 | - | Cream knit with olive trousers; brown medium hair; the gentlest look. |
| 28 | Kiwoo | S4 | 1.01 / 0.86 | 86498048 | 86485370 | 9174354743 | 7272465495, 8044152322 | - | Dusty mauve shirt with black trousers; black top knot. |
| 29 | Sangjin | S3 | 1.04 / 0.9 | 86498048 | 86487660 | 7272461228 | 7272465495, 8044136238, 7192532009 | - | Camel trench over an all-black outfit; stubble, swept-back brown hair; broad build. |
| 30 | Yoonho | S5 | 1.0 / 0.85 | 86498048 | 86487700 | 7193397693 | 7272464582, 9240757332 | - | Black knit over cream trousers; blonde short fringe. |
| 31 | Seojun | S6 | 1.02 / 0.86 | 4637163809 | 86487700 | 7193405096 | 7272465495, 8044130718 | 10726961669 | Blue pinstripe shirt, black trousers, chunky black glasses; black curly fade; rounder head. |
| 32 | Daniel | S11 | 1.04 / 0.9 | 86498048 | 86487700 | 7193405096 | 7272465495, 9118511264, 8516638468 | - | Grey blazer over a black tee; black curly fade; tall and broad. |
| 33 | Marcus | S12 | 1.03 / 0.89 | 86498048 | 86485370 | 7193452166 | 7272465495, 6984769289, 7192549218 | - | Black leather jacket over a cream knit; cropped curls. |
| 34 | Mateo | S8 | 1.0 / 0.86 | 86498048 | 76382978 | 9244033194 | 7272465495, 9118511264, 8516648620 | - | Pinstripe blazer over a black tee, stubble, wavy brown hair. |
| 35 | Kofi | S10 | 1.02 / 0.88 | 86498048 | 86487700 | 7193450455 | 7192679765, 6984769289 | - | Cream knit with charcoal tartan trousers; black afro. |
| 36 | Arjun | S9 | 1.01 / 0.86 | 86498048 | 86485370 | 9244021842 | 7272465495, 8044144258 | 301820724 | Slate shirt with brown frames and black trousers; black side part. |
| 37 | Oliver | S1 | 1.0 / 0.85 | 86498048 | 86487700 | 7193386173 | 7272483155, 9240758221 | - | Charcoal knit over olive trousers; blonde side part. |
| 38 | Lucas | S2 | 1.02 / 0.86 | 86498048 | 5830113805 | 9243987340 | 7192679765, 8044136238, 8516638468 | - | Grey blazer, black shirt, tartan trousers: all grey and black; short sleek blonde hair. |
| 39 | Hamza | S7 | 1.03 / 0.88 | 86498048 | 86487660 | 9244089488 | 7272465495, 9112474888, 8516648620 | - | Pinstripe blazer over a grey tee, stubble; black medium hair. |
| 40 | Idris | S9 | 1.04 / 0.9 | 86498048 | 86487700 | 9174355709 | 7272465495, 9118511264, 7192547628 | - | Brown collared leather jacket over a black tee; black sideswept dreads. |

Key to the ids used in the table:

| Id | Catalogue name |
|---|---|
| 7074764 | Chill |
| 74970636 | Brunette Bun |
| 76382978 | Dr. Smyth Face |
| 76383635 | Kate Face |
| 76385104 | Honey Face |
| 77800029 | Black Bun |
| 80922343 | Black Symmetrical Bob |
| 86485370 | Max Face |
| 86485779 | Missy Face |
| 86487660 | Dr. Smyth Face |
| 86487700 | Man Face |
| 86487722 | Kate Face |
| 86487766 | Woman Face |
| 86498048 | Man Head |
| 86498113 | Woman Head |
| 144075659 | Smile |
| 301820724 | Oakley's Glasses |
| 3757806807 | Hand Knit Frames |
| 4018627046 | Classic Female - Face |
| 4637163809 | NeoClassic Male v2 - Head |
| 5830113805 | Lumber Joe - Face |
| 5832658029 | Lumber Jessie - Face |
| 6984767443 | Leather Jacket - Brown |
| 6984769289 | Knit Sweater - Beige |
| 6984783250 | LC_Skirt_Chiffon-Blue_001_Accessory |
| 6993754725 | Straight Bangs - Black |
| 7192532009 | Trench Coat - Beige |
| 7192547628 | Collared Leather Jacket - Brown |
| 7192549218 | Leather Jacket - Black |
| 7192679765 | Pants-Tartan-Grey |
| 7192693221 | Checkered Skirt - Black |
| 7193394005 | Hair-Male-004-Blonde |
| 7193397693 | Short Fringe - Blonde |
| 7193405096 | Curly Fade - Black |
| 7193419595 | Side Part - Brown |
| 7193424874 | Medium Middle Part - Blonde |
| 7193437847 | Medium Middle Part - Brown |
| 7193442167 | Pony Tail - Black |
| 7193443526 | Hair-Female-002-Black |
| 7193448988 | Straight Bangs - Blonde |
| 7193449810 | Straight Bangs - Brown |
| 7193450455 | Curly Afro - Black |
| 7193452166 | Short Curls - Black |
| 7193454569 | Braided Hair - Black |
| 7272457755 | Hair-Female-003-Black |
| 7272461228 | Hair-Male-001-Brunette |
| 7272464582 | Pants-StraightLeg-White |
| 7272465495 | Pants-StraightLeg-Black |
| 7272483155 | Pants-StraightLeg-Green |
| 8044122572 | Fancy Button Down - Striped Maroon and White |
| 8044130718 | Fancy Button Down - Striped Blue |
| 8044136238 | Fancy Button Down - Gray |
| 8044144258 | Shirt - Dress Shirt - Pastel Blue |
| 8044152322 | Fancy Button Down - Pink |
| 8516638468 | Business Coat - Gray |
| 8516648620 | Business Coat - Striped Gray |
| 8516655378 | Business Coat - Salmon |
| 8648380153 | Trench Coat - White |
| 8721962419 | Motorcycle Pants - Black |
| 9112474888 | Basic T-Shirt - Gray |
| 9118511264 | Basic T-Shirt - Black |
| 9174353649 | Surfer - Black |
| 9174354743 | Top Knot - Black |
| 9174355709 | Sideswept Dreads - Black |
| 9240752338 | Tie-Front Top - White |
| 9240757332 | Knit Sweater - Black |
| 9240758221 | Knit Sweater - Gray |
| 9240776381 | Long Ruffle Skirt - White |
| 9243987340 | Short and Sleek - Blonde |
| 9244021842 | Side Part - Black |
| 9244033194 | Surfer - Brown |
| 9244060144 | Top Knot - Brown |
| 9244089488 | Medium Middle Part - Black |
| 9244095135 | Pony Tail - Blonde |
| 9244097555 | Pony Tail - Brown |
| 9244111257 | Wavy Middle Part - Black |
| 9244150641 | Braided Hair - Cool Brown |
| 9274353324 | Knit Sweater - Green |
| 9274510026 | Chiffon Skirt - Black |
| 9274520393 | Chiffon Skirt - Light Yellow |
| 9274526172 | Chiffon Skirt - White |
| 9284483200 | Skirt-Jean-Black |
| 9620976296 | Puffy V-Neck - Brown |
| 9621010876 | Ruffled V-Neck - White |
| 9728263448 | Puffy V-Neck - Tan |
| 10726961669 | Jacob's Glasses |
| 11599979943 | Tank Top - White |
| 11625093004 | Tank Top - Gray |
| 12272146163 | Long Brunette Hair |
| 13813885316 | Dancer Dress |

The 40 looks are 21 women and 19 men, using all 12 skin tones; 12 of them wear a tone from S7 to S12 (the club's six are all light).

## 5. Used (after the user's round 4)

Round 4 (2026-10-30): Q13 any Roblox-made item counts, priced, free or off sale (still no uploads, no third-party
items); Q14 the apron, the chef coat's front and the waistcoat are Parts welded to the body (`studio/npc/Garments.luau`),
everything else is catalogue items; Q15 looks have a shoe slot (`shoes = { left, right }` in `studio/npc/NpcLooks.luau`,
worn as `Enum.AccessoryType.LeftShoe` and `RightShoe`, inside the layered clothes). The data is
`studio/npc/HouseLookData.luau`; every look carries a one-line `intent` for the capture judge.

A second search under Q13 (catalogue search by keyword and the Jackets, Shirts, T-Shirts, Sweaters and Pants
subcategories, creator Roblox, off-sale included; every new id confirmed creator Roblox on the economy details
endpoint; thumbnails viewed) found:

- Suit jacket: still no plain black blazer (the only tuxedo is gold). Business Coat - Striped Gray 8516648620 stays.
- White shirt: still no logo-free white long-sleeve shirt. Roblox Button Down - White 9620971739 is used for the kitchen
  and UMBRA: its ROBLOX patch sits on the left chest pocket, which the chef front and the waistcoat cover. The fallback
  for UMBRA is Shirt - Dress Shirt - Pastel Blue 8044144258.
- Shoes (bundles, 60 to 80 Robux, so allowed only under Q13; the left and right assets are off sale on their own):
  Dress Shoes - Black (907: 8044843668, 8044852814), Dress Shoes - Brown (925: 8044823721, 8044826993), Flats - Black
  (902: 7193104827, 7193106211), Flats - Beige (910: 9538147267, 9538149777), Work Boots - Black (916: 9542395442,
  9542450828), Work Boots - Brown (883: 7193168012, 7193169059). The free pairs from 3.9 are used too: Sneakers - White
  (896: 9482987287, 9482991343), Roblox Sneakers - Gray (872: 7193165925, 7193166879), Canvas Shoes - White (894:
  9481782649, 9481786623), Canvas Shoes - Gray (905: 9483690316, 9483697460).

Uniforms (each staff look differs in face, hair and skin; the pieces are the uniform's):

| Uniform | Staff | Pieces (inner to outer) | Garments | Shoes |
|---|---|---|---|---|
| HwaHost | 1: Jiyeon | Pants-StraightLeg-Black 7272465495, Fancy Button Down - Gray 8044136238, Business Coat - Striped Gray 8516648620 | - | Dress Shoes - Black |
| HwaFront | 7: Minho, Sora, Jungwoo, Yejin, Dongwook, Seulgi (servers), Hyuk (glass bar) | 7272465495, Knit Sweater - Black 9240757332 | Apron (charcoal) | Dress Shoes - Black |
| Kitchen | 3: Taeyang, Eunbi (line), Kyungsoo (pass) | 7272465495, Roblox Button Down - White 9620971739 (white sleeves and collar) | ChefFront (white, two rows of black buttons, white apron) | Work Boots - Black |
| UmbraBar | 1: Wonho | 7272465495, 9620971739 | Waistcoat (black, gold buttons) | Dress Shoes - Black |
| EclipseStaff | 3: Jaehyun (bar), Nari (coat check), Sujin (VIP host) | all black: 7272465495 with Basic T-Shirt - Black 9118511264; 7272465495 with Knit Sweater - Black 9240757332; Chiffon Skirt - Black 9274510026 with 8044136238 | - | Work Boots - Black; Flats - Black; Flats - Black |
| EclipseSecurity | 1: Sangwoo | as HwaHost; a cropped curly fade and the half-lidded Chill face | - | Dress Shoes - Black |
| HallDj | 1: Junseo | Motorcycle Pants - Black 8721962419, 8044136238, Leather Jacket - Brown 6984767443; Jacob's Glasses 10726961669 (no headphones: Hina's mark) | - | Sneakers - White |

Customers: the 40 looks of section 4 unchanged, each with shoes: flats (black or beige) for most women, dress shoes
(black or brown) with the blazers and shirts, white or grey sneakers and canvas shoes with the knits and tees, brown work
boots for Idris's leather jacket.

## Men's body (TestPlace, 2026-10-30)

On Roblox's default blocky R15 body, layered tops balloon into boxes wider than the shoulders and the hands show as flat slabs (TestPlace captures of all 87 looks). The male looks wear Roblox's Man body (Man Torso 86500008, Man Right Arm 86500036, Man Left Arm 86500054, Man Left Leg 86500064, Man Right Leg 86500078; Roblox-made, off sale, checked live), the counterpart of the Woman body the female looks wear, and the tops wrap as they should.

## Re-picks after the TestPlace look check (2026-10-30)

b4 built every look in TestPlace and a Sonnet judge compared front and side captures with the intents. The changes, old
id to new id (every new id verified live: creator Roblox, name and type matching, none priced and on sale; thumbnails
looked at, and for the clothing the downloaded textures too, which show the backs the thumbnails do not):

| Look | Was | Now |
|---|---|---|
| Rina | hair Hair-Female-002-Black 7193443526 (does not load); Hand Knit Frames 3757806807 (sit above the eyes on the Woman Head) | hair Wavy Middle Part - Black 9244111257; no glasses (every Face accessory sits high on the Woman Head); intent rewritten |
| Oliver | hair Hair-Male-004-Blonde 7193394005 (does not load); Knit Sweater - Green 9274353324 (vivid lime) and black trousers | hair Side Part - Blonde 7193386173; Knit Sweater - Gray 9240758221 over Pants-StraightLeg-Green 7272483155 |
| Bora | Knit Sweater - Green 9274353324 | T-Shirt-LongSleeve_Raglan-GrayBlue 7178738792 (steel-blue body, black sleeves) |
| Hyejin | hair Top Knot - Black 9174354743 (a thin slice on the Woman Head) | hair Medium Middle Part - Black 9244089488 |
| Kiwoo | Fancy Button Down - Striped Maroon and White 8044122572 (reads black with purple stripes) | Fancy Button Down - Pink 8044152322 (dusty mauve) |
| Eunji | intent only: the blouse Puffy V-Neck - Tan 9728263448 renders dusty pink, the skirt Chiffon Skirt - White 9274526172 white | intent says dusty pink and white |
| Hyuk | face Pal Face 86485810 (reads as a meme grin) | face Smile 144075659; intent says a gentle smile |
| HwaFront (7 looks) | Fancy Button Down - Gray 8044136238 (renders mid charcoal) | Dave - Shirt 113633365202394, a plain dark pinstripe button shirt, no logo, with a colour map about a quarter darker (mean 56 against 72 of 255); intents say dark charcoal pinstripe shirt |
| Haeun (club) | hair Black Ponytail 376527350 (flares out like a pennant) | hair Black Symmetrical Bob 80922343 |
| Sota, Wei (club) | classic pants Dark Green Jeans 144076760 (a green speckle texture with painted white shoes) | classic pants Black Cuffed Pants 667684668 (plain black) |

Also corrected in the intents: Noor's blouse (dusty pink, not camel), and the white trousers and skirt (Suhyun, Elena,
Yoonho, Amara) that read white, not cream. Not changed: the other looks that use Puffy V-Neck - Tan or Pants-
StraightLeg-White read as above in the captures.

Findings:

- Item textures hide backs that the thumbnails do not show. Jacket of Inspiration 18536299665 has a logo, text and
  emblem print across the back (it was a street look's jacket and is no longer used). Pants-Jeans-BlackFeminine
  7192669177 carries a ROBLOX label at the waist; the club's Yui and Hina still wear it under tops that cover the waist,
  and no street look does. Dave - Jacket 14533533493 has a logo square on the chest.
- Roblox Sneakers - Gray (bundle 872) carries a Roblox square on the side and is not used.
- Hair that does not load on the rig: Hair-Female-002-Black 7193443526 and Hair-Male-004-Blonde 7193394005. Hair that
  loads: the modern named series (Pony Tail, Wavy Middle Part, Medium Middle Part, Side Part, Short Fringe, Short and
  Sleek, Curly, Straight Bangs, Braided, Surfer), Hair-Female-003-Black, Hair-Male-001-Brunette, Black Symmetrical Bob,
  Fashion Industry Executive Hair.
- HwaFront: Dave - Shirt rendered dark navy in the second TestPlace check, so the seven HWA looks wear Knit Sweater - Black 9240757332 under the apron: it reads true black, as the uniform decision asks.
  Knit Sweater - Black and Basic T-Shirt - Black are darker, but are a knit and a tee, not a server's shirt.
- Face accessories (glasses) sit at the top of the Woman Head, above the eyes; they fit the Man Head.
