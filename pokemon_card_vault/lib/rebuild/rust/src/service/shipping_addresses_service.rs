use crate::provider::account_addresses_provider::AccountAddressesProvider;
use crate::ShippingAddress;

pub(crate) struct ShippingAddressesService {
    provider: AccountAddressesProvider,
}

impl ShippingAddressesService {
    pub(crate) fn new(provider: AccountAddressesProvider) -> Self {
        Self { provider }
    }

    pub(crate) async fn read_for_screen(
        &self,
        uid: &str,
        token: &str,
    ) -> Result<Vec<ShippingAddress>, &'static str> {
        // La schermata mostra gli indirizzi completi. Un futuro uso dei soli
        // metadati passerebbe false al provider.
        let mut items = self.provider.read(uid, token, true).await?;
        for address in &mut items {
            address.country_code = address.country_code.trim().to_uppercase();
        }
        Ok(items)
    }
}
