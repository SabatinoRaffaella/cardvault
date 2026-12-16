# Cache Rebuild

- `marketplace_home_cache.dart`: snapshot versionato dei due caroselli, massimo
  12 espansioni e 12 carte. Le due sezioni hanno date indipendenti e vengono
  conservate per 7 giorni. Al riavvio sono mostrate prima dell'aggiornamento.
  Una copia completa salvata da meno di 5 minuti viene riutilizzata senza GET;
  Riprova forza l'aggiornamento. Una copia parziale non evita il caricamento.
  Il ripristino attende al massimo 280 ms: letture come quelle da 252–260 ms
  misurate sul telefono possono completarsi senza richieste ai metadati.
  Appena la lettura termina si prosegue, senza un'attesa fissa di 280 ms.
- `marketplace_image_cache.dart`: unica istanza della cache immagini, budget
  di 64.000.000 byte (64 MB) di contenuto e massimo 240 immagini indicizzate;
  rimozione delle immagini non utilizzate per 30 giorni. La home cerca subito
  in cache le prime due miniature per carosello. Sulle reti Android non a
  consumo, a coda libera, può anticipare una miniatura nella direzione di scorrimento.
  Il manager consente al massimo 2 download contemporanei. La cache è condivisa
  da ricerca/suggerimenti, caroselli, dettaglio, Cardex, scanner e carrello:
  il limite dei 12 metadati dei caroselli non è il limite delle immagini.
  `ImageCacheRepository` usa lo stesso `ImageCacheFileSystem` dei download per
  eliminare i file prima dei record, evitando i residui dovuti ai percorsi
  relativi della dipendenza. Le letture possono iniziare appena apre l'indice.
  La manutenzione parte in background dopo 10 secondi e applica il budget in
  ordine di ultimo utilizzo. Al primo passaggio controlla anche i file UUID
  non indicizzati, escludendo quelli modificati da un minuto prima
  dell'apertura in poi per proteggere i download in corso. I download possono
  superare temporaneamente il budget; database e allocazione del filesystem
  non sono inclusi nei 64 MB di contenuto. L'evizione invalida anche l'indice in
  memoria, così una successiva visualizzazione può riscaricare l'immagine.
  Se la rimozione fisica fallisce conserva il record per riprovare.
  Non apre né modifica Hive, Firestore, quantità, offerte o file dello scanner.
- `artwork_queue.dart` shares pending transfers by URL and prioritizes selected
  Checkout and detail images, then other visible tiles. `artwork_activity.dart`
  coordinates idle work and the private five-second stall log. See the
  [loading and diagnostics guide](../../../docs/rebuild-discovery-loading.md).
- `collection_artwork_cache.dart`: fino a 200 manifest pubblici delle scansioni
  delle carte effettivamente viste, conservati 7 giorni. Evita le GET per carta
  al riavvio quando il manifest salvato è valido; non memorizza errori o prezzi.
  La lettura locale ha un budget di 280 ms, senza bloccare i dati del proprietario.
  Se la rete non risponde, un manifest già salvato rimane utilizzabile anche
  dopo sette giorni; viene aggiornato al prossimo recupero riuscito.
- `collection_preview_cache.dart`: le prime 24 anteprime di ciascuna schermata
  Portfolio/Cardex, nello stesso ordine dell'ultimo caricamento completo, per
  7 giorni. I due elenchi sono separati; scroll e ricostruzioni dei widget non
  modificano ordine o contenuto della cache. Lo schema v2 ignora la precedente
  cache di recenza, che poteva contenere carte di pagine successive. Conserva solo l'ultimo
  account e ripristina solo dopo averne ricevuto lo stesso UID dalla sessione.
  Non salva quantità, prezzi, attributi di vendita, ID delle copie o credenziali.
  Le anteprime sono marcate `fromCache`, restano in caricamento e non costituiscono
  prova di possesso o un target per lo switch. Se la sincronizzazione fallisce,
  restano consultabili anche oltre sette giorni con avviso e pulsante Riprova;
  il limite di 24 anteprime e la disponibilità delle immagini già scaricate
  continuano ad applicarsi. Le richieste autorevoli partono in parallelo; il
  loro risultato completo sostituisce la cache anche quando è vuoto.
  Cardex mantiene l'anteprima durante la riconciliazione Held; Portfolio può già
  usare i listing completi. Vengono salvati soltanto i metadati del prefisso già
  ricevuto: le immagini mantengono il caricamento lazy delle sole carte visibili.
  I cambi Listing/Collection o i
  salvataggi dello scanner invalidano l'anteprima prima di ricaricare.
  Le scritture sono aggregate e serializzate, senza attendere il disco nella UI.
- `marketplace_search_cache.dart`: cache solo in memoria per 30 secondi,
  massimo 16 pagine riuscite e due cataloghi artista preparati. Le chiavi delle
  pagine comprendono testo, lingua, tipo di articolo, offset e limite. Una
  ricerca ripetuta fresca ricompare subito; invio e Riprova aggiornano la pagina.
  Non conserva gli errori e si perde quando l'app viene chiusa.

I DAO sotto `provider/cache/` gestiscono directory e file. Le cache su disco risiedono nella
cartella privata di supporto dell'app, sotto `rebuild-cache/metadata/` e
`rebuild-cache/images/`, e sopravvivono ai normali riavvii. Cancellare i dati
dell'app o disinstallarla elimina anche la cache. La cache è una copia di
presentazione: l'API resta la fonte per gli aggiornamenti.

L'entry point Rebuild carica automaticamente la discovery all'apertura:
i contenuti salvati sono ripristinati prima delle richieste di aggiornamento.
Una copia completa recente evita le GET dei metadati; al primo avvio serve
la rete. Le immagini restano lazy, con massimo due download contemporanei.
`autoLoadDiscovery: false` rimane disponibile per i test diagnostici, ma
non è usato dall'entry point dell'app.
