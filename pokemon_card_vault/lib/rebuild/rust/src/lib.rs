mod controller {
    pub(crate) mod shipping_addresses_controller;
}
mod model {
    pub(crate) mod shipping_address;
}
mod provider {
    pub(crate) mod account_addresses_provider;
}
mod service {
    pub(crate) mod shipping_addresses_service;
}

pub use controller::shipping_addresses_controller::ShippingAddressesController;
pub use model::shipping_address::{AddressesState, ShippingAddress};
