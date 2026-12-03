use std::env;
use std::process::ExitCode;
use std::time::Duration;

use pokoin_addresses_prototype::ShippingAddressesController;
use reqwest::Client;
use serde::{Deserialize, Serialize};

const SIGN_IN_URL: &str = "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword";

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SignInRequest<'a> {
    email: &'a str,
    password: &'a str,
    return_secure_token: bool,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct FirebaseSession {
    local_id: String,
    id_token: String,
}

#[tokio::main(flavor = "current_thread")]
async fn main() -> ExitCode {
    match verify_live_address().await {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("::error::{message}");
            ExitCode::FAILURE
        }
    }
}

async fn verify_live_address() -> Result<(), &'static str> {
    let email = env::var("POKOIN_ADDRESSES_TEST_EMAIL").unwrap_or_default();
    let password = env::var("POKOIN_ADDRESSES_TEST_PASSWORD").unwrap_or_default();
    if email.is_empty() || password.is_empty() {
        return Err("Set both POKOIN_ADDRESSES_TEST_EMAIL and POKOIN_ADDRESSES_TEST_PASSWORD for a dedicated Pokoin test account.");
    }

    let api_key = env::var("POKOIN_FIREBASE_WEB_API_KEY").unwrap_or_default();
    if api_key.is_empty() {
        return Err("The Firebase web API key is missing from the app configuration.");
    }

    let client = Client::builder()
        .redirect(reqwest::redirect::Policy::none())
        .timeout(Duration::from_secs(20))
        .build()
        .map_err(|_| "Could not initialize the HTTP client.")?;
    let session: FirebaseSession = client
        .post(SIGN_IN_URL)
        .query(&[("key", api_key)])
        .json(&SignInRequest {
            email: &email,
            password: &password,
            return_secure_token: true,
        })
        .send()
        .await
        .map_err(|_| "Could not reach Firebase sign-in.")?
        .error_for_status()
        .map_err(|_| "Firebase rejected the test account sign-in.")?
        .json()
        .await
        .map_err(|_| "Firebase sign-in returned an invalid session.")?;

    let controller = ShippingAddressesController::new(client);
    let mut result = None;
    controller
        .load(&session.local_id, &session.id_token, |state| {
            if !state.loading {
                result = Some(state);
            }
            true
        })
        .await;

    let state = result.ok_or("The Rust controller emitted no final state.")?;
    if state.error.is_some() {
        return Err("The Rust controller could not read or decode the live address response.");
    }
    if state.items.is_empty() {
        return Err("Live address read succeeded, but the test account needs a fictitious shipping address.");
    }
    if !state.items.iter().any(|address| {
        !address.id.trim().is_empty()
            && !address.address_line1.trim().is_empty()
            && !address.city.trim().is_empty()
            && !address.country_code.trim().is_empty()
    }) {
        return Err("The live response did not contain a complete test address.");
    }

    Ok(())
}
