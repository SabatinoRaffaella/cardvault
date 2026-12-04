# Ranking dei suggerimenti Dart e Rust

Il probe Android usa il worker dei suggerimenti del Marketplace in una
schermata Flutter separata. Il confronto alterna i due motori sullo stesso
telefono, con lo stesso dizionario da 10.009 nomi e le stesse 171 query.
Il timer parte alla modifica del campo e si ferma a fine frame Flutter.
Il test usa una query di riscaldamento e include l’attraversamento del bridge.

| Misura sul Realme RMX3760, Android 13 | Dart | Rust |
| --- | ---: | ---: |
| Mediana | 50,19 ms | 35,59 ms |
| 95° percentile | 102,18 ms | 68,90 ms |
| 99° percentile | 201,48 ms | 89,47 ms |

157 query hanno mostrato suggerimenti. Le altre 14 hanno restituito liste
vuote. Nessuna differenza è stata rilevata nei suggerimenti e nel loro ordine.
Il test del solo ranking su Linux ha confrontato tutte le 171 query e
4.618 posizioni. Le misure Linux escludono caricamento del dizionario,
preparazione delle query, cache dei risultati, bridge e UI.

[Misure Android in JSON](results/android-rmx3760.json) ·
[Build del probe misurato](https://github.com/SabatinoRaffaella/cardvault/actions/runs/47329234931) ·
[Confronto Linux](https://github.com/SabatinoRaffaella/cardvault/actions/runs/47329235166)

## Riproduzione e libreria Android

I workflow [Dart e Rust](../../../../.github/workflows/compare-rust-suggestion-ranking.yml)
e [APK del probe](../../../../.github/workflows/build-rust-suggestion-phone.yml)
usano questo archivio e gli asset di `pokoin_suggest`. Apri il probe
`com.vitologic.pokoin.rankprobe` su Android ARM64 e tocca **Confronta Dart e Rust**.
L’app mostra mediana e p95 e scrive i dati completi nel log `POKOIN_RANK_PHONE`.

Il sorgente Rust usato dall’app è nel [crate nativo](../../../../pokemon_card_vault/lib/rebuild/packages/pokoin_suggest/native).
Gradle include la [libreria ARM64 già provata](../../../../pokemon_card_vault/android/app/src/main/jniLibs/arm64-v8a/libpokoin_suggestion_rank_bench.so).
Viene dal [commit del probe](https://github.com/SabatinoRaffaella/cardvault/commit/3d9bdfc4378b77dbe6ed530d85e3c48e6d9c94a1)
e ha SHA-256 `973ffe2d2be362132639b51a9a4aa623389423e190bdb69012a6e81516116cf6`.
Il compilatore del probe era Rust 1.100.1. Gli
[avvisi delle dipendenze native](../../../../pokemon_card_vault/android/app/src/main/assets/pokoin-suggestion-rust-notices.txt)
sono inclusi nell’APK.

Per ricompilare la libreria su Linux, imposta
`CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER` su
`aarch64-linux-android26-clang` del tuo Android NDK, installa il target con
`rustup target add aarch64-linux-android` ed esegui
`cargo build --release --lib --target aarch64-linux-android` dal crate nativo.
Aggiorna poi la libreria in `jniLibs/arm64-v8a` e rifai il confronto.
