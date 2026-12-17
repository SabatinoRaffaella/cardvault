# Rebuild cart persistence

The active application starts at `lib/rebuild/main_mobile_prototype.dart`.
The previous cart implementation is now reference code under
`lib/old/providers/cart_provider.dart`; Rebuild does not import it.

## Responsibilities

- `controller/cart_controller.dart` consumes the account gate's replayed user-ID
  stream, delegates commands, exposes loading/saving/synchronization errors and
  retries, and maintains per-offer quantity and editability listenables. It also
  coordinates on-demand quick-add with CardService, ignoring late additions after
  a session change or disposal.
- `service/cart_service.dart` owns quantities, the 100-offer limit, separate real
  PKN and demo EUR totals, local hydration, pending edits and remote reconciliation.
- `provider/cart_local_provider.dart` implements local persistence through
  `HiveCartProvider`. `CartLocalProvider` is its injectable typed contract.
- `provider/cart_remote_provider.dart` implements authenticated Firestore reads
  and transactions through `FirestoreCartProvider` and `CartRemoteProvider`.
- `provider/cart_codec.dart` serializes typed snapshots to storage maps and reads
  the previous application's row format. This is serialization, not encryption.
- `presentation/shared/component/marketplace_cart_sheet.dart` presents the cart,
  thumbnails, quantity/remove/clear actions, persistence feedback and retry.

The composition root injects both DAO implementations into CartService and binds
CartController to the same AccountController used by the application gate.
Calling `CartService()` without providers still creates an in-memory service,
useful for isolated UI and existing demo tests. Injected services remain caller-owned.

## Grouped Checkout review

### 1.4.3.1: Shipping route exclusion

Source update **1.4.3.1: Added deselect for Cards where Shipping Requires Different Routing**
ships as app build `1.4.3+75`. It diagnoses missing shipping by parcel instead of
showing only a generic retry message. A selected parcel without an eligible
shipping quote prevents a complete Checkout total. For example, public GET
checks returned HTTP 200 with an empty options list for `CA → IT, cards=1`,
while `IT → IT, cards=5` returned rates. An empty rate list is distinguished
from a failed request. No fallback price or substituted origin is assumed.
The website can additionally resolve origins through its authenticated final
quote; this public preview continues using each saved listing's origin.

The UI identifies affected card names, seller and origin/destination, distinguishing
missing seller identity, invalid country data, failed requests, empty rate lists
and no eligible tracked service. **Exclude this card / Exclude these cards**
deselects exactly the affected parcel's offer IDs and recalculates shipping once,
without removing copies from the persisted cart. Other sellers' selections remain
intact, including sellers with the same display name and country. Select all or
the existing group/offer controls can include excluded cards again. International
origins with supported API rates are not blocked merely for being abroad.
All 30 Checkout checks pass, including mixed Italy/Canada recovery, multi-offer
parcel exclusion, seller isolation and reselection; static analysis
is clean. The profile ARM64 build 75 was installed on the connected Realme
with app data preserved and launched for Checkout testing. The update is
published as source on the fork's `AppMobile` branch without a tag or release.

### 1.4.3: Full Checkout Flow preview

Build `1.4.3+74` adds an English **Delivery & payment** sheet with collapsible
address, shipping and payment sections. Choosing an option collapses its section;
the EUR total and **Review payment** button remain outside the scrolling options.
The local review shows the selected offers, sellers, address and estimated totals.
**Confirm payment is disabled**: no order, inventory reservation, Stripe session,
card collection or payment finalization is performed. This is a source update to
the mobile fork, with a local APK and no GitHub release/tag.

Shipping uses the same public read-only route observed in the web checkout:
`GET /api/marketplace-shipping-options?fromCountry=IT&toCountry=IT&cards=1`,
with optional `toZip`. On 17 December 2026 its Italy-to-Italy response offered
untracked Posta Ordinaria at 130 EUR cents and tracked InPost at 499 EUR cents.
Those prices are fetched, not hardcoded. The response identifies seeded estimates;
the site separately uses an authenticated checkout-quote endpoint before payment.
The mobile preview does not call that final quote or create-order endpoints.

Selected copies are grouped into parcels by stable seller UID/ID and origin
country. Equal seller display names never merge parcels. A route/count/postcode
request can be shared by multiple parcels, while its shipping charge is counted
once for each seller parcel. Tracked/untracked choices are available only when
every parcel supports the service; missing seller identity, invalid routes or
failed quotes never become free shipping. Like the current site, untracked is
limited to item totals up to €20.00. Pokoin Flex is shown as coming soon.

Item conversion is the explicitly approved **preview rate: 200 PKN = €1**,
not an authoritative live EUR quote. Each selected offer line is rounded to
integer EUR cents before summing with API shipping cents. The UI labels the
conversion and estimated total. Cart prices and saved quantities retain their
original PKN values. No additional fees/taxes are inferred for this preview.

`CheckoutShippingProvider` validates EUR amounts and echoed route/count;
`CheckoutShippingService` owns parcel grouping, deduplication and a five-minute,
64-entry memory cache. A global two-request limit, 280 ms debounce and generation
guards bound quote work. No automatic retry loop is used. Selection, address,
quantity and account changes invalidate displayed quotes immediately; logout
clears payment selection/cache and late responses cannot restore another session.
Opening options/review refreshes expired estimates. Quotes are not persisted.

Validation: all **27 Checkout tests** pass, including shipping parsing, seller
charges, cache reuse, EUR arithmetic, unavailable routes, account isolation and
the complete local review at 320 logical pixels with 200% text. Rebuild source
and Checkout test analysis report no issues. Logs use `build/qa/checkout/`;
the protected historical cart QA remains untouched. Device checks for live Maps
authorization and actual shipping routes remain separate from mocked flow checks.

### Delivery addresses and optional embedded map

The compass at the top right opens the Delivery menu. Marketplace and card
details inject `profile.addresses`, the same account-owned address book used by
Profile. Radio selection is temporary to this Checkout route: it starts from the
saved default (otherwise the first address), follows edits, falls back after
deletion, and clears on logout/account changes. Selecting a radio does not write
the account default or add address data to Hive/the cart. The selected address
appears in the Checkout summary; order submission is still outside this review.

Add/edit uses `presentation/shared/component/shipping_address_editor.dart` in
both Profile and Checkout. All fields remain manually editable. The optional
210-pixel Google Map supports tapping and dragging a pin; **Usa questo punto**
explicitly copies available postal fields, preserving recipient, phone, apartment,
label and default status. Saving still uses the encrypted account-address API;
coordinates are temporary and are not added to that API's payload.

The shared form groups personal details separately from delivery details. Name/
phone, street/postcode and city/country use compact rows when width and text size
allow, otherwise they stack. Optional label/apartment fields are expandable;
character limits remain enforced without displaying counters below every field.

Android Maps setup: enable Maps SDK for Android in a billing-enabled Google Cloud
project and restrict its API key to `com.vitologic.pokoin`, the signing certificate
and Maps SDK for Android. Supply `POKOIN_GOOGLE_MAPS_API_KEY` as an environment
variable or a private Gradle property before running the normal APK helper.
`android/app/build.gradle` injects the manifest metadata; no key is committed or
returned to Dart. The native `pokoin.delivery/maps` channel exposes a configuration
boolean and postal lookups through Android Geocoder on a worker thread. It does
not request GPS/location permission. Only postal fields go to Maps/Geocoder.

Without a key, or outside Android, the editor offers **Apri Google Maps** using a
Maps URL, while manual saving remains available. A configured key's validity and
live tiles must be verified on a device with that key; those are not simulated by
the fallback or unit tests. Setup reference:
[Google Maps for Flutter](https://developers.google.com/maps/flutter-package/config).

Local testing: the user has supplied the Maps key through their private Gradle
configuration. Rebuilds can include it without putting it in the repository or
logs. Android embeds the key in the APK, so app/certificate and API restrictions
remain necessary; the APK is not a secret store. Live map authorization and
postal results require a phone check. Google Play release preparation is deferred
until the full Checkout flow is complete, per the user's 16 December preference.

Validation: eight focused cases in
`test/rebuild/checkout/checkout_delivery_test.dart`, six existing Checkout cases,
and the existing Profile phone-editor case pass. Coverage includes selection,
editing/removal, account isolation, stale reads/map responses, postal-only URLs,
preserving personal fields and saving without Maps. Focused Dart analysis is clean.

The cart's Checkout button closes its sheet before opening
`presentation/checkout/checkout_screen.dart` with the same CartController.
Marketplace and card-details entry points supply navigation callbacks so the
shared utility bar returns to the chosen main tab. Demo EUR rows remain outside
this review; only actual listing-backed PKN rows are grouped.

`CheckoutService` builds an insertion-ordered map keyed by canonical card ID,
condition, language and normalized, deduplicated/sorted variant attributes.
Seller and price are excluded from that visual key. Each immutable group keeps
the original ListingCartItems, including listing IDs, seller metadata, individual
prices, quantities and preserved storage data; equal-price sellers are never
merged into one offer. Group totals sum unit price times quantity for each offer.

`CheckoutController` owns route-local selected quantities and the active listing
ID for each group. Whole-group and per-offer selection support partial quantities;
the selected total is distinct from the full cart/group total. Selection is not
persisted as another cart. Cart updates reconcile quantities and remove stale
selection/selector entries; removing an earlier offer does not retarget the
selected seller through a shifting numeric index. Shared cart loading and account
changes clear unavailable rows through the existing cart lifecycle. Disposing
Checkout detaches its listener without disposing the shared cart.

The Checkout overview presents separate upright card carousels per Pokemon
name family. `CheckoutService.piles` adds an insertion-ordered parent map above
the exact card/condition/language/variant groups: Espeon and Espeon EX can share
the Espeon pile, while Flareon is a separate pile. The current card model has no
species ID, so family names are derived conservatively from the stored display
name by removing known trailing mechanics (EX/GX/V/VMAX/VSTAR etc.). Regional,
owner and multi-Pokemon names remain distinct; no substring matching or extra
catalog request is used. This is a presentation projection, not a change to the
persisted card or listing identities.

Checkout displays one family bundle at a time, with previous/next buttons and
a hold-and-drag gesture: left advances, right returns to the previous bundle.
Each pile retains its own active group and offer selection.
An ordinary horizontal swipe on the cards browses one group at release (left:
next, right: previous). At a group's boundary it moves to the adjacent family
bundle when available, including single-group bundles. It works in Sfoglia and
Lente without opening the offer dialog or changing purchase quantities. The
gesture requires deliberate horizontal travel or a fast flick; canceled/tiny
drags do nothing. Normal vertical page scrolling stays available. The existing
hold recognizer wins after its timeout, keeping hold-to-select, upward copy
removal and direct sideways bundle navigation separate from the quick swipe.
The swipe follow-up passes the six targeted tests in `checkout_test.dart`,
including ordinary left/right swipes, long-press direction separation, vertical
and tiny drags, offer browsing/removal/Undo and narrow-screen dialogs. No unrelated
or visual test suite was run; source analysis and the standard APK build are used
alongside these functional Checkout checks.
The active group is upright, centered and in front. Up to two neighboring group
faces per side appear smaller and turned slightly in perspective; only these
visible groups build cached artwork. Up to four paper layers indicate copies,
while numeric quantities remain exact. The carousel uses the available width,
keeps the original portrait card ratio and clips outer faces within its viewport.
A single active-group summary with a thumbnail replaces the repeated group rows;
previous/next buttons and a bounded position indicator remain below it. Reduced
motion disables position/transform animations. Each exact group's
outline color is derived deterministically from its immutable key, not its list
position: sorting, removing other groups, changing price or reopening Checkout
does not recolor it. The same accent is used on its face and active summary
border. Theme brightness adjusts color lightness for readability.
Artwork uses the existing image cache without downloading every copy. In the
default Sfoglia mode, tapping a group/face/label changes only the active group.
The explicit Lente mode makes those taps open its central, scrollable offer dialog;
previous/next group arrows always browse without opening it. The zoom-icon details
button provides a direct inspection shortcut in either mode. The screen owns this
temporary mode across bundle switches; it does not change purchase selection,
cart persistence, or the hold/drag actions. Pokemon from
different name families are never inserted into the same visual stack.

The dialog shows an accessible previous/next offer selector, seller/origin,
country, unit price, cart quantity, selected-copy controls and exact offer/copy
removal commands delegated to CartController. Holding the stack and dragging up
removes exactly one copy of its active offer on release. A stationary hold reveals
a raised checkbox strip above the stack. Release, then tap it to select/deselect
the entire active card/condition/language/variant group, including its sellers;
other groups in the Pokemon bundle are unaffected. Partial selection is shown
as indeterminate. The strip can be closed and resets when the active offer changes;
once dragging starts, the action hint replaces it. An equivalent group-selection
button remains in the dialog for accessibility. The gesture locks its
axis and requires an 80 logical-pixel movement after a long press; ordinary
page scrolling and short drags do not remove copies. Buttons remain available.
Annulla in the snackbar, app bar and dialog restores the last removed copy,
including its listing identity, saved storage data and selected quantity delta.
Undo is scoped to this Checkout route and cart session: account changes invalidate
it. Restoring a removed row uses normal cart persistence without a catalog fetch.
The layout adapts at narrow widths
and larger text scales. Empty, loading and persistence-error states use the
existing cart state. Styling lives in `style/checkout_style.dart`: Checkout and its
dialog use the approved preview's cream/brown/olive palette, respecting brightness
without changing the saved app appearance or other screens. The dialog's group
picker is a compact menu button, without a floating form-field label. A single
offer has a caption without disabled navigation arrows; a single copy has an
include toggle without an unnecessary quantity stepper. Multi-copy offers retain
quantity selection, and seller/price information stays in one compact panel.

The compact presentation/hold-selection follow-up preserves existing tests without
creating or running suites for this styling work. Validation uses source analysis
and the standard local profile ARM64 APK build; phone interaction remains a manual
check. Earlier test totals below refer to the initial functional implementation.

Validation for 1.2.1: 23 targeted Checkout/cart tests passed, covering grouping,
offer selection, one-copy removal, Undo persistence/account isolation, directional
hold gestures and 320/390 logical-pixel layouts at 200% text size. QA output lives
in the app's `build/qa/checkout/`; the historical protected cart QA is unchanged.

This is a review/selection screen, not a purchase submission. It creates no
order or payment; final totals still need an authoritative backend quote per
seller with current stock/prices. The 1.4.3 preview above fetches shipping estimates
when selected parcel inputs change; browsing groups or offers alone adds no calls.

Validation: `test/rebuild/checkout/checkout_test.dart` covers seller identity at equal
prices, variant normalization, cumulative prices, partial selection, stable IDs
after removal, and cart-to-Checkout at 320/390 logical pixels with 2× text.
Together with `cart_widget_test.dart`, eight targeted tests passed for the
initial grouped Checkout implementation. The subsequent stack presentation was
statically analyzed; tests were preserved and not rerun/expanded for this visual
iteration, following the workspace's styling scope. The protected historical
cart QA is not used or modified.

## Live offers and price-side cart actions, 2026-10-17

Catalog search tiles and top sellers show the cart button immediately to the
left of the indicative catalog price. They perform no listing requests while
building or scrolling. On tap, CartController reads card metadata and fresh
available offers through CardService -> CardProvider, selects the cheapest valid
offer and adds that listing snapshot. The confirmation includes the actual
seller, condition, language and PKN price, which may differ from the catalog
estimate. Repeated taps during the same action share one request/addition.
An empty/error response never falls back to adding the catalog price; reaching
the chosen offer's stock limit does not silently select another seller.

Real CardDetails now requests metadata and listings independently on opening;
the previous explicit `includeListings: false` and demo Shop wiring apply only
to the historical implementation. Shop, the price under the artwork and
Migliore offerta observe the same live ListingsState. Language/condition filters
are shared and local, best offer is the cheapest matching row regardless of Shop
sort order, and errors expose a listings-only retry. Each offer action appears
to the left of its actual price and respects its quantity/stock constraints.
DemoCard routes retain explicit examples and never call the listing API.

CardProvider owns HTTP and typed parsing for
`GET /api/marketplace-card-page?cardId=<canonical-id>` and
`GET /api/marketplace-listings?cardId=<canonical-id>&limit=80`, using the configured
MARKETPLACE_API_BASE_URL or https://api.pokoin.com. It rejects mismatched card IDs,
inactive/zero-stock/nonpositive-price offers and duplicate listing IDs; prices
and canonical IDs pass through unchanged. CardService retains the metadata cache
and shared in-flight requests, while listing availability is fetched anew for
each later user action/opening. No polling or purchase API was added.

Public read-only checks returned 59 live offers for each of sample cards 222498
and 222496 and a successful empty result for 274416 on 2026-10-17. No cart,
listing or purchase was written to production by these checks.

## Grouped Shop and mobile filters, 2026-10-17

Shop groups matching listings by their declared origin. `MarketplaceListing.origin`
uses `source`, `sourceMetadata.provider` and recognized CardTrader listing-ID
prefixes: CardTrader offers remain in CardTrader even when their display seller
is pknreserve. Native `pokoin_user_*` offers are grouped as Pokoin, explicit
reserve sources as CardReserve, other declared origins retain a readable source
name, and missing/unknown origins use the user-requested CardReserve fallback.
The fallback label does not assert a backend origin that was not supplied.

Each source group starts expanded with four rows in the current sort order
(cheapest first by default). Its header shows displayed/matching counts and the
lowest matching price, and can collapse/reopen the section without losing its
page. “Mostra altre 4” reveals the next four rows for that source independently;
the last batch may be smaller. Listing rows remain lazy slivers inside the group.
This is local progressive display of the offers returned by the existing
`limit=80` request, not a new server-side pagination API or extra HTTP requests.

Shop's **Condizioni** and **Lingua** buttons open mobile selection sheets with
the actual available values and an option to clear the filter. Filters apply to
all fetched offers, including rows not yet displayed, and remain shared with
Migliore offerta and the artwork buy action. Filter/sort changes reset groups to
their first four matching rows and reopen them; pagination/collapse never changes
the actual best-offer calculation or cart quantities. UI components receive the
state/callbacks; CardDetailsController owns page/collapse actions and ListingsState
provides immutable group projections.

A read-only public check for Espeon ex 30th Celebration, canonical card ID 813462,
returned 49 active `cardtrader_live` offers on 2026-10-17. It therefore appears as
one CardTrader group with four initial rows. No production data was changed.

## Local storage and migration

Hive stores one versioned snapshot under the `snapshot` key, including real offer
rows and pending absolute edits/removals. A single `put` followed by `flush`
replaces the previous clear-and-reinsert sequence. Local writes run in order,
including writes already queued when the session changes.

Guests use `rebuild_cart_v1_guest`; authenticated users use
`rebuild_cart_v1_user_<SHA256(uid)>`. The digest provides stable, collision-resistant
box naming; it does not encrypt the data. Demo cards and their example EUR total
are never serialized.

When no new snapshot exists, the DAO reads `cart_items_guest` or the previous
`cart_items_<uid-with-colons-replaced>` box. Only guests may fall back to the old
global `cart_items` box. Migration preserves those original boxes. Saving an empty
new snapshot records completion, preventing removed items from being reimported.
Legacy rows with a card but no selected listing are not converted into real offers;
their original local/remote records remain intact. Imported account offer rows
become pending absolute edits, so migration never sums local and remote copies.

Local read failures block edits until retry succeeds, rather than overwriting an
unread cart with an empty snapshot. Local write failures keep current UI state and
show a retry message. No guest cart is automatically merged into a signed-in account.
Account caches remain scoped to their owner when signing out.

## Remote synchronization

Authenticated users reuse `user_carts/<uid>` with the existing `items` array and
`updatedAt` server timestamp. Firestore security rules already allow the owner
to read/write this document with at most 100 rows; no rules were changed.
The provider also checks that Firebase's current user matches the requested UID.

After local hydration, the service either reads the server snapshot or sends
durable pending edits. A transaction applies only edited listing IDs to the latest
document and preserves other rows, including legacy rows the UI cannot represent.
Each edit sets an absolute quantity or removes the row: repeated synchronization
does not increment quantities again. Concurrent edits to different offers survive;
for the same offer, the last committed absolute edit wins. This does not implement
a cross-device additive quantity merge.

Edits made during a read or write stay overlaid on the response and are sent in
the next iteration. Only the exact edit objects submitted in a successful request
are acknowledged. Pending edits and removals survive restart. Errors keep the
local cart usable; startup/session changes, opening the cart, new edits or the
retry action attempt synchronization again. There is no polling, connectivity
listener or realtime Firestore subscription.

Session changes immediately clear the previous displayed cart. Generation checks
ignore late results; a rapid return to the same account waits for its previous
commit, while another account can start independently. Already queued local writes
retain their captured owner. Old remote operations never populate the new UI.

## Purchase boundary

The cart uses the chosen offer's saved price and stock snapshot, never the
catalog's indicative price. Quantity additions respect that stock snapshot;
the UI identifies availability as requiring verification before purchase.
The grouped Checkout review adds public API shipping estimates and an explicitly
labelled preview EUR conversion. It does not add order submission, payment,
inventory reservation or fresh server validation of the final purchase amount.
The existing `/api/marketplace-cart` endpoint is analytics only and is not used
as a persistence API.

## Validation, 2026-10-17

All 169 Rebuild tests passed in `rebuild-cart-check-20261017`, an isolated Flutter
verification project using identical Rebuild/test source copies and cached
dependencies; SHA256 equality was verified for all 150 copied Dart files.
Flutter analysis of the actual Rebuild source/tests reported no issues.
The full checkout's known Windows native compiler dependency is
avoided without changing production dependencies. New coverage includes actual
Hive disk close/reopen and migration, Firestore DAO contracts with controlled SDK
fakes, idempotent patches, offline recovery, ordered writes, in-flight edits,
account isolation, and the shared application session. Cart widgets fit 320/390 px
at 200% text size and support retry and clear actions.

No real account credentials were entered and no production cart documents were
written during validation. Live authenticated synchronization remains a phone check.

The standard APK script rebuilt and verified the profile ARM64 artifact at
`build/app/outputs/flutter-apk/Rebuild/pokoin-profile-phone-arm64-Rebuild.apk`,
preserving the previous APK in `build/emulator-apk-backups/`.
Size: 102165850 bytes. SHA256:
`12E0A3482C5AE5459453097B3B2C841ED3935C9B0476D104A579AD685755DB7A`.

The live-offer follow-up passed all 177 Rebuild tests, including quick-add request
deduplication, actual offer price/provenance, unavailable/failed reads, stock
limits, session changes, filtered best-offer selection and mobile layouts.
The four detail-layout scenarios also passed with rendered previews; phone
best-offer and Shop previews were visually inspected. This follow-up refreshes
the same profile ARM64 APK; its final checksum is recorded in the local
Obsidian Event for this change.

The grouped-Shop follow-up passed all 182 Rebuild tests, including source
recognition, independent four-row pages, partial final batches, collapse/reopen,
filter resets and condition/language selection at 320/390 px with 200% text.
Static analysis reported no issues. The same profile ARM64 APK is refreshed for
this follow-up; its metadata is recorded in the corresponding local Obsidian Event.

During final verification, separate expansion/navigation changes appeared in the
shared checkout and were preserved. A compatibility rerun against that newer tree
passed 181 tests; one discovery test still expected the removed expansion-preview
text `120 carte nel catalogo`. The listing-group/filter tests passed in that rerun.
The earlier complete 182-test run and static analysis passed before those separate
changes, and the changed listing sources match the verification copies.

## Local APK storage policy (2026-10-17)

The current helper keeps one final profile ARM64 APK at
`build/app/outputs/flutter-apk/Rebuild/pokoin-profile-phone-arm64-Rebuild.apk`.
It moves the verified Flutter output into that path without retaining another
exported copy. The latest user policy keeps at most three distinct preceding
versions in `build/emulator-apk-backups/`; successful saves prune older versions
of this helper's hash-named history. The current IDE debug APK is preserved.
Earlier validation records describe the previous backup policy; the user's
2026-10-17 single-copy request supersedes it. Flutter/Gradle internal build
outputs are retained, and normal IDE runs can recreate their temporary APKs.
