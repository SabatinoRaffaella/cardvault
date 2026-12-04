# Migrazione e analisi

## Wishlist and Rust suggestions · 1.3.3+68

Il Marketplace usa Rust per il ranking dei nomi nel worker di
`pokoin_suggest` su Android ARM64. Il dizionario PKD1, la preparazione delle
query, le regole per espansioni e artisti e la presentazione Flutter restano
in Dart. Il worker usa il ranker Dart se la libreria non è disponibile o
se il binding restituisce un errore. Sulle altre piattaforme usa Dart.

- [Misure su Android e Linux](suggestion-ranking/README.md)
- [Sorgenti del probe Flutter](suggestion-ranking/probe)
- [Programmi di confronto Dart e Rust](suggestion-ranking/comparison)
- [Risultati delle misure](suggestion-ranking/results)
- [Analisi cache Dart e Rust](pdf/pokoin-cache-dart-to-rust.pdf)
- [Analisi della migrazione Rust](pdf/pokoin-migrazione-rust.pdf)

Il prototipo separato degli indirizzi conserva il suo
[controllo Cargo](https://github.com/SabatinoRaffaella/cardvault/actions/runs/47133711704)
e il [controllo dell’API Pokoin](https://github.com/SabatinoRaffaella/cardvault/actions/runs/47136664689).
L’API ha risposto HTTP 403 alla richiesta senza token. La lettura autenticata
è rimasta in attesa di un account di test.
