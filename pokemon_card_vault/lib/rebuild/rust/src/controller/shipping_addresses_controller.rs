use reqwest::Client;

use crate::provider::account_addresses_provider::AccountAddressesProvider;
use crate::service::shipping_addresses_service::ShippingAddressesService;
use crate::AddressesState;

pub struct ShippingAddressesController {
    service: ShippingAddressesService,
}

impl ShippingAddressesController {
    pub fn new(client: Client) -> Self {
        Self {
            service: ShippingAddressesService::new(AccountAddressesProvider::new(client)),
        }
    }

    // emit riceve stati per valore. Il bridge lo collegherebbe a sink.add().
    // false indica che il destinatario non accetta più aggiornamenti.
    pub async fn load(
        &self,
        uid: &str,
        token: &str,
        mut emit: impl FnMut(AddressesState) -> bool,
    ) {
        if !emit(AddressesState {
            items: vec![],
            loading: true,
            error: None,
        }) {
            return;
        }

        let (items, error) = match self.service.read_for_screen(uid, token).await {
            Ok(items) => (items, None),
            Err(message) => (vec![], Some(message.to_owned())),
        };

        // Il Vec passa al destinatario. Rust non ne fa una copia qui.
        emit(AddressesState {
            items,
            loading: false,
            error,
        });
    }
}
