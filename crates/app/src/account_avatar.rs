//! Account avatar storage and fetching: fetches a Google profile photo (or Gravatar fallback)
//! or loads a user-chosen local image file, normalized to a 96 px square PNG data URI stored in
//! `account.settings["avatar"]`.

use std::fs;
use std::path::Path;
use std::time::Duration;

use base64::Engine;
use hyperbox_core::contract::model::Account;
use reqwest::{Client, StatusCode};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use url::Url;

const MAX_FILE_BYTES: u64 = 10 * 1024 * 1024;
const MAX_REMOTE_BYTES: usize = 2 * 1024 * 1024;
const GOOGLE_USERINFO_URL: &str = "https://www.googleapis.com/oauth2/v2/userinfo";
const GRAVATAR_BASE_URL: &str = "https://gravatar.com/avatar";

/// The account's saved avatar data URI, or empty when none is set.
pub fn avatar_url(account: &Account) -> String {
    account.settings["avatar"]
        .as_str()
        .filter(|s| s.starts_with("data:image/png;base64,"))
        .unwrap_or_default()
        .to_string()
}

/// Returns `settings` with `avatar` set to `data_uri`, or removed when `None`.
pub fn with_avatar(settings: &Value, data_uri: Option<&str>) -> Value {
    let mut settings = settings.clone();
    if !settings.is_object() {
        settings = json!({});
    }
    if let Some(map) = settings.as_object_mut() {
        match data_uri {
            Some(uri) if !uri.is_empty() => {
                map.insert("avatar".into(), Value::String(uri.to_owned()));
            }
            _ => {
                map.remove("avatar");
            }
        }
    }
    settings
}

/// Decodes and normalizes image bytes to a 96 px square PNG data URI.
pub fn encode_image(bytes: &[u8]) -> Option<String> {
    let png = hyperbox_avatars::account_thumbnail(bytes)?;
    let encoded = base64::engine::general_purpose::STANDARD.encode(png);
    Some(format!("data:image/png;base64,{encoded}"))
}

/// Loads a local image file and normalizes it to a PNG data URI.
pub fn load_from_file(path: &Path) -> Result<String, String> {
    let meta = fs::metadata(path).map_err(|_| "Could not read the selected image.".to_string())?;
    if meta.len() == 0 || meta.len() > MAX_FILE_BYTES {
        return Err("Choose an image smaller than 10 MB.".into());
    }
    let bytes = fs::read(path).map_err(|_| "Could not read the selected image.".to_string())?;
    encode_image(&bytes)
        .ok_or_else(|| "Unsupported image format. Choose a PNG, JPEG, WebP or GIF file.".into())
}

fn http_client() -> Result<Client, String> {
    Client::builder()
        .timeout(Duration::from_secs(8))
        .redirect(reqwest::redirect::Policy::none())
        .build()
        .map_err(|_| "Could not start the network client.".to_string())
}

fn valid_google_picture_url(raw: &str) -> Option<Url> {
    let url = Url::parse(raw).ok()?;
    if url.scheme() != "https" {
        return None;
    }
    let host = url.host_str()?.to_ascii_lowercase();
    let allowed = host == "googleusercontent.com"
        || host.ends_with(".googleusercontent.com")
        || host == "google.com"
        || host.ends_with(".google.com");
    allowed.then_some(url)
}

async fn download_bounded(client: &Client, url: Url) -> Result<Option<Vec<u8>>, String> {
    let mut response = client
        .get(url)
        .send()
        .await
        .map_err(|_| "Could not download the avatar image.".to_string())?;
    match response.status() {
        StatusCode::OK => {}
        StatusCode::NOT_FOUND => return Ok(None),
        _ => return Ok(None),
    }
    if response
        .content_length()
        .is_some_and(|n| n > MAX_REMOTE_BYTES as u64)
    {
        return Ok(None);
    }
    let mut body = Vec::new();
    while let Some(chunk) = response
        .chunk()
        .await
        .map_err(|_| "Could not read the avatar image.".to_string())?
    {
        if chunk.len() > MAX_REMOTE_BYTES - body.len() {
            return Ok(None);
        }
        body.extend_from_slice(&chunk);
    }
    Ok(Some(body))
}

async fn fetch_google_userinfo_picture(
    client: &Client,
    access_token: &str,
) -> Result<Option<String>, String> {
    let response = client
        .get(GOOGLE_USERINFO_URL)
        .bearer_auth(access_token)
        .send()
        .await
        .map_err(|_| "Could not reach Google to fetch the account avatar.".to_string())?;
    if response.status() != StatusCode::OK {
        return Ok(None);
    }
    let body = response
        .bytes()
        .await
        .map_err(|_| "Could not read Google account profile.".to_string())?;
    let json: Value = serde_json::from_slice(&body).unwrap_or(Value::Null);
    let Some(picture) = json["picture"].as_str() else {
        return Ok(None);
    };
    let Some(url) = valid_google_picture_url(picture) else {
        return Ok(None);
    };
    let Some(bytes) = download_bounded(client, url).await? else {
        return Ok(None);
    };
    Ok(encode_image(&bytes))
}

async fn fetch_gravatar_avatar(client: &Client, address: &str) -> Result<Option<String>, String> {
    let normalized = address.trim().to_lowercase();
    if normalized.is_empty() || !normalized.contains('@') {
        return Ok(None);
    }
    let digest = format!("{:x}", Sha256::digest(normalized.as_bytes()));
    let Ok(url) = Url::parse(&format!("{GRAVATAR_BASE_URL}/{digest}?s=192&r=g&d=404")) else {
        return Ok(None);
    };
    let Some(bytes) = download_bounded(client, url).await? else {
        return Ok(None);
    };
    Ok(encode_image(&bytes))
}

/// Fetches an account avatar from Google (when an OAuth access token is available) and falls back
/// to Gravatar for the account's email address.
pub async fn fetch_remote_avatar(
    address: &str,
    google_access_token: Option<&str>,
) -> Result<Option<String>, String> {
    let client = http_client()?;
    if let Some(token) = google_access_token {
        if let Ok(Some(uri)) = fetch_google_userinfo_picture(&client, token).await {
            return Ok(Some(uri));
        }
    }
    fetch_gravatar_avatar(&client, address).await
}

#[cfg(test)]
mod tests {
    use super::*;

    // Minimal valid 1x1 red PNG (67 bytes).
    const SAMPLE_PNG: &[u8] = &[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44,
        0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x02, 0x00, 0x00, 0x00, 0x90,
        0x77, 0x53, 0xDE, 0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8,
        0xCF, 0xC0, 0x00, 0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0, 0x00, 0x00, 0x00,
        0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ];

    #[test]
    fn with_avatar_sets_and_removes_while_keeping_other_settings() {
        let base = json!({ "icon": { "name": "house", "path": "M0 0" } });
        let updated = with_avatar(&base, Some("data:image/png;base64,abc"));
        assert_eq!(updated["avatar"], "data:image/png;base64,abc");
        assert_eq!(updated["icon"]["name"], "house");

        let cleared = with_avatar(&updated, None);
        assert!(cleared.get("avatar").is_none());
        assert_eq!(cleared["icon"]["name"], "house");
    }

    #[test]
    fn valid_google_picture_url_checks_scheme_and_host() {
        assert!(
            valid_google_picture_url("https://lh3.googleusercontent.com/a/example=s96-c").is_some()
        );
        assert!(valid_google_picture_url("http://lh3.googleusercontent.com/a/example").is_none());
        assert!(valid_google_picture_url("https://evil.example.com/a.png").is_none());
    }

    #[test]
    fn encode_image_rejects_invalid_bytes() {
        assert!(encode_image(b"not an image").is_none());
        assert!(encode_image(b"").is_none());
    }

    #[test]
    fn load_from_file_rejects_missing_file() {
        let err = load_from_file(Path::new("/nonexistent/hyperbox-avatar-test.png")).unwrap_err();
        assert!(!err.is_empty());
    }

    #[test]
    fn encode_image_accepts_valid_png_and_outputs_data_uri() {
        let uri = encode_image(SAMPLE_PNG).expect("valid PNG should encode");
        assert!(uri.starts_with("data:image/png;base64,"));
    }

    #[test]
    fn load_from_file_reads_valid_png_file() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("avatar.png");
        fs::write(&file, SAMPLE_PNG).unwrap();
        let uri = load_from_file(&file).expect("valid PNG file should load");
        assert!(uri.starts_with("data:image/png;base64,"));
    }
}
