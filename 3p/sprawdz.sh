#!/usr/bin/env bash
# Statyczna kontrola zmian 3P przed budowaniem (CI i lokalnie): bash 3p/sprawdz.sh
# Sprawdza: łatkę hbb_common, serwer i klucz, tryb „Akceptuj”, nazwy w zasobach Windows.
set -uo pipefail
cd "$(dirname "$0")/.."

SERVER="51.178.25.240"
KEY="YWEZoR87vhsncGU1RAdmcRimeBjeNzISCrw7ho4Vv48="
bledy=0

ok()   { echo "OK    $1"; }
blad() { echo "BŁĄD  $1"; bledy=$((bledy + 1)); }
ma()   { if grep -qF -- "$2" "$1"; then ok "$3"; else blad "$3 ($1: brak „$2”)"; fi; }
niema(){ if grep -qF -- "$2" "$1"; then blad "$3 ($1: jest „$2”)"; else ok "$3"; fi; }

# 1. hbb_common z łatką 3P
H=libs/hbb_common/src/config.rs
ma "$H" 'RwLock::new("3P-Pomoc-zdalna".to_owned())' "hbb_common: domyślna nazwa aplikacji"
ma "$H" "RENDEZVOUS_SERVERS: &[&str] = &[\"$SERVER\"]" "hbb_common: serwer zapasowy = serwer 3P"
ma "$H" "RS_PUB_KEY: &str = \"$KEY\"" "hbb_common: klucz zapasowy = klucz 3P"
niema "$H" 'rs-ny.rustdesk.com' "hbb_common: brak publicznego serwera RustDesk"

# 2. wbudowana konfiguracja
C=src/custom_3p.rs
ma "$C" "pub const SERVER: &str = \"$SERVER\";" "custom_3p: serwer"
ma "$C" "pub const SERVER_KEY: &str = \"$KEY\";" "custom_3p: klucz"
ma "$C" '("approve-mode", "click")' "custom_3p: połączenie tylko po Akceptuj"
ma "$C" '("conn-type", "incoming")' "custom_3p: tylko połączenia przychodzące"
ma "$C" '("hide-server-settings", "Y")' "custom_3p: ustawienia serwera ukryte"
ma "$C" '("disable-change-permanent-password", "Y")' "custom_3p: bez hasła stałego"
ma "$C" '("enable-webrtc", "N")' "custom_3p: bez WebRTC (obce serwery STUN)"
ma "$C" 'pub const NO_THIRD_PARTY_STUN: bool = true;' "custom_3p: zakaz obcych serwerów STUN"
ma src/common.rs 'if crate::custom_3p::NO_THIRD_PARTY_STUN {' "common.rs: bez sondy STUN dla IPv6"
ma src/rendezvous_mediator.rs 'let webrtc_viable = !crate::custom_3p::NO_THIRD_PARTY_STUN' "rendezvous_mediator.rs: bez odpowiedzi na ofertę WebRTC"
ma "$C" '("enable-terminal", "N")' "custom_3p: bez terminala (hasło Windows przed Akceptuj)"
ma "$C" '("access-mode", "custom")' "custom_3p: access-mode nie przywraca wyłączonych uprawnień"
ma docs/ZMIANY-3P.md "$KEY" "ZMIANY-3P.md: klucz serwera"
ma src/common.rs 'crate::custom_3p::apply();' "common.rs: konfiguracja 3P zamiast custom.txt"
niema src/common.rs 'path.join("custom.txt")' "common.rs: custom.txt nie jest czytany"
ma src/platform/windows.rs 'custom server from exe name is disabled' "windows.rs: nazwa exe nie zmienia serwera"

# 3. adresy w Dart zgodne z Rustem
for nazwa in SOURCE_URL WEBSITE_URL; do
  url=$(grep -oP "pub const $nazwa: &str = \"\K[^\"]+" "$C")
  ma flutter/lib/consts.dart "'$url'" "consts.dart: $nazwa = $url"
done

# 4. nazwy widoczne w Windows
R=flutter/windows/runner/Runner.rc
niema "$R" 'RustDesk' "Runner.rc: bez „RustDesk”"
niema "$R" '"rustdesk' "Runner.rc: bez „rustdesk” w nazwach"
ma "$R" 'VALUE "ProductName", "3P Pomoc zdalna"' "Runner.rc: nazwa produktu"
ma flutter/windows/CMakeLists.txt 'set(BINARY_NAME "3P-Pomoc-zdalna")' "CMake: nazwa pliku exe"
niema flutter/windows/runner/main.cpp 'L"RustDesk"' "main.cpp: tytuł okna"
niema flutter/lib/desktop/widgets/tabbar_widget.dart '"RustDesk"' "pasek okna: nazwa"
for f in Cargo.toml libs/portable/Cargo.toml; do
  ma "$f" 'ProductName = "3P Pomoc zdalna"' "$f: nazwa produktu"
  niema "$f" 'FileDescription = "RustDesk' "$f: opis pliku"
done

# 5. licencja: „O programie” ma link do kodu i informację o AGPL
ma flutter/lib/desktop/pages/desktop_setting_page.dart 'k3pSourceUrl' "O programie: link do kodu źródłowego"
ma flutter/lib/desktop/pages/desktop_setting_page.dart 'AGPL-3.0' "O programie: licencja AGPL"
test -f LICENCE && ok "plik LICENCE na miejscu" || blad "brak pliku LICENCE"

echo
if [ "$bledy" -gt 0 ]; then echo "Błędów: $bledy"; exit 1; fi
echo "Wszystko się zgadza."
