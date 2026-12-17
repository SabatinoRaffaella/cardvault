# Flutter test index

Active mobile tests live under `test/rebuild/<feature>/`. Tests for the previous client in `lib/old/` live under `test/legacy/<feature>/`. The reorganization preserves all 83 test files, their assertions, and the existing fixtures.

## Active Rebuild tests

| Feature | Directory | Test files | Scope |
| --- | --- | ---: | --- |
| account | [test/rebuild/account](rebuild/account/) | 4 | Authentication, profile and shipping addresses |
| appearance | [test/rebuild/appearance](rebuild/appearance/) | 1 | Appearance settings |
| cardex | [test/rebuild/cardex](rebuild/cardex/) | 13 | Cardex, collection, ownership, artwork and expansion filters |
| card_details | [test/rebuild/card_details](rebuild/card_details/) | 6 | Card details, listings, layout and artwork |
| cart | [test/rebuild/cart](rebuild/cart/) | 6 | Cart providers, persistence, services and widgets |
| checkout | [test/rebuild/checkout](rebuild/checkout/) | 4 | Grouped Checkout, addresses/Maps, API shipping estimates, EUR preview and local payment review |
| search | [test/rebuild/search](rebuild/search/) | 6 | Search, artists and suggestions |
| marketplace | [test/rebuild/marketplace](rebuild/marketplace/) | 9 | Marketplace home, discovery, cache and navigation |
| shared | [test/rebuild/shared](rebuild/shared/) | 2 | HTTP and image URL helpers |
| scanner | [test/rebuild/scanner](rebuild/scanner/) | 2 | Scanner and scan clipboard |
| wishlist | [test/rebuild/wishlist](rebuild/wishlist/) | 3 | Wishlist Hive CRUD, API history and new-minimum alerts |

Shared Rebuild fixtures remain in [rebuild/fixtures](rebuild/fixtures/). Relative imports between feature groups are intentional where an existing test reuses helpers. Shared legacy data remains in [fixtures](fixtures/).

## Previous-client tests

- [account](legacy/account/)
- [app](legacy/app/)
- [cart](legacy/cart/)
- [community](legacy/community/)
- [marketplace](legacy/marketplace/)
- [scanner](legacy/scanner/)
- [search](legacy/search/)
- [shared](legacy/shared/)

These tests retain their existing lib/old imports and are not the current Rebuild entry point.

## Running a focused group

Run commands from `pokemon_card_vault/`:

~~~powershell
flutter test test/rebuild/wishlist
flutter test test/rebuild/search
flutter test test/rebuild/cardex
~~~

Choose only the group needed for the requested work. Organizing files is not a request to run every suite. The user's restrictions on theme-related tests still apply. The 11 Wishlist unit tests cover real temporary Hive insertion/read/reopen/deletion, API history, and local minimum/alert rules. Their output is kept in `build/qa/wishlist/`.

## Scope and preservation

- Main app tests stay in this repository. Do not copy them into new dated harnesses.
- The standalone suggestion package keeps its package-owned tests under `lib/rebuild/packages/pokoin_suggest/test/`.
- Existing isolated harnesses are indexed in [the workspace test index](../../../tests/README.md); they remain at their existing paths.
- The protected `rebuild-cart-check-20261017/build/qa` directory and its parent workspace must not be moved, cleaned, overwritten or used for scratch output.
- New tests should use the matching feature folder; shared fixtures belong in the existing fixture folders.
