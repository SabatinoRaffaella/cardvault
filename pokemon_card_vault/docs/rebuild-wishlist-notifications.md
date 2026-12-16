# Wishlist System Inception & Notifications — 1.4.0+70

The mobile Wishlist is available from Profile and the Notification Center. The heart in catalog card details uses the existing per-account Firestore watchlist; guests use their existing local Hive wishlist. Notification Center opens from the gear in the bell drawer or the full diary.

## Automatic monitoring

Android WorkManager persists a unique network-constrained job. Every approximately 15 minutes it checks which cards are due; daily, weekly and monthly schedules use local calendar dates and the selected local time. Each run processes at most five due cards to bound API load and worker duration. First observations establish a baseline without notifying. Only a strictly lower available offer, in the same selected condition and language, creates a new-minimum alert. Equal prices and rebounds above the previous minimum do not notify. Empty offers and API errors do not reset the stored minimum. Prices are compared in hundredths of PKN, without converting to another currency.

The monitor reads the existing public marketplace-listings API (up to 1000 returned listings) and applies condition/language filters. It tracks the minimum among returned available offers, not a guarantee about listings absent from the API response. Card names/images are hydrated separately. Historical sold prices are a different metric: marketplace-card-sales has been verified to return series.days with medianPkn, minPkn and maxPkn; it is not the trigger for availability alerts. From 1.4.2+72, the Wishlist graph reads API daily sold medians for the selected condition/language. These historical sales never seed or overwrite the local available-offer minimum used by notifications.

## Storage and lifecycle

From 1.4.3+73 the foreground Wishlist uses the same public card service as Cart,
Cardex and card details. An in-flight card lookup and the five-minute card cache
are shared by card ID. The 1,000-row price check stays separate from the
80-row shopper listing request. WorkManager has its own isolate and shares the
monitor lease through storage. Runs without due work or pending phone deliveries
skip remote membership checks and lease writes. When work is due, signed-in
membership is still verified before retrieving offers. The 30-second UI poll
checks the Hive file timestamp and size before reopening an unchanged snapshot.

Hive holds a device-local snapshot: monitored card IDs, selected filters, the lifetime minimum, current offer, last/next check, at most 60 observation points per card and at most 100 alert records. A short SQLite transaction is used only as a cross-engine/process mutex while opening, updating and closing Hive. Dart File.lock alone cannot serialize isolates on Android. Reads do not rewrite unchanged snapshots.

Account watchlists are re-read from Firestore using the restored Firebase session before a background check. Account mismatch skips work. Logout or account changes clear the previous account's local observations and diary. Filter changes start a new baseline. Removed cards lose their local observations and associated diary alerts, and existing corresponding Android alerts are cancelled. Schedule preferences remain device-wide. No Firebase credentials or API keys are copied into Hive.

A revision check rejects quotes that arrive after membership, filters, account or preferences changed. A bounded worker lease prevents overlapping foreground/background runs. The minimum update and new alert are persisted together. Pending Android deliveries survive a process restart and use stable notification IDs to replace, rather than duplicate, an alert on retry.

## Notification Center and limitations

In-app and phone delivery can be selected independently. Android phone alerts request the runtime notification permission; denial leaves the previous saved preference intact and explains how to retry. Turning both channels off suppresses checks. The bell opens Important announcements by default; new-minimum alerts appear in the green/blue Offers section. Individual dismissal and Clear remove actual stored diary alerts.

This version implements local Android background checks and local phone notifications. It does not deploy a backend scheduler or FCM push sender. WorkManager may be delayed by battery optimization, network availability and platform restrictions; force-stopping the app suspends execution until it is opened again. iOS background monitoring is not enabled. The app must have been opened after installation to register work. Settings and price samples are device-local and are not synchronized between phones.

## Validation

Public Pokoin price/history GETs were inspected without modifying backend state. Targeted Flutter static analysis and the standard profile ARM64 APK build are the delivery checks. No new test harness or unrelated regression suite is introduced. Receiving a real scheduled alert on a physical phone remains a device validation step; compilation alone does not establish that it has happened.

## 1.4.1 local loading correction

Android sqflite maps execute to execSQL, which rejects the result row returned by PRAGMA busy_timeout. The guard database now configures that PRAGMA through rawQuery; no Hive box is deleted or reset. Wishlist membership is displayed independently from the monitor snapshot, with a retry action rather than an incorrect empty-list message on storage failure. Metadata hydration loads names and images in small groups independently of scheduled price checks. NM remains the initial condition, with user-selectable condition/language filters. Invalid saved chart points are skipped; invalid legacy filters restart only the comparison baseline with NM/EN defaults. The profile ARM64 handoff is 1.4.1+71. On 2026-12-14, build 71 was installed over the existing app on the Realme RMX3760 without clearing data. The physical-device Wishlist displayed Poliwrath and Espeon ex with names and thumbnails; Poliwrath showed 28.00 PKN under NM/EN. The condition menu exposed NM, M, SP, MP, PL and PO and was closed without changing the saved filter. The local-read error and incorrect empty-list message did not recur after reopening/reloading the view. This verifies card loading; scheduled background notification delivery remains a separate validation.

## 1.4.2 API history and Wishlist unit tests

Inspected the public Espeon page for canonical card 813462 and its deployed bundles: index-DDm_iCWg.js defines the marketplace-card-sales client and Card-DJWlau3W.js calls it with slices=1, then aggregates daily medianPkn rows by condition/language. GET https://api.pokoin.com/api/marketplace-card-sales?cardId=813462&slices=1 returned 101 public slices on 2026-12-14. The equivalent filtered GET with condition=NM&language=EN returned 32 days from 2026-09-27 through 2026-12-13 (last median 279 PKN). The API source is cardtrader_removed_sale; this is sold-history analytics, not the current asking-price floor.

The mobile history provider requests that filtered endpoint, validates slice identity, parses series.days (rows can be empty), and plots medianPkn with UTC calendar dates on the x axis. Empty/malformed/failed responses never fabricate a graph or replace card membership. A small five-minute memory cache is keyed by card/condition/language; stale responses after a selection change are discarded. The history path does not write Hive or call the alert monitor. The local minimum still uses available marketplace listings for the same selected filters and updates only on a strictly lower observed price.

Explicitly requested unit tests live in test/rebuild/wishlist/wishlist_storage_test.dart, wishlist_history_test.dart and wishlist_monitor_test.dart. Eleven tests passed: actual Hive insertion/deduplication, read/reopen persistence and targeted deletion; API series selection/validation/cache/error behavior; baseline/new-minimum rules, missing offers/API failures, filter changes and removal of observations/alerts. Tests use temporary local Hive directories and HTTP doubles, without touching phone data, live account state or protected cart QA. Output: build/qa/wishlist/unit-tests.log. The mobile handoff is 1.4.2+72.
