# Marketplace A/B Dart–Rust

Archivio della prova sulla schermata Marketplace completa di Pokoin 1.3.3.
La strumentazione parte dal commit AppMobile [`c7e4289`](https://github.com/SabatinoRaffaella/cardvault/commit/c7e4289434b721114e84a218811ca23bfc4cc9e1).
Il telefono usato era un Realme RMX3760 con Android 13.

- [Misure delle due passate](marketplace-ranking-rmx3760.json)
- [Cronometro e rilevamento della prima riga disegnata](marketplace_rank_benchmark.dart)
- [Collegamento alla schermata, al controller e ai worker](integration.patch)
- [Build della copia temporanea Android](build_marketplace_ab.ps1)

Le due passate usano il dizionario PKD1 e le 171 query già presenti in
`pokoin_suggest/test/golden/queries.json`. Il test alterna quale motore inizia
per ogni query e usa la stessa schermata, lo stesso campo e lo stesso elenco.
Il timer parte da `onChanged` e termina a fine frame Flutter dopo il disegno
della prima riga del dizionario. Le anteprime remote delle carte hanno tempi
separati. In ogni passata ci sono 157 coppie misurate, 14 liste vuote su
entrambi i motori e nessuna differenza nell’ordine dei suggerimenti.

| Passata | Dart, mediana | Rust, mediana | Dart, p95 | Rust, p95 |
| --- | ---: | ---: | ---: | ---: |
| 1 | 50,4 ms | 34,0 ms | 101,6 ms | 68,1 ms |
| 2 | 51,9 ms | 36,0 ms | 101,3 ms | 70,9 ms |

## Riproduzione

Usa Flutter 3.47.5 e un checkout locale di Cardvault con il commit AppMobile
indicato sopra e i modelli scanner già disponibili. Lo script prepara una
copia isolata nelle directory di build. Il package Android
`com.vitologic.pokoin.rankmarket` può convivere con l’app Pokoin installata.

```powershell
./docs/migration/analysis/test_dart_speed/build_marketplace_ab.ps1 -Repository .
```

Il flag `-PrepareOnly` permette di verificare la preparazione e la patch prima
della compilazione. Per misurare su Android, installa l’APK prodotto, apri
**Pokoin A/B Marketplace** e scegli **Continua come ospite**. La misurazione
parte all’apertura del Marketplace. Il risultato è la riga
`POKOIN_MARKET_AB_RESULT` del log Flutter. Chiudi e riapri la copia per una
seconda passata.
