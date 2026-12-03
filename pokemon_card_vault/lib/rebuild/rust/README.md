# Prototipo Rust: lettura degli indirizzi

Esempio temporaneo, scollegato da Rebuild. Mostra una sola operazione: la
lettura degli indirizzi con la API Pokoin esistente. Modifica, salvataggio,
rimozione e schermata Flutter attuale restano al loro posto.

| File | Cosa fa |
|---|---|
| `src/model/shipping_address.rs` | Rappresenta un indirizzo e uno stato della schermata. Serde converte le chiavi JSON da camelCase ai campi Rust. |
| `src/provider/account_addresses_provider.rs` | Esegue la GET con bearer Firebase e valida lo stato HTTP e l'eventuale UID nella risposta. |
| `src/service/shipping_addresses_service.rs` | Chiede gli indirizzi completi per la schermata e normalizza il codice Paese. |
| `src/controller/shipping_addresses_controller.rs` | Emette prima lo stato di caricamento, poi gli indirizzi o un errore. |
| `bridge/addresses_api.rs.example` | Mostra dove passare gli stati a `StreamSink`; è un esempio, escluso dalla compilazione. |
| `dart/shipping_addresses_adapter.dart` | Ascolta uno stream, conserva l'ultimo stato e chiama `notifyListeners()`. Riutilizza il modello Dart di Rebuild. |

`API JSON → Provider Rust → Service Rust → Controller Rust → Stream → adattatore Dart → UI`

Il provider legge il JSON direttamente in tipi Rust. Il controller restituisce il
`Vec` attraverso ogni evento, senza esporre riferimenti alla memoria Rust. In
Flutter, l'adattatore può mantenere il `ListenableBuilder` già usato dalla
schermata. Lo stream del prototipo dura una singola lettura e non è una
sottoscrizione permanente del server.

Per collegarlo davvero, prima genera i binding con
[flutter_rust_bridge](https://cjycode.com/flutter_rust_bridge/guides/types/translatable/stream)
e configura i tipi esposti dal modulo di bridge. La funzione generata
`loadAddresses(uid: ..., token: ...)` espone gli eventi Rust come uno stream
Dart. Nel callback passato a `ShippingAddressesAdapter`, mappa ogni evento
generato su `AddressesSnapshot` e ogni indirizzo su un
`ShippingAddress` Dart. Non serve codificare di nuovo in JSON per quel passaggio.

L'app continua a ottenere il token dall'SDK Firebase. Passa solo il token
dell'utente corrente e chiama `setUser` al cambio account o al logout.
L'adattatore svuota lo stato e ignora gli aggiornamenti di una sessione
precedente. Annullare la sottoscrizione Dart ferma gli aggiornamenti UI;
non garantisce l'annullamento della richiesta HTTP in Rust.

Il crate Rust standalone si può controllare con `cargo check` da questa
cartella. I binding non sono inclusi e nessuna schermata importa il
prototipo. Non è previsto un nuovo APK per questo esempio.
