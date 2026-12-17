# Pokoin Mobile

Fork mobile mantenuto in [SabatinoRaffaella/cardvault](https://github.com/SabatinoRaffaella/cardvault), branch predefinito `AppMobile`.

Il progetto Flutter vive in `pokemon_card_vault/` e il punto di ingresso è
`lib/rebuild/main_mobile_prototype.dart`.

**1.4.3.1: Added deselect for Cards where Shipping Requires Different Routing** identifies affected cards, sellers and routes when shipping cannot be quoted. **Exclude this card / Exclude these cards** deselects only those offers from Checkout and recalculates shipping; the cards stay in the cart and can be selected again. App build `1.4.3+75`; all 30 Checkout checks pass and analysis is clean. Source update only, without a GitHub release. See [shipping route exclusion](pokemon_card_vault/docs/rebuild-cart.md#1431-shipping-route-exclusion).

**1.4.3+74 — Full Checkout Flow (no Stripe connection & Finalize Pay for now)** adds compact, collapsible English delivery/payment options, per-seller shipping estimates fetched from Pokoin, and EUR totals using a labelled preview rate of 200 PKN = €1. Local review is available; final payment remains disabled. All 27 Checkout checks pass. Source update only, with no GitHub release. See [Checkout details](pokemon_card_vault/docs/rebuild-cart.md#143-full-checkout-flow-preview).

**1.4.2+72 — Wishlist API history and local storage fixes** connects the Wishlist chart to the site’s daily sold-price API, keeps the local notification minimum separate, and fixes Android local-storage loading. The 11 Wishlist unit tests pass. Tests are now grouped by feature; see the [test index](pokemon_card_vault/test/README.md).

La **1.4.0+70 · Wishlist System Inception & Notifications** collega la wishlist
al diario notifiche e ai controlli periodici Android anche senza app aperta.
Condizione, lingua e frequenza sono configurabili; gli avvisi segnalano solo
nuovi minimi osservati. Le limitazioni Android e la persistenza locale sono in
[Wishlist e notifiche](pokemon_card_vault/docs/rebuild-wishlist-notifications.md).

La **1.3.4+69 · Search image fix and catalog listings** mantiene visibili le
immagini quando si aprono i dettagli dai risultati di ricerca e permette di
preparare una bozza listing dal catalogo o dalla collezione.
Le registrazioni del flusso sono in [docs/mock](pokemon_card_vault/docs/mock).

La **1.3.3+68 · Wishlist and Rust suggestions** salva i preferiti delle schede
Marketplace e usa Rust per ordinare i suggerimenti dei nomi su Android ARM64.
Le misure, il probe e i PDF sono in [docs/migration/analysis](docs/migration/analysis).

La 1.3.2 **Improved Caching** cerca subito in cache le prime due miniature di
ogni carosello Marketplace. Le altre si caricano quando diventano visibili.
La pulizia della cache parte in background dopo l'apertura.

L'aggiornamento 1.3.1 aggiunge la consultazione delle anteprime salvate di
Portfolio/Cardex offline e un suono Android quando lo scanner acquisisce una
carta riconosciuta. Pubblicato su `AppMobile`, senza tag o release.

## Avvio Android

```powershell
cd pokemon_card_vault
flutter pub get
flutter run --target lib/rebuild/main_mobile_prototype.dart -d <device-id>
```

Per prerequisiti, modelli locali dello scanner e APK leggere [INSTALLATION.md](pokemon_card_vault/INSTALLATION.md).

## Confine del fork

Questa copia contiene il client mobile, i progetti nativi Flutter, gli asset, i test Flutter e i contratti API utili al client. Le implementazioni server, le migrazioni del database, il sito HTML, i worker CDN e gli script di deploy/importazione sono stati rimossi dal branch mobile dopo il controllo delle dipendenze. Il tag `v1.2.1` conserva lo stato precedente alla pulizia.

Marketplace, account, collezione e scanner continuano a usare i servizi remoti gia configurati. Rimuovere una copia locale del server non spegne quei servizi e non rende autonoma offline la app. Il repository originale resta disponibile tramite il remote `upstream`; `origin` punta a questo fork. Le modifiche upstream vengono integrate soltanto con una operazione Git esplicita.

## Struttura

- `pokemon_card_vault/lib/rebuild/`: codice mobile attivo.
- `pokemon_card_vault/lib/old/`: precedente client Flutter, conservato come riferimento insieme ai suoi test.
- `pokemon_card_vault/assets/`, `android/`, `ios/`: risorse e progetti nativi.
- `pokemon_card_vault/docs/`: funzionalita mobile e contratti API di riferimento.
- `pokemon_card_vault/scripts/`: build APK, dizionario locale, diagnostica e test isolati delle regole Firestore.
- `pokemon_card_vault/firestore.rules`: riferimento delle regole di accesso ai dati usati dal client; nessun deploy automatico.

La documentazione operativa del client e in [pokemon_card_vault/README.md](pokemon_card_vault/README.md). L'APK della release [1.2.1](https://github.com/SabatinoRaffaella/cardvault/releases/tag/v1.2.1) include il Checkout compatto con carte verticali, modalita Sfoglia/Lente e selezione del gruppo su pressione lunga, mantenendo la versione `1.2.1+64`. Il tag conserva lo stato iniziale della release; le note collegano il sorgente esatto dell'APK aggiornato.
