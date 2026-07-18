# DownTimed asset provenance ledger

<!-- markdownlint-disable MD013 MD024 -->

Status: production icon provenance verified; deterministic cover provenance
retained for the nonshipping UI-test host

Verification date: 2026-07-18

## Evidence boundary

This ledger covers the production app-icon family and deterministic cover
rasters used by the nonshipping UI-test host. The four covers are stored only in
`DownTimed/UITestAssets.xcassets`; the production target excludes that catalog,
and archive inspection confirms none ships in `DownTimed.app`. The repository
retains each raster, generation prompt, dimensions, digest, rights review, and
consumer record. Private generation caches are supporting workbench evidence
only; they are not repository dependencies or release inputs. Files were
verified directly from the current catalogs with SHA-256 and image metadata
inspection.

All named works are fictional DownTimed fixtures. No comparator screenshot,
legacy-repository asset, real title, actor, character, franchise mark, font,
logo, jacket, or app trade dress was used as source material.

## Cover artwork

### Northbound Static

- Current file: `DownTimed/UITestAssets.xcassets/northbound-static.imageset/artwork.png`
- Fixture title: Northbound Static
- Tool: OpenAI image generation
- Generated: 2026-07-14T22:20:02+04:00
- Dimensions: 1024 by 1536 pixels; RGB; no alpha
- SHA-256: `0fee9af016e70871aedef460d3918a075adc7b217529802edb7c020796aacb8c`
- Exact-source verification: current raster is byte-identical to the retained
  generation output at verification time
- Consumers: canonical preview/UI-test fixtures rendered by the nonshipping
  `DownTimedUITestHost`
- Rights review: approved. Original fictional arctic radio-tower scene; no
  people, text, title, logo, watermark, recognizable franchise, or comparator
  trade dress was observed.

Prompt:

> Use case: stylized-concept
>
> Asset type: original fictional TV-series poster artwork for an iOS media-library prototype
>
> Primary request: atmospheric artwork for “Northbound Static,” an arctic radio mystery with a solitary transmission tower, snowfield, aurora, and subtle concentric interference patterns in the sky
>
> Style/medium: premium photographic-cinematic poster art with restrained surrealism and fine analog texture
>
> Composition/framing: vertical 2:3 poster, tower slightly off center, bold silhouette, strong thumbnail legibility
>
> Lighting/mood: cold, suspenseful, quietly beautiful
>
> Color palette: cobalt, indigo, icy cyan, magenta aurora, charcoal
>
> Constraints: original fictional imagery, no people, no existing franchise resemblance, no typography, no title, no logo, no border, no watermark

### Harbor of Paper Suns

- Current file: `DownTimed/UITestAssets.xcassets/harbor-of-paper-suns.imageset/artwork.png`
- Fixture title: Harbor of Paper Suns
- Tool: OpenAI image generation
- Generated: 2026-07-14T22:20:50+04:00
- Dimensions: 1024 by 1536 pixels; RGB; no alpha
- SHA-256: `4059f45c67e97f06597e738e15e79fb4898a3586f0df4533799d753402b84e8b`
- Exact-source verification: current raster is byte-identical to the retained
  generation output at verification time
- Consumers: canonical preview/UI-test fixtures rendered by the nonshipping
  `DownTimedUITestHost`
- Rights review: approved. Original fictional research vessel and paper-sun
  scene; the small human silhouette is generic and unidentifiable. No text,
  title, logo, watermark, recognizable franchise, or comparator trade dress was
  observed.

Prompt:

> Use case: stylized-concept
>
> Asset type: original fictional movie poster artwork for an iOS media-library prototype
>
> Primary request: cinematic artwork for “Harbor of Paper Suns,” showing a lone weathered research vessel crossing a glowing sea filled with floating translucent paper-like solar forms at dusk
>
> Style/medium: premium painterly cinematic key art, tactile grain, sophisticated editorial composition
>
> Composition/framing: vertical 2:3 poster, clear focal subject, generous safe margins, readable at thumbnail size
>
> Lighting/mood: golden coral light against deep teal water, mysterious and hopeful
>
> Color palette: coral, amber, teal, midnight blue, cream
>
> Constraints: original fictional imagery, no existing franchise resemblance, no typography, no title, no logo, no border, no watermark

### Copper Sky

- Current file: `DownTimed/UITestAssets.xcassets/copper-sky.imageset/artwork.png`
- Fixture title: Copper Sky
- Tool: OpenAI image generation
- Generated: 2026-07-14T22:21:46+04:00
- Dimensions: 1024 by 1536 pixels; RGB; no alpha
- SHA-256: `204e443747dcd558f3a7f8e24bae923fa44f52b388ac6c24884b0e83177a9dc5`
- Exact-source verification: current raster is byte-identical to the retained
  generation output at verification time
- Consumers: canonical preview/UI-test fixtures rendered by the nonshipping
  `DownTimedUITestHost`
- Rights review: **owner re-review required**. The foreground glider visibly
  contains a helmeted human pilot in its cockpit. No text, title, logo, watermark,
  recognizable franchise, or comparator trade dress was observed in the current
  raster. Do not represent this asset as “no people” or final-rights-approved
  until the corrected review is explicitly accepted. This does not block the
  current production archive because the raster is excluded from it.

Prompt:

> Use case: stylized-concept
>
> Asset type: original fictional video-game cover artwork for an iOS media-library prototype
>
> Primary request: adventurous solarpunk desert artwork for “Copper Sky,” with a compact glider racing above terraced red canyons and enormous copper-toned cloud formations
>
> Style/medium: polished painterly game key art, dynamic but uncluttered
>
> Composition/framing: vertical 2:3 cover, glider in lower third moving toward distant light, readable at thumbnail size
>
> Lighting/mood: expansive, energetic, optimistic
>
> Color palette: burnt orange, copper, turquoise, sky blue, pale gold
>
> Constraints: original fictional imagery, no existing franchise resemblance, no typography, no title, no logo, no border, no watermark

### Mosslight Circuit

- Current file: `DownTimed/UITestAssets.xcassets/mosslight-circuit.imageset/artwork.png`
- Fixture title: Mosslight Circuit
- Tool: OpenAI image generation
- Generated: 2026-07-14T22:23:55+04:00
- Dimensions: 1024 by 1536 pixels; RGB; no alpha
- SHA-256: `bb438fb19c8c2aa1deae7234e1f0e0d818d2f9ab3a2598e70442a496e0706c5e`
- Exact-source verification: current raster is byte-identical to the retained
  generation output at verification time
- Consumers: canonical preview/UI-test fixtures rendered by the nonshipping
  `DownTimedUITestHost`
- Rights review: approved. Original fictional botanical circuit-city scene; no
  people, text, title, logo, watermark, recognizable franchise, or comparator
  trade dress was observed.

Prompt:

> Use case: stylized-concept
>
> Asset type: original fictional book-cover artwork for an iOS media-library prototype
>
> Primary request: elegant science-fiction botanical artwork for “Mosslight Circuit,” showing bioluminescent moss growing through an intricate abandoned circuit-board city
>
> Style/medium: detailed editorial book-cover illustration, organic forms meeting precise technology, layered depth
>
> Composition/framing: vertical 2:3 cover art, central path leading inward, clear silhouette at thumbnail size
>
> Lighting/mood: curious, lush, contemplative
>
> Color palette: emerald, jade, ultraviolet, warm copper, deep black
>
> Constraints: original fictional imagery, no typography, no title, no logo, no border, no watermark

## App icon

### DownTimed universal icon family

- Current light file: `DownTimed/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
- Current dark file: `DownTimed/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png`
- Current tinted file: `DownTimed/Assets.xcassets/AppIcon.appiconset/AppIcon-Tinted.png`
- Tool: OpenAI image generation for the original light geometry; deterministic
  Core Graphics palette derivation for the current light, dark, and tinted
  rasters
- Original geometry generated: 2026-07-14T14:47:23+04:00
- Dimensions: each file is 1024 by 1024 pixels; RGB; no alpha
- Light SHA-256: `ad66cd2b20bbedd962fc638f7cca49f70b3e0cf5a308fbbe31f52296109414dd`
- Dark SHA-256: `1edcc81147ec5da998080acc886e4d841a52141927b0d026cabe455cc113fab6`
- Tinted SHA-256: `eed8c5528d905788f0002a9b2c436f34e6636be75d1b9a1878f8b72b058d20d5`
- Palette derivation: light uses background RGB 250/249/244, mark 24/24/24,
  and lime 198/255/36; dark uses background 12/12/12, mark 248/247/242,
  and the same lime; tinted uses background 242/242/242, mark 28/28/28, and
  notch 184/184/184.
- Consumer: the universal iOS/iPadOS AppIcon asset catalog entry in light, dark,
  and tinted appearances
- Rights review: approved. Original abstract pause/time mark with a small lime
  notch; no text, letter, number, trademark, third-party logo, recognizable app
  icon, or comparator trade dress was observed. The variants are palette
  derivatives of the same original geometry, not copied external assets.

Prompt:

> Use case: logo-brand
>
> Asset type: production iOS and iPadOS AppIcon, universal light appearance, exact square raster composition designed for 1024 x 1024 delivery
>
> Primary request: Create an original, restrained abstract app icon for DownTimed that communicates intentional downtime plus logging. Use a single bold geometric symbol: a calm near-black circular time ring interrupted by two clean vertical pause cuts, with one small lime record/timeline notch integrated into the ring. The result must read instantly at very small sizes and must not resemble any existing entertainment-tracking app trade dress.
>
> Scene/backdrop: perfectly flat warm off-white background, edge-to-edge, no border, no corner mask; iOS will apply its own icon mask
>
> Subject: one centered, optically balanced abstract pause-and-time mark occupying about 58 percent of the canvas with generous safe margins
>
> Style/medium: Apple-native, flat vector-like geometry rendered as a crisp raster; minimal, precise, timeless
>
> Composition/framing: exactly centered, symmetrical overall silhouette, strong negative space, no thin lines, no tiny details
>
> Color palette: warm off-white background; near-black main mark; lime #C6FF24 is the only chromatic accent and occupies less than 8 percent of the icon
>
> Constraints: no text, no letters, no numbers, no trademarks, no gradients, no shadows, no lighting effects, no texture, no transparency, no mockup, no device frame, no rounded-square outline, no 3D, no watermark; use only flat solid fills; maintain a simple scalable silhouette; output a clean square image

## Release verification

Before changing or replacing any recorded raster:

1. Generate or obtain the source through an approved rights-safe workflow.
2. Review the individual source at original resolution; do not crop a composite,
   screenshot, comparator UI, or third-party work.
3. Update the exact prompt/source, generation date, dimensions, digest, consumer,
   and rights review in this ledger.
4. Re-run asset-catalog compilation plus light, dark, and tinted visual checks on
   both iPhone and iPad where the asset appears.
