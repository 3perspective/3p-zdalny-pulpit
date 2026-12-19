//! 3P Pomoc zdalna — stała konfiguracja wersji 3Perspective (zmiana 3P względem RustDeska,
//! opis: docs/ZMIANY-3P.md).
//!
//! Upstream wczytuje konfigurację „custom client” z podpisanego pliku `custom.txt`. Tutaj
//! konfiguracja jest wkompilowana: serwer 3P z kluczem, połączenie wyłącznie po kliknięciu
//! „Akceptuj”, tylko połączenia przychodzące. Plik `custom.txt` i nazwa pliku exe nie mają
//! na nią wpływu, a ustawień sieci nie da się zmienić z interfejsu ani z wiersza poleceń.

use hbb_common::config;

/// Nazwa techniczna (bez spacji): katalog konfiguracji, nazwa usługi, plik exe, klucze rejestru.
pub const APP_NAME: &str = "3P-Pomoc-zdalna";
/// Nazwa pokazywana człowiekowi: okna, zasobnik, teksty interfejsu.
pub const DISPLAY_NAME: &str = "3P Pomoc zdalna";
/// Serwer 3P (hbbs 21115–21116, hbbr 21117).
pub const SERVER: &str = "51.178.25.240";
/// Klucz publiczny serwera 3P.
pub const SERVER_KEY: &str = "YWEZoR87vhsncGU1RAdmcRimeBjeNzISCrw7ho4Vv48=";
/// Strona z kodem źródłowym tej wersji (wymóg AGPL-3.0), pokazywana w „O programie”.
pub const SOURCE_URL: &str = "https://3p-zdalny-pulpit.3perspective.com/kod/";
/// Strona 3Perspective.
pub const WEBSITE_URL: &str = "https://3perspective.com";

/// Opcje, których użytkownik nie może zmienić (OVERWRITE_SETTINGS).
const OVERWRITE: &[(&str, &str)] = &[
    ("custom-rendezvous-server", SERVER),
    ("relay-server", SERVER),
    ("key", SERVER_KEY),
    // Połączenie tylko po „Akceptuj”; hasła (jednorazowe i stałe) nie dają dostępu.
    ("approve-mode", "click"),
    ("verification-method", "use-temporary-password"),
    ("allow-remote-config-modification", "N"),
    ("direct-server", "N"),
    ("enable-lan-discovery", "N"),
    ("allow-websocket", "N"),
    // Konsultant nie może zasłonić ekranu klientowi.
    ("enable-privacy-mode", "N"),
    ("allow-auto-update", "N"),
    // Terminal zdalny sprawdza hasło Windows jeszcze przed „Akceptuj” — wyłączony.
    ("enable-terminal", "N"),
    // „full” włączałoby z powrotem wszystkie uprawnienia (także terminal i tryb prywatności),
    // bo jest sprawdzane przed opcjami enable-*; „custom” zostawia decyzję poszczególnym opcjom.
    ("access-mode", "custom"),
];

/// Program nie pyta obcych serwerów STUN: ani sondą IPv6 przy starcie (src/common.rs, test_ipv6),
/// ani odpowiadając na ofertę WebRTC (src/rendezvous_mediator.rs).
pub const NO_THIRD_PARTY_STUN: bool = true;

/// Opcje lokalne, których użytkownik nie może zmienić.
const OVERWRITE_LOCAL: &[(&str, &str)] = &[
    ("enable-check-update", "N"),
    // Bez WebRTC: jego domyślne serwery STUN (Cloudflare, Google, Antisip, Nextcloud) to strony trzecie.
    ("enable-webrtc", "N"),
];

/// Ustawienia wbudowane (ukrycie paneli, blokady).
const BUILTIN: &[(&str, &str)] = &[
    ("hide-server-settings", "Y"),
    ("hide-proxy-settings", "Y"),
    ("hide-websocket-settings", "Y"),
    ("hide-network-settings", "Y"),
    ("hide-security-settings", "Y"),
    ("hide-powered-by-me", "Y"),
    ("disable-change-permanent-password", "Y"),
    ("allow-logon-screen-password", "N"),
];

/// Ustawienia twarde: tylko połączenia przychodzące (klient przyjmuje pomoc, nie łączy się sam).
const HARD: &[(&str, &str)] = &[("conn-type", "incoming")];

pub fn apply() {
    *config::APP_NAME.write().unwrap() = APP_NAME.to_owned();
    {
        let mut m = config::OVERWRITE_SETTINGS.write().unwrap();
        for (k, v) in OVERWRITE {
            m.insert(k.to_string(), v.to_string());
        }
        m.insert(
            "api-server".to_owned(),
            format!("http://{}:{}", SERVER, config::RENDEZVOUS_PORT - 2),
        );
    }
    {
        let mut m = config::OVERWRITE_LOCAL_SETTINGS.write().unwrap();
        for (k, v) in OVERWRITE_LOCAL {
            m.insert(k.to_string(), v.to_string());
        }
    }
    {
        let mut m = config::BUILTIN_SETTINGS.write().unwrap();
        for (k, v) in BUILTIN {
            m.insert(k.to_string(), v.to_string());
        }
    }
    {
        let mut m = config::HARD_SETTINGS.write().unwrap();
        for (k, v) in HARD {
            m.insert(k.to_string(), v.to_string());
        }
        // Bez wstępnie ustawionego hasła stałego.
        m.remove("password");
        m.remove("salt");
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use hbb_common::{config::Config, password_security};

    #[test]
    fn serwer_3p_i_tryb_akceptuj_sa_wymuszone() {
        apply();
        assert_eq!(crate::get_app_name(), APP_NAME);
        assert_eq!(Config::get_option("custom-rendezvous-server"), SERVER);
        assert_eq!(Config::get_option("key"), SERVER_KEY);
        assert_eq!(
            Config::get_rendezvous_servers(),
            vec![SERVER.to_owned()]
        );
        assert!(password_security::approve_mode() == password_security::ApproveMode::Click);
        assert!(config::is_incoming_only());

        // Próba zmiany z poziomu aplikacji nic nie daje.
        Config::set_option("custom-rendezvous-server".into(), "rs-ny.rustdesk.com".into());
        Config::set_option("approve-mode".into(), "password".into());
        Config::set_option("key".into(), "x".into());
        assert_eq!(Config::get_option("custom-rendezvous-server"), SERVER);
        assert_eq!(Config::get_option("key"), SERVER_KEY);
        assert!(password_security::approve_mode() == password_security::ApproveMode::Click);
    }
}
