<!-- markdownlint-disable MD013 MD024 MD060 -->

# V1 metadata-provider and external-identity options

Status: decision input only, researched 2026-07-18. No provider, identity
serialization, production schema, artwork policy, or commercial-use posture is
approved by this document.

This document resolves the research gap behind
[`DEC-META-001`](../Product/00-scope-and-decisions.md#dec-meta-001--metadata-provider-matrix)
and
[`DEC-IDENTITY-002`](../Product/00-scope-and-decisions.md#dec-identity-002--work-versus-editionrelease-identity).
It narrows the verified choices and asks for owner decisions. Every line labeled
**Research recommendation** is a recommendation, not an approval or production
decision.

Provider terms and platform rules can change. Recheck the selected official
terms immediately before implementation and again before App Store submission.

## Locked cross-category contract

The existing domain contract remains authoritative:

```text
ExternalIdentityKey =
  provider
  + namespace
  + entityKind
  + optional regionOrStorefront
  + value
```

Every required component is nonempty. Every component preserves its exact
accepted bytes. No generic layer trims, case-folds, parses, translates, or
normalizes provider values. The tuple labels below are exact proposed labels if
the corresponding choice is approved. They are not frozen merely because they
appear in this research document.

### Region and storefront rule

Use `regionOrStorefront` only when the provider documents region as part of the
entity identifier. A request country, storefront, language, localized title,
availability, price, or release date belongs to metadata-snapshot provenance
when the provider uses the same entity ID across regions. A storefront change
must not duplicate an owned item merely because its display metadata changed.

### Alias and provider-merge rule

1. Keep the first accepted exact tuple as evidence. Never rewrite it in place.
2. A provider-issued redirect, merge, replacement ID, feed move, or catalog
   alias adds an observed alias with source and observation time. It does not
   erase the old key.
3. Add a nonconflicting verified alias to the same `ContentRecord`. If the new
   key is already owned by another record, stop at split-claim review.
4. A provider `404`, delisting, catalog removal, or temporary omission does not
   delete or re-key the local item. Retain identity, user data, and last-known
   metadata with unavailable provenance.
5. A title, creator, date, sequence position, platform list, product URL,
   redirect target, or another provider's ID is candidate evidence only. It
   never auto-merges records.
6. Intentional editions, cuts, platforms, and duplicate copies remain separate.
   Relate them with `sameWork` or `editionOf` only after review.

### Split-claim rule

Resolve an exact tuple to all current owners:

- zero owners: the key is unclaimed;
- one owner: the key resolves to that existing record;
- more than one owner: return the complete, deterministically ordered owner set
  for split-claim review;
- never select the first owner, newest owner, or best title match silently.

### Metadata and artwork rule

Every provider snapshot must retain provider, namespace, fetched time, request
locale/country/storefront, source URL or request identity, field provenance,
and the terms/cache policy revision used for the fetch. User-authored values
remain authoritative under the existing metadata-precedence contract.

Artwork is a separate approval from text metadata. A provider being acceptable
for IDs and text does not grant a reusable artwork license. Until a category's
artwork handling is explicitly approved, V1 uses user-supplied artwork or no
artwork.

## Movies and TV

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `MTV-A` TMDB | Separate ID-addressed movie, TV-series, season, episode, and episode-group resources; episode groups model original-air-date, absolute, DVD, digital, story-arc, production, and TV orders. | Application authentication required. Free use is noncommercial. Commercial use requires a separate written agreement. TMDB logo, notice, and attribution are required. API content cannot be cached longer than six months. |
| `MTV-B` TheTVDB | Broad TV and movie model. Provider merges can expose a destination ID suitable for an alias. | Registration/licensing and end-user attribution apply. TheTVDB states that it does not claim ownership of all API images/data, so image reuse still needs a separate rights decision. Exact licensed rate/cache terms must be obtained for this app. |
| `MTV-C` manual-only | Complete local tracking without provider, rate, cache, attribution, or catalog-availability dependency. | No automatic search or provider artwork. User creates work/release and sequence relations explicitly. |

Official evidence: [TMDB movie details](https://developer.themoviedb.org/reference/movie-details),
[TV-series details](https://developer.themoviedb.org/reference/tv-series-details),
[episode-group details](https://developer.themoviedb.org/reference/tv-episode-group-details),
[content-change tracking](https://developer.themoviedb.org/docs/tracking-content-changes),
[rate limiting](https://developer.themoviedb.org/docs/rate-limiting),
[TMDB API terms](https://www.themoviedb.org/api-terms-of-use),
[TheTVDB API information](https://thetvdb.com/api-information), and
[TheTVDB v4 API](https://thetvdb.github.io/v4-api/).

### Proposed exact identity

For `MTV-A`:

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `tmdb` | `api-v3` | `movie` | `nil` | Decimal `movie_id` string. |
| `tmdb` | `api-v3` | `tvSeries` | `nil` | Decimal internal series ID string. |
| `tmdb` | `api-v3` | `tvSeason` | `nil` | Decimal internal season ID string, not season number. |
| `tmdb` | `api-v3` | `tvEpisode` | `nil` | Decimal internal episode ID string, not season/episode position. |
| `tmdb` | `api-v3` | `tvEpisodeGroup` | `nil` | Exact episode-group ID string. |

Language, release region, localized certification, provider ordering, and an
episode's position inside an episode group stay in metadata or ordering
provenance. A TV special remains the same episode identity when an alternative
group places it differently.

For `MTV-B`, use `provider=theTVDB`, `namespace=api-v4`, the same semantic entity
kinds, `regionOrStorefront=nil`, and the provider's exact entity ID. A provider
`mergeTo` destination is an alias under the cross-category rule.

`MTV-C` uses the app-generated local UUID and creates no external tuple. A
later provider match is a reviewed alias proposal, never a title-only re-key.

### Research recommendation, not approval

Choose `MTV-A` as the single movie/TV provider only after the owner confirms
that DownTimed's release and future supporter/cosmetic model is noncommercial
under TMDB's current terms or obtains a written commercial agreement. Otherwise
ship `MTV-C` for V1. Do not combine TMDB and TheTVDB as co-primary providers.

### Key V1 edge cases

- same title and year, different works;
- theatrical, director's, regional, and restored cuts;
- season zero and specials;
- absolute, aired, DVD, and story-arc order disagreement;
- episode renumbering without episode-ID change;
- provider merge or delisting;
- locale and region changes without item duplication.

### Owner question

Approve conditional `MTV-A` with its commercial agreement, attribution, and
six-month cache obligations, or choose `MTV-C` manual-only for V1?

## Books

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `BK-A` Open Library | First-class Work and Edition IDs. Editions carry ISBN, publisher, jacket, and edition-specific metadata. ISBN lookup resolves to an Edition. | Intended for low-volume, human-triggered discovery, not a high-traffic third-party backend. Identified clients get 3 requests/second; unidentified clients get 1 request/second. Open Library does not guarantee that every contribution or cover is free of underlying rights issues. |
| `BK-B` Google Books | Opaque Volume ID, public volume metadata, ISBN fields, images, and country-dependent sale/access data. | No first-class Work/Edition hierarchy comparable to Open Library. Google branding, result ordering, attribution, and link requirements apply. Country can affect visibility and access. |
| `BK-C` manual ISBN/local | Exact edition-level ISBN when one exists, otherwise a local UUID. No provider dependency. | No catalog discovery. Work grouping is user-reviewed. ISBN-less and proprietary editions use local identity. |

Official evidence: [Open Library APIs and rate limits](https://openlibrary.org/developers/api),
[Work and Edition model](https://openlibrary.org/dev/docs/api/books),
[Open Library licensing note](https://openlibrary.org/developers/licensing),
[International ISBN Agency](https://www.isbn-international.org/index.php/content/what-isbn/10),
[Google Volume resource](https://developers.google.com/books/docs/v1/reference/volumes), and
[Google Books branding](https://developers.google.com/books/branding).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `openLibrary` | `openlibrary.org` | `bookWork` | `nil` | Exact `/works/OL...W` key. |
| `openLibrary` | `openlibrary.org` | `bookEdition` | `nil` | Exact `/books/OL...M` key. |
| `isbn` | `isbn-13` | `bookEdition` | `nil` | Validated 13-digit ISBN string; secondary alias. |
| `isbn` | `isbn-10` | `bookEdition` | `nil` | Validated 10-character ISBN string; secondary alias. |
| `googleBooks` | `api-v1` | `bookEdition` | `nil` | Exact Google Volume ID. |

An ISBN identifies a specific title, edition, and product format. It does not
identify an abstract work. Print, EPUB, PDF, and audiobook products therefore
must not reuse one ISBN as a generic work key. ISBN punctuation as entered by
the user is preserved as input provenance; approval of `BK-C` must also approve
whether the validated alias uses ISBN-10, ISBN-13, or both.

Publication country, language, translated title, and Google sale/access country
stay in snapshot provenance rather than external identity.

### Research recommendation, not approval

Choose `BK-A` for low-volume user-triggered lookup, retain separate Work and
Edition keys, accept `BK-C` as the provider-free fallback, and use user-supplied
artwork for V1. Do not select Google Books as the primary V1 provider.

### Key V1 edge cases

- one work with multiple translations, formats, and revised editions;
- ISBN-10 and ISBN-13 aliases for one edition;
- missing, reused incorrectly, or invalid ISBN;
- boxed set versus member volumes;
- print ISBN accidentally entered for an audiobook;
- Open Library work/edition correction or deletion;
- user intentionally keeping two copies of one edition.

### Owner question

Approve `BK-A` Open Library plus `BK-C` manual fallback and user-supplied
artwork, or choose `BK-C` only?

## Audiobooks

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `AB-A` Apple iTunes Search API catalog | Distinct audiobook and audiobook-author search entities, ID lookup, storefront selection, and approximately 20 calls/minute. No MusicKit integration is required. | This is a conditional promotional-catalog use. Apple promotional artwork/previews require an Apple store link or badge, proximity, attribution where required, and promotional use. Previews cannot be downloaded or cached. |
| `AB-B` manual ISBN/local | Product-format ISBN when correctly assigned, otherwise a local UUID. | Weaker discovery. A print-book ISBN cannot identify an audiobook. Some digital/proprietary audiobook formats have no ISBN. |
| `AB-C` Spotify | Separate audiobook and chapter IDs. | OAuth and quota-mode constraints apply. Market availability is limited. Current development-mode and extended-quota requirements do not support an unrestricted new V1 catalog adapter. |

Official evidence: [Apple iTunes Search API](https://performance-partners.apple.com/search-api),
[Apple Enterprise Partner Feed model](https://performance-partners.apple.com/epf),
[ISBN product-form guidance](https://www.isbn-international.org/content/guidelines-assignment-e-books/26),
[Spotify authorization](https://developer.spotify.com/documentation/web-api/concepts/authorization),
[Spotify audiobook endpoint](https://developer.spotify.com/documentation/web-api/reference/get-an-audiobook), and
[Spotify quota modes](https://developer.spotify.com/documentation/web-api/concepts/quota-modes).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `appleCatalog` | `apple-books` | `audiobookEdition` | `nil` | Decimal Apple audiobook collection/iTunes ID string. |
| `isbn` | `isbn-13` or `isbn-10` | `audiobookEdition` | `nil` | Validated ISBN assigned to that audiobook product; secondary alias. |
| `spotify` | `web-api` | `audiobookEdition` | Market only if Spotify proves it is part of identity; otherwise `nil`. | Exact Spotify audiobook ID. |
| `spotify` | `web-api` | `audiobookChapter` | Same rule as parent. | Exact Spotify chapter ID. |

For `AB-A`, the Apple ID remains region-neutral. The Search API `country`,
localized title, availability, price, and currency remain metadata provenance.
No reviewed Apple documentation showed audiobook collection-ID collision across
storefronts. A fixture must still prove the same ID in at least two storefronts
before persistence freeze.

### Apple Search API is not MusicKit

`AB-A` uses the public iTunes Search API as a conditional store-catalog and
linking choice. It does not enable MusicKit, request music-library permission,
or add playback. Apple describes Search API artwork and previews as promotional
content. If the owner does not want the required store-promotion presentation,
the adapter must not use that promotional content. User-supplied artwork and
manual metadata remain complete alternatives.

### Research recommendation, not approval

Choose `AB-A` only if the owner approves the Apple Books promotional/linking
presentation. Keep Apple IDs region-neutral, store storefront on metadata
provenance, and use `AB-B` for unmatched products. Do not choose Spotify for
V1.

### Key V1 edge cases

- abridged versus unabridged;
- different narrator, language, publisher, or audio edition;
- chapter IDs versus mutable chapter positions;
- one print work with multiple audiobook products;
- storefront removal or change;
- print ISBN supplied for audiobook capture;
- no ISBN and no catalog match.

### Owner question

Approve `AB-A` as a conditional promotional Apple Books catalog with store
links and user-supplied fallback art, or choose `AB-B` manual-only?

## Games

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `GM-A` IGDB | Strong Game model, `version_parent`, game type, platforms, release dates, and separate External Game records. | Uses Twitch confidential-client credentials and client-credentials OAuth. Official limit is 4 requests/second and 8 open requests. Commercial use requires a partnership. No approved direct native public-client path or exact platform-release entity was verified for DownTimed's local-only V1. |
| `GM-B` RAWG | Broad searchable game catalog and platform metadata. | Main game IDs aggregate platforms and do not provide a verified exact platform-release entity. The public pricing card labels Free as noncommercial while the same official page's terms section describes threshold-limited commercial use. That contract ambiguity requires written clarification. |
| `GM-C` manual-only | Local game work/edition/platform-release identity with no provider dependency. | No automatic discovery or provider artwork. Platform and edition relations are user-entered. |

Official evidence: [IGDB API, authentication, model, limits, and partnership](https://api-docs.igdb.com/),
[RAWG plans and API terms summary](https://rawg.io/apidocs), and
[RAWG API terms](https://rawg.io/tos_api).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `igdb` | `api-v4` | `gameWork` | `nil` | Decimal main Game ID string. |
| `igdb` | `api-v4` | `gameEdition` | `nil` | Decimal version Game ID whose `version_parent` points to the work. |
| `rawg` | `api-v1` | `gameWork` | `nil` | Decimal RAWG game ID string. |

Neither reviewed provider supplied a verified exact `gamePlatformRelease` key
that distinguishes the owned platform/region release without inventing a
composite from mutable dates and platform arrays. Provider platform, regional
release date, category/game type, and external-store IDs therefore remain
candidate metadata or aliases. `GM-C` uses a local UUID for the work and each
explicit edition/platform release, with no external tuple.

### Research recommendation, not approval

Choose `GM-C` manual-only for V1. IGDB is the strongest later metadata candidate
after an approved provider topology, commercial partnership, and exact
platform-release fixture. Do not adopt RAWG while its commercial presentation
and exact-release model remain unresolved.

### Key V1 edge cases

- one game across multiple platforms and generations;
- remaster, remake, expansion, DLC, definitive edition, and bundle;
- regional release-date disagreement;
- early access versus final release;
- provider version relation changing;
- cloud-streamed platform versus owned platform release;
- intentionally separate playthroughs, which are tracking sessions, not game
  identities.

### Owner question

Approve `GM-C` manual-only for V1, or pause the category until an IGDB
commercial/provider-topology agreement and exact platform-release proof exist?

## Music

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `MU-A` MusicBrainz | Permanent MBIDs for artists, release groups, releases, recordings, works, and tracks. Merged MBIDs redirect to the surviving entity. | Meaningful `User-Agent` required. Public service average limit is 1 request/second unless arranged otherwise. Noncommercial API use is free; commercial API use requires a commercial plan/contact. Core data is CC0, supplementary data uses a different license. Cover art is a separate archive and rights question. |
| `MU-B` manual-only | Local work/release/track identity and user metadata/artwork. | No automatic discovery. Relationships are user-authored. |
| `MU-X` Apple Music/MusicKit | Technically exposes Apple Music catalog objects. | Rejected for metadata-only V1. Apple's current agreement says album art and music-related text from MusicKit may not be used separately from music playback or playlist management. Adding playback would contradict V1 scope. |

Official evidence: [MusicBrainz identifiers and merge redirects](https://musicbrainz.org/doc/MusicBrainz_Identifier),
[Release Group model](https://musicbrainz.org/doc/Release_Group),
[Release model](https://musicbrainz.org/doc/Release),
[MusicBrainz API and commercial-use note](https://musicbrainz.org/doc/MusicBrainz_API),
[rate limits](https://musicbrainz.org/doc/MusicBrainz_API/Rate_Limiting),
[data licenses](https://musicbrainz.org/doc/About/Data_License),
[cover-art separation](https://musicbrainz.org/doc/Cover_Art), and
[Apple Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `musicBrainz` | `ws-2` | `musicReleaseGroup` | `nil` | Exact release-group MBID. |
| `musicBrainz` | `ws-2` | `musicRelease` | `nil` | Exact release MBID. |
| `musicBrainz` | `ws-2` | `musicTrack` | `nil` | Exact track MBID. |
| `musicBrainz` | `ws-2` | `musicRecording` | `nil` | Exact recording MBID. |
| `musicBrainz` | `ws-2` | `musicWork` | `nil` | Exact work MBID. |
| `musicBrainz` | `ws-2` | `musicArtist` | `nil` | Exact artist MBID. |

Release country, market availability, language, barcode, ISRC, and ISWC remain
metadata or typed secondary aliases. A MusicBrainz merge adds the destination
MBID as an alias while retaining the redirected MBID.

### MusicKit rejection

Apple Music/MusicKit is **rejected for metadata-only V1**, not merely deferred
as an equivalent provider. The current agreement's MusicKit clause ties album
art and music-related text to music playback or playlist management. DownTimed
V1 has neither. This rejection does not apply to the separately documented
iTunes Search API choices for Apple Books audiobooks and App Store apps, which
remain conditional promotional-catalog choices with their own linking and
attribution obligations.

### Research recommendation, not approval

Choose `MU-A` for core text metadata only after the owner confirms and obtains
the applicable commercial API plan. Use user-supplied artwork. If that plan is
not approved, choose `MU-B`. Keep `MU-X` rejected for V1.

### Key V1 edge cases

- work versus recording versus track on a particular release;
- release group versus edition/release;
- multi-disc track positions and hidden tracks;
- remaster, remix, live recording, compilation, and reissue;
- one recording on multiple releases;
- merged MBIDs and withdrawn/cancelled releases;
- barcode or ISRC collision without an exact MBID match.

### Owner question

Approve conditional `MU-A` with a commercial API plan and user-supplied art,
or choose `MU-B` manual-only? `MU-X` is not offered for V1 approval.

## Podcasts

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `PO-A` intrinsic RSS identity plus optional Apple discovery | `podcast:guid` is intended as a stable show ID. Episode GUID must stay stable across metadata and enclosure changes. Apple documents HTTP 301 plus `itunes:new-feed-url` migration and enclosure fallback when an episode GUID is absent. | Feed redirects and absent/duplicate GUIDs require reviewed aliases. Authenticated private-feed import needs a separate access-binding decision and is outside this provider choice. Apple discovery has Search API promotional constraints and an approximate 20 calls/minute limit. |
| `PO-B` Apple catalog only | Apple podcast collection and episode IDs are easy to search and distinguish show/episode entities. | Storefront listing is weaker than intrinsic feed identity and cannot represent private, unlisted, or non-Apple feeds. Apple promotional rules apply. |
| `PO-C` Podcast Index | Feed, URL, Apple, podcast GUID, and episode lookup coverage. | Most complete endpoints require registered API credentials. Cache and content-right terms require an approved adapter policy. No fixed general numeric rate limit was found in the reviewed official documentation. |

Official evidence: [Podcast Namespace show GUID](https://github.com/Podcastindex-org/podcast-namespace/blob/main/docs/1.0.md),
[Apple feed-migration and episode-GUID guidance](https://podcasters.apple.com/support/837-change-the-rss-feed-url),
[Apple episode metadata guidance](https://podcasters.apple.com/support/825-how-to-create-an-episode),
[Apple iTunes Search API](https://performance-partners.apple.com/search-api), and
[Podcast Index API](https://podcastindex-org.github.io/docs-api/).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `rss` | `podcast-guid` | `podcastShow` | `nil` | Exact nonempty `podcast:guid` text. |
| `rss` | `feed-url` | `podcastShow` | `nil` | Exact reviewed feed URL when no accepted `podcast:guid` exists. |
| `rss` | `episode-guid` | `podcastEpisode` | `nil` | Typed compound of the exact owning-show identity and the exact case-sensitive episode GUID. |
| `rss` | `enclosure-url` | `podcastEpisode` | `nil` | Lower-confidence typed compound of the exact owning-show identity and exact enclosure URL, only when GUID is absent. |
| `appleCatalog` | `apple-podcasts` | `podcastShow` | `nil` | Decimal Apple podcast collection ID; secondary alias. |
| `appleCatalog` | `apple-podcasts` | `podcastEpisode` | `nil` | Decimal Apple episode track ID; secondary alias. |

The typed episode compound must be length-framed or otherwise unambiguously
encoded when the persistence schema is selected. A bare episode GUID is not
globally sufficient because publishers control their own feeds. The semantic
identity is fixed as show plus GUID; this document deliberately does not invent
a persistence encoding before schema approval.

Storefront applies only to Apple discovery metadata. Season number, episode
number, publication date, title, and order are metadata. A 301,
`itunes:new-feed-url`, or newly observed feed URL adds an alias/provenance entry;
it never silently replaces show identity.

### Research recommendation, not approval

Choose `PO-A`. Prefer `podcast:guid`, fall back to exact reviewed feed URL, and
scope episode identity to the owning show. Use Apple Search only as an optional
conditional discovery adapter and keep Apple IDs as aliases. Defer Podcast
Index and authenticated private-feed import until their separate adapter/access
contracts are approved.

### Key V1 edge cases

- feed URL move with and without `podcast:guid`;
- duplicate or changed episode GUID;
- enclosure URL replacement;
- trailer, bonus, and full episode sharing similar titles;
- same episode republished in two feeds;
- deleted feed or delisted Apple catalog entry;
- authenticated/private feed;
- season and episode renumbering.

### Owner question

Approve `PO-A`, including reviewed feed relinking, show-scoped episode GUIDs,
Apple discovery as optional promotional metadata only, and exclusion of
authenticated private-feed import until separately designed?

## Apps

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `AP-A` Apple iTunes Search API/App Store catalog | App Store Apple ID is unique, automatically generated, uneditable, and used in the product URL. Bundle ID is a stable secondary identifier. | Search API country selects a storefront. App icons and other promotional content are allowed only under Apple's store-promotion/linking conditions. Approximate limit is 20 calls/minute. |
| `AP-B` bundle ID plus platform | Represents enterprise, sideloaded, removed, or otherwise non-store apps. | Metadata is manual unless another provider is approved. It must not auto-merge with an Apple-ID item; linking is reviewed. |
| `AP-C` local manual | Complete app-level tracking using an app-generated UUID. | No catalog discovery. Required when neither Apple ID nor bundle ID is known. |

Official evidence: [Apple App Store Connect app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information),
[App Store availability by account country/region](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store),
[app-transfer behavior](https://developer.apple.com/help/app-store-connect/transfer-an-app/overview-of-app-transfer/), and
[Apple iTunes Search API](https://performance-partners.apple.com/search-api).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `appleCatalog` | `app-store` | `app` | `nil` | Decimal Apple ID string. |
| `appleDeveloper` | `bundle-id` | `app` | `nil` | Exact bundle ID; secondary alias or `AP-B` primary. |

Version and build string are metadata for the app-level V1 item, not separate
owned-item identities. A later feature could introduce `appRelease`, but this
document does not approve it. App Store country, localized name, price,
availability, and icon response are snapshot provenance. A delisted app keeps
its local identity and last-known metadata.

### Apple Search API is a conditional promotional choice

`AP-A` uses the iTunes Search API, not MusicKit. Apple's Search API permits App
icons and other promotional content only to promote store content and requires
the relevant store link/badge presentation. If the owner rejects that
presentation, use the Apple ID as manually entered identity and user-authored
metadata/artwork rather than displaying Search API promotional assets.

### Research recommendation, not approval

Choose `AP-A` only if the owner approves Apple store promotion/linking. Keep the
Apple ID region-neutral, retain the storefront on metadata provenance, accept
`AP-B` as a reviewed secondary path, and use `AP-C` when no external ID exists.

### Key V1 edge cases

- App Store transfer without identity change;
- removed or region-unavailable app;
- same app across iPhone, iPad, and Mac distribution;
- bundle ID known but Apple ID unavailable;
- enterprise/sideloaded app;
- version and build updates;
- two local items intentionally tracking the same app.

### Owner question

Approve `AP-A` with Apple store links/promotion, region-neutral Apple IDs, and
app-level-only V1 tracking, plus `AP-B`/`AP-C` manual fallbacks?

## Board games

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `BG-A` BoardGameGeek XML API2 | Exact Thing IDs and distinct board-game, expansion, and accessory types. `versions=1` can return version information. | Application registration/approval required. Commercial use is licensed case by case. Public apps require linked Powered by BGG attribution. Official guidance recommends server requests and caching; the XML API2 page says about five seconds between requests currently suffices. No immutable version-ID or merge guarantee was verified for owned-edition identity. |
| `BG-B` Wikidata alias | Stable QIDs can describe a board-game concept, and merged items redirect. Data is broadly licensed. | QID is a work/concept alias, not a verified owned-edition catalog. Coverage and edition modeling are insufficient as the primary V1 provider. |
| `BG-C` manual-only | Local UUIDs can distinguish work, edition, expansion, and accessory without provider dependencies. | No automatic discovery or provider artwork. |

Official evidence: [BGG XML API registration, licensing, tokens, and attribution](https://boardgamegeek.com/using_the_xml_api),
[BGG XML API2 model and rate guidance](https://boardgamegeek.com/wiki/page/BGG_XML_API2),
[BGG XML API terms](https://boardgamegeek.com/wiki/page/XML_API_Terms_of_Use),
[Wikidata items](https://www.wikidata.org/wiki/Help%3AItems),
[Wikidata merges](https://www.wikidata.org/wiki/Help%3AMerging), and
[Wikidata licensing](https://www.wikidata.org/wiki/Wikidata%3ALicensing).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `bgg` | `xmlapi2` | `boardGameWork` | `nil` | Decimal BGG Thing ID for `boardgame`. |
| `bgg` | `xmlapi2` | `boardGameExpansion` | `nil` | Decimal BGG Thing ID for `boardgameexpansion`. |
| `bgg` | `xmlapi2` | `boardGameAccessory` | `nil` | Decimal BGG Thing ID for `boardgameaccessory`. |
| `wikidata` | `entity` | `boardGameWork` | `nil` | Exact QID; secondary alias only. |

The reviewed BGG documentation did not establish an immutable version ID for a
specific owned edition. Therefore, even if `BG-A` is later approved, the owned
`boardGameEdition` uses a local UUID until BGG supplies and contractually
supports an exact edition identifier. Language, publisher, printing, year,
region, and version details remain metadata.

### Research recommendation, not approval

Choose `BG-C` manual-only for V1. Reconsider `BG-A` only after application and
commercial-license approval plus an edition-ID fixture and written cache/image
terms. Keep Wikidata QIDs as reviewed work aliases, not canonical edition IDs.

### Key V1 edge cases

- base game versus expansion, accessory, compilation, and reimplementation;
- language edition and localized title;
- printing, publisher, component, or rulebook revision;
- deluxe, collector, and retail editions;
- one BGG Thing with several returned versions;
- provider merge or removed entry;
- user intentionally owning two copies.

### Owner question

Approve `BG-C` manual-only for V1, with BGG deferred until license and exact
edition-identity proof?

## Custom and Web

### Verified choices

| Choice | Verified fit | Blocking or limiting facts |
|---|---|---|
| `WEB-A` exact accepted URL | Deterministic, provider-free, preserves user intent, and never claims semantic equivalence that the Web standards do not establish. | Exact comparison can retain superficial duplicates. Owner must approve fragment and parse-failure behavior. |
| `WEB-B` WHATWG parsed/serialized URL | Deterministic browser-style syntactic serialization. | Syntactic normalization is not proof that two URLs identify the same resource. It can collapse distinctions the user intended. |
| `WEB-C` redirect or `rel=canonical` target | Useful alias/provenance signal. | Network-dependent and mutable. HTTP permanent redirects and publisher canonical hints do not prove application-level identity. Not suitable for automatic re-keying. |

Official evidence: [RFC 3986 URI equivalence](https://www.rfc-editor.org/rfc/rfc3986.html#section-6),
[WHATWG URL parsing and serialization](https://url.spec.whatwg.org/),
[RFC 9110 HTTP 301](https://www.rfc-editor.org/rfc/rfc9110.html#status.301),
[RFC 9110 HTTP 308](https://www.rfc-editor.org/rfc/rfc9110.html#status.308), and
[HTML `canonical` link type](https://html.spec.whatwg.org/dev/links.html#link-type-canonical).

### Proposed exact identity

| Provider | Namespace | Entity kind | Region/storefront | Exact value |
|---|---|---|---|---|
| `user` | `submitted-url` | `webLink` | `nil` | Exact accepted URL string. |
| `user` | `submitted-url` | `article` | `nil` | Exact accepted URL string. |
| `user` | `submitted-url` | `video` | `nil` | Exact accepted URL string. |

The user selects the entity kind. V1 validates that the submitted text is an
accepted absolute URL but does not rewrite it. It preserves case, percent
encoding, query order, fragment, and every other accepted character. WHATWG
serialization, redirect chains, and `rel=canonical` values can be stored as
aliases/provenance, never as automatic replacements. A parse failure creates a
provider-free custom item with a local UUID rather than inventing a repaired
URL.

There is no catalog rate limit or attribution requirement for `WEB-A` because
V1 performs no universal metadata scrape. Title, notes, and artwork are
user-authored. Network page-metadata or image extraction would require a
separate provider/content-rights decision.

### Research recommendation, not approval

Choose `WEB-A`, preserve fragments, and require explicit review before adding a
WHATWG, redirect, or canonical alias. Do not auto-merge URLs.

### Key V1 edge cases

- query order and signed/expiring query parameters;
- meaningful article section or video-timestamp fragment;
- uppercase/lowercase path distinctions;
- percent-encoded reserved characters;
- HTTP to HTTPS redirect;
- publisher changes `rel=canonical`;
- URL stops resolving;
- two URLs intentionally retained as separate items.

### Owner question

Approve `WEB-A` with preserved fragments and exact accepted strings, while
keeping parsed, redirect, and canonical forms as reviewed aliases only?

## Decision-ready recommendation bundle

This bundle is internally coherent, but remains unapproved:

| Category | Research recommendation, not approval | Required owner/contract gate |
|---|---|---|
| Movies/TV | `MTV-A` TMDB single provider; otherwise `MTV-C`. | Confirm noncommercial posture or written TMDB commercial agreement, attribution, and six-month cache. |
| Books | `BK-A` Open Library plus `BK-C`, user-supplied art. | Approve low-volume lookup, Work/Edition split, and ISBN alias policy. |
| Audiobooks | Conditional `AB-A` plus `AB-B`. | Approve Apple Books store promotion/linking or choose manual-only. |
| Games | `GM-C` manual-only. | Approve manual release identity or fund later IGDB partnership/topology proof. |
| Music | Conditional `MU-A`; otherwise `MU-B`. `MU-X` rejected. | Approve MusicBrainz commercial plan and user-supplied art. Do not approve MusicKit for metadata-only V1. |
| Podcasts | `PO-A`, intrinsic RSS plus optional Apple discovery. | Approve redirect/GUID rules and private-feed exclusion. |
| Apps | Conditional `AP-A` plus `AP-B`/`AP-C`. | Approve App Store promotion/linking and app-level-only V1 identity. |
| Board games | `BG-C` manual-only. | Approve BGG deferral pending license and edition-ID proof. |
| Custom/Web | `WEB-A`. | Approve exact URL, preserved fragment, and reviewed-only aliases. |

The owner can approve this bundle verbatim or amend individual choice codes.
Approval must state every category. Silence does not select a recommendation.
