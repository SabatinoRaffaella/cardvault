# Wishlist System Inception & Notifications — 1.4.0+70

The mobile Wishlist is available from Profile and the Notification Center. The heart in catalog card details uses the existing per-account Firestore watchlist; guests use their existing local Hive wishlist. Notification Center opens from the gear in the bell drawer or the full diary.

## Automatic monitoring

Android WorkManager persists a unique network-constrained job. Every approximately 15 minutes it checks which cards are due; daily, weekly and monthly schedules use local calendar dates and the selected local time. Each run processes at most five due cards to bound API load and worker duration. First observations establish a baseline without notifying. Only a strictly lower available offer, in the same selected condition and language, creates a new-minimum alert. Equal prices and rebounds above the previous minimum do not notify. Empty offers and API errors do not reset the stored minimum. Prices are compared in hundredths of PKN, without converting to another currency.

The monitor reads the existing public marketplace-listings API (up to 1000 returned listings) and applies condition/language filters. It tracks the minimum among returned available offers, not a guarantee about listings absent from the API response. Card names/images are hydrated separately. Historical sold prices are a different metric: marketplace-card-sales has been verified to return series.days with medianPkn, minPkn and maxPkn; it is not the trigger for availability alerts. The Wishlist graph shows actual local observations, with no synthetic points.

## Storage and lifecycle

Hive holds a device-local snapshot: monitored card IDs, selected filters, the lifetime minimum, current offer, last/next check, at most 60 observation points per card and at most 100 alert records. A short SQLite transaction is used only as a cross-engine/process mutex while opening, updating and closing Hive. Dart File.lock alone cannot serialize isolates on Android. Reads do not rewrite unchanged snapshots.

Account watchlists are re-read from Firestore using the restored Firebase session before a background check. Account mismatch skips work. Logout or account changes clear the previous account's local observations and diary. Filter changes start a new baseline. Removed cards lose their local observations and associated diary alerts, and existing corresponding Android alerts are cancelled. Schedule preferences remain device-wide. No Firebase credentials or API keys are copied into Hive.

A revision check rejects quotes that arrive after membership, filters, account or preferences changed. A bounded worker lease prevents overlapping foreground/background runs. The minimum update and new alert are persisted together. Pending Android deliveries survive a process restart and use stable notification IDs to replace, rather than duplicate, an alert on retry.

## Notification Center and limitations

In-app and phone delivery can be selected independently. Android phone alerts request the runtime notification permission; denial leaves the previous saved preference intact and explains how to retry. Turning both channels off suppresses checks. The bell opens Important announcements by default; new-minimum alerts appear in the green/blue Offers section. Individual dismissal and Clear remove actual stored diary alerts.

This version implements local Android background checks and local phone notifications. It does not deploy a backend scheduler or FCM push sender. WorkManager may be delayed by battery optimization, network availability and platform restrictions; force-stopping the app suspends execution until it is opened again. iOS background monitoring is not enabled. The app must have been opened after installation to register work. Settings and price samples are device-local and are not synchronized between phones.

## Validation

Public Pokoin price/history GETs were inspected without modifying backend state. Targeted Flutter static analysis and the standard profile ARM64 APK build are the delivery checks. No new test harness or unrelated regression suite is introduced. Receiving a real scheduled alert on a physical phone remains a device validation step; compilation alone does not establish that it has happened.
