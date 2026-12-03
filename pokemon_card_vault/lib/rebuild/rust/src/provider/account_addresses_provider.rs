use std::time::Duration;

use reqwest::Client;
use serde::Deserialize;

use crate::ShippingAddress;

const ENDPOINT: &str = "https://api.pokoin.com/api/account-addresses";

#[derive(Deserialize)]
struct AddressResponse {
    uid: Option<String>,
    addresses: Vec<ShippingAddress>,
}

pub(crate) struct AccountAddressesProvider {
    client: Client,
}

impl AccountAddressesProvider {
    pub(crate) fn new(client: Client) -> Self {
        Self { client }
    }

    pub(crate) async fn read(
        &self,
        uid: &str,
        token: &str,
        reveal: bool,
    ) -> Result<Vec<ShippingAddress>, &'static str> {
        if uid.is_empty() || token.is_empty() {
            return Err("Sessione non disponibile.");
        }

        // Il token viene usato per questa richiesta. Il server determina
        // l'account dal token; uid serve a controllare la risposta.
        let mut request = self
            .client
            .get(ENDPOINT)
            .header(reqwest::header::ACCEPT, "application/json")
            .bearer_auth(token)
            .timeout(Duration::from_secs(20));

        if reveal {
            request = request.query(&[("reveal", "1")]);
        }

        let response = request
            .send()
            .await
            .map_err(|_| "Impossibile recuperare gli indirizzi.")?;
        if !response.status().is_success() {
            return Err("Richiesta rifiutata dal server.");
        }

        // Serde legge il JSON direttamente nel modello Rust.
        let body: AddressResponse = response.json().await.map_err(|_| "Risposta non valida.")?;
        if body.uid.as_deref().is_some_and(|owner| owner != uid) {
            return Err("Risposta di un altro account.");
        }

        // Il Vec viene restituito per valore e non resta legato a body.
        Ok(body.addresses)
    }
}
