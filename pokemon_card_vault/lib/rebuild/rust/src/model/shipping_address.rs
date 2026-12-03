use serde::Deserialize;

#[derive(Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct ShippingAddress {
    pub id: String,
    pub label: String,
    pub full_name: String,
    pub address_line1: String,
    pub address_line2: String,
    pub postal_code: String,
    pub city: String,
    pub country_code: String,
    pub phone_number: String,
    pub is_default: bool,
}

// Tutto quello che serve alla schermata in un singolo aggiornamento.
pub struct AddressesState {
    pub items: Vec<ShippingAddress>,
    pub loading: bool,
    pub error: Option<String>,
}
