# Zmiany 3P względem RustDeska 1.5.5

3P Pomoc zdalna to zmodyfikowana wersja programu RustDesk (tag `1.5.5`, commit `c8fcee54f`), licencja
AGPL-3.0. Zmiany wprowadziła 3P-erspective Sp. z o.o., pierwsze 20.12.2026. Każda zmiana jest w osobnym
commicie z przedrostkiem `3P:` na gałęzi `main`; ten plik je opisuje (art. 5 lit. a licencji).

Kontrola statyczna wszystkich punktów poniżej: `bash 3p/sprawdz.sh` (uruchamiana też w CI przed budowaniem).

## 1. Nazwa i znak

| Co | Wartość | Gdzie |
|---|---|---|
| Nazwa pokazywana człowiekowi | `3P Pomoc zdalna` | `src/custom_3p.rs` (`DISPLAY_NAME`), `flutter/lib/consts.dart` (`k3pDisplayName`) |
| Nazwa techniczna (bez spacji) | `3P-Pomoc-zdalna` | `src/custom_3p.rs` (`APP_NAME`), łatka `hbb_common`, `flutter/windows/CMakeLists.txt` (`BINARY_NAME`) |
| Ikony | monogram 3P, czerwień pieczęci `#A92D1C` | źródło `3p/branding/logo-zrodlo.svg`, generator `3p/branding/generuj.sh` |

Nazwa techniczna nie ma spacji, bo upstream wstawia ją bez cudzysłowów do poleceń `taskkill`, `reg` i `sc`
(instalacja i odinstalowanie). Trafia do: pliku exe, katalogu instalacji, nazwy usługi Windows, katalogu
konfiguracji, kluczy rejestru. Nazwę czytelną dostają: tytuły okien (`main_get_app_name_sync`,
`get_rustdesk_app_name`), dymek w zasobniku (`src/tray.rs`), wszystkie teksty interfejsu (podmiana słowa
„RustDesk” w `src/lang.rs`), pasek okna (`tabbar_widget.dart`), zasoby wersji pliku (`Runner.rc`,
`Cargo.toml`, `libs/portable/Cargo.toml`).

Świadomie zostało:

- `librustdesk.dll` i katalog roboczy pakera — pliki wewnętrzne w katalogu programu, niewidoczne w oknach
  ani w nazwie pobieranego pliku; zmiana nazwy biblioteki dotyka kilkudziesięciu miejsc upstream.
- Słowo „RustDesk” w „O programie” i w polu praw autorskich pliku (Purslane Tech Pte. Ltd.) — licencja
  wymaga zachowania informacji o autorach i o tym, że to wersja zmodyfikowana.
- Teksty i ekrany innych systemów (Android, iOS, macOS, Linux, web) — nie budujemy ich.

## 2. Serwer 3P wbudowany na stałe

`src/custom_3p.rs` wpisuje przy starcie każdego procesu (przez `load_custom_client()`), jako
`OVERWRITE_SETTINGS`: `custom-rendezvous-server` i `relay-server` = `51.178.25.240`, `key` = klucz publiczny
serwera 3P `YWEZoR87vhsncGU1RAdmcRimeBjeNzISCrw7ho4Vv48=`, `api-server` = `http://51.178.25.240:21114`.
Opcji z `OVERWRITE_SETTINGS` nie da się zapisać ani z interfejsu, ani z wiersza poleceń
(`Config::set_option` je odrzuca).

Adres `api-server` to zwykłe HTTP, tak jak w upstream dla własnego serwera bez wersji Pro. Na porcie 21114
naszego serwera nic nie działa (serwer OSS nie ma API), więc program niczego tam nie wysyła skutecznie. Gdyby
kiedyś stanęło tam API, trzeba je wystawić po HTTPS i zmienić ten adres — inaczej dane urządzenia szłyby
bez szyfrowania.

Zamknięte drogi podmiany serwera:

| Droga w upstream | Stan u nas |
|---|---|
| Ustawienia → Sieć → serwer ID/relay | panel ukryty (`hide-server-settings`, `hide-network-settings`, `hide-proxy-settings`, `hide-websocket-settings`), a zapis i tak odrzucany |
| Plik `custom.txt` obok programu | nieczytany (`load_custom_client` w `src/common.rs`) |
| Nazwa pliku exe z `host=…,key=…` | wyłączona (`get_license_from_exe_name` w `src/platform/windows.rs` zwraca błąd) |
| `--config <ciąg>` z wiersza poleceń | ustawia opcje przez `set_option`, czyli odrzucane |
| Odnośnik `…://config/…` | wymaga `allow-deep-link-server-settings`, którego nie ustawiamy |
| Zmiana ustawień przez drugą stronę połączenia | `allow-remote-config-modification` = `N` |
| Serwer zapasowy wkompilowany w `hbb_common` (`rs-ny.rustdesk.com`) | łatka `3p/patches/hbb_common.patch` podmienia go na serwer i klucz 3P |

### Z czym program się łączy

Zasada (agents-manager, 20.12.2026): nic poza serwerem 3P. Przegląd adresów wkompilowanych w kod:

| Adres w kodzie | Kiedy używany | U nas |
|---|---|---|
| `51.178.25.240` (21115–21117) | rejestracja, zestawienie i przekazywanie sesji | jedyny serwer |
| adres IP konsultanta | połączenie bezpośrednie po przebiciu NAT (UDP/TCP) — to druga strona sesji, nie strona trzecia | bez zmian |
| serwery STUN WebRTC (Cloudflare, Google, Antisip, Nextcloud) | upstream pyta je w trzech miejscach: transport WebRTC po stronie łączącej się, odpowiedź na ofertę WebRTC po stronie sterowanej (bez sprawdzania opcji), sonda publicznego IPv6 przy starcie usługi i przy połączeniach | **wyłączone we wszystkich trzech**: `enable-webrtc` = `N` (wymuszone), stała `NO_THIRD_PARTY_STUN` w `src/custom_3p.rs` blokuje odpowiedź na ofertę (`src/rendezvous_mediator.rs`) i sondę (`test_ipv6` w `src/common.rs`); publiczny IPv6 bierzemy tylko z lokalnego testu |
| `api.rustdesk.com/version/latest` | sprawdzanie aktualizacji | nieużywane (aktualizacje wyłączone) |
| `admin.rustdesk.com` | serwer API, gdy nie ma własnego serwera | nieużywane (`api-server` wymuszony) |
| `<IP>.nip.io` (zapytanie DNS) | tylko gdy komputer klienta ma wyłącznie IPv6 (NAT64): tak upstream zamienia adres IPv4 serwera na IPv6 | **zostaje** — bez tego klient w sieci tylko-IPv6 nie połączy się wcale; do decyzji |
| `rustdesk.com:80` | wyłącznie w teście jednostkowym `test_nat64`, nie w programie | nie dotyczy |

Wcześniejsza wersja tego dokumentu podawała, że program sprawdza IPv6 połączeniem do `rustdesk.com:80` — to
był błąd odczytu: ten kod jest tylko w module testów.

## 3. Połączenie tylko po „Akceptuj”

- `approve-mode` = `click` (wymuszone): serwer w programie odrzuca logowanie hasłem
  (`src/server/connection.rs`), więc hasło jednorazowe i stałe nie dają dostępu.
- `disable-change-permanent-password` = `Y`, brak hasła wstępnego (`password`/`salt` usuwane z ustawień twardych),
  panel „Zabezpieczenia” ukryty.
- `conn-type` = `incoming`: program tylko przyjmuje połączenia; interfejs pokazuje sam numer ID.
- Wyłączone: `direct-server` (dostęp po adresie IP), `enable-lan-discovery`, `allow-websocket`, `enable-webrtc`,
  `enable-privacy-mode` (konsultant nie może zasłonić ekranu klientowi), `enable-terminal` (terminal zdalny
  sprawdzał hasło Windows jeszcze przed „Akceptuj”, więc dawał miejsce do zgadywania haseł),
  `allow-logon-screen-password` = `N`. `access-mode` = `custom` (wymuszone), bo `full` włączałoby wszystkie
  uprawnienia z pominięciem opcji `enable-*`.
- Okno połączenia z przyciskiem „Rozłącz” jest zawsze widoczne (ukrycie wymaga trybu hasła, którego nie ma).
- Usługa Windows powstaje tylko wtedy, gdy klient sam uruchomi instalację; wersja przenośna jej nie zakłada.

Test jednostkowy `custom_3p::tests::serwer_3p_i_tryb_akceptuj_sa_wymuszone` sprawdza serwer, klucz, tryb
i odporność na `set_option`; CI uruchamia go przy każdym budowaniu.

## 4. Aktualizacje i odnośniki

- Sprawdzanie aktualizacji u autorów RustDeska wyłączone (`enable-check-update`, `allow-auto-update` = `N`;
  upstream i tak pomija je dla nazw innych niż „RustDesk”).
- „O programie”: strona `3perspective.com`, polityka prywatności i kod źródłowy pod
  `https://3p-zdalny-pulpit.3perspective.com/` (`/prywatnosc/`, `/kod/`), informacja o AGPL-3.0.
- Instalator: odnośnik do naszej strony prywatności; poprawiony polski tekst `agreement_tip`.
- „Obsługiwane przez RustDesk” na ekranie głównym ukryte (`hide-powered-by-me`); informacja o pochodzeniu
  jest w „O programie”.

## 5. Submoduł `libs/hbb_common`

Submoduł wskazuje niezmieniony commit upstream (`4aa4ed2`). Nasze trzy linie zmian są w repo jako
`3p/patches/hbb_common.patch` i CI nakłada je przed budowaniem (`git -C libs/hbb_common apply …`). Dzięki temu
zmiany są publiczne razem z resztą kodu, bez osobnego forka. Lokalnie: to samo polecenie; odświeżenie łatki
po zmianie: `git -C libs/hbb_common diff > 3p/patches/hbb_common.patch`.

## 6. Budowanie

- `.github/workflows/3p-windows.yml` — jedyny workflow budujący: Windows x64, ręcznie (`workflow_dispatch`)
  albo po tagu `3p-v*`. Wynik: `3P-Pomoc-zdalna-x64.exe` (przenośna) i `3P-Pomoc-zdalna-x64-install.exe`
  (ten sam program; nazwa zakończona na `install.exe` otwiera od razu instalację) + `SHA256SUMS.txt`.
- Usunięte workflow upstream (`ci`, `flutter-ci`, `flutter-nightly`, `flutter-tag`, `flutter-build`, `fdroid`,
  `playground`, `clear-cache`, `pr-evidence-check`, `update-webpki-roots`, `third-party-RustDeskTempTopMostWindow`):
  na lustrze uruchamiałyby się same (cron co noc, każdy tag) i budowały wszystkie systemy.
  Został `bridge.yml` (generuje most Flutter–Rust, potrzebny do budowania).
- Względem zadania `build-for-windows-flutter` upstream pominięte: arm64, podpis kodu, MSI i szablony,
  sterownik wirtualnego ekranu (usbmmidd), sterownik drukarki zdalnej, okno trybu prywatności.

## 7. Aktualizacja do nowszego RustDeska

1. `git fetch upstream --tags && git merge <nowy-tag>` (konflikty: głównie usunięte workflow i pliki z pkt 1).
2. `git submodule update --init` i `git -C libs/hbb_common apply ../../3p/patches/hbb_common.patch`
   (gdy się nie nakłada — poprawić trzy linie ręcznie i odświeżyć łatkę).
3. Porównać `3p-windows.yml` z nowym `flutter-build.yml` upstream (wersje Fluttera, vcpkg, sumy kontrolne).
4. `bash 3p/sprawdz.sh`, potem budowanie i testy z `docs/TESTY-3P.md`.
