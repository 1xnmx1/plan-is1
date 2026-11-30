<div align="center">

<img src="docs/quad-logo.svg" alt="logo quad" width="140">

# quad

### Plan zajęć Twojej grupy. Zawsze pod ręką.

[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-Auth%20%2B%202FA-3FCF8E?logo=supabase&logoColor=white)](https://supabase.com)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org)
[![Material 3](https://img.shields.io/badge/Material-3-757575?logo=materialdesign&logoColor=white)](https://m3.material.io)
[![GitHub Actions](https://img.shields.io/badge/GitHub%20Actions-CI%2FCD-2088FF?logo=githubactions&logoColor=white)](.github/workflows)

[![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)](#pobieranie)
[![iOS](https://img.shields.io/badge/iOS-000000?logo=apple&logoColor=white)](#pobieranie)
[![Windows](https://img.shields.io/badge/Windows-0078D4?logo=windows&logoColor=white)](#pobieranie)
[![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)](#pobieranie)
[![Linux](https://img.shields.io/badge/Linux-FCC624?logo=linux&logoColor=black)](#pobieranie)
[![Web](https://img.shields.io/badge/Web-PWA-FF5A1F?logo=googlechrome&logoColor=white)](https://1xnmx1.github.io/quad/)

**quad** pokazuje plan zajęć Twojej grupy na każdym urządzeniu: wie, który jest tydzień semestru, ukrywa zajęcia, których w tym tygodniu nie ma, przypomina o zajęciach i działa bez internetu. Student wpisuje tylko kod kierunku, bez zakładania konta, a opiekun planu wgrywa plik z systemu uczelni i publikuje go jednym kliknięciem.

[Wersja web](https://1xnmx1.github.io/quad/) · [Pobieranie](#pobieranie) · [Dla opiekunów](#dla-opiekunów-planu)


</div>

## Technologie

| Warstwa | Technologia | Do czego |
| --- | --- | --- |
| Aplikacja | [Flutter 3.50](https://flutter.dev) + [Dart 3](https://dart.dev) | jeden kod na Android, iOS, Windows, macOS, Linux i web |
| Interfejs | Material 3 (`material_ui`), czcionki Inter i Unbounded | motyw quad: jasny i ciemny, akcent #FF5A1F |
| Grafika | `flutter_svg`, `qr_flutter` | logo, kody QR do kierunku |
| Dane na urządzeniu | `shared_preferences` | kod kierunku, grupa, zapisany plan, ustawienia (offline) |
| Import planu | `excel` (Dart) | parser eksportu .xlsx z systemu uczelni, także z linii poleceń |
| Powiadomienia | `flutter_local_notifications` + `timezone` | przypomnienia przed zajęciami i o zmianach planu |
| Pliki | `file_picker` | wybór pliku .xlsx |
| Serwer | [Supabase](https://supabase.com) (`supabase_flutter`) | logowanie opiekunów (e-mail i hasło), 2FA (TOTP), funkcje RPC |
| Baza danych | PostgreSQL 16 + Row Level Security | kierunki, wersje planów, uprawnienia, wymóg 2FA (aal2) |
| CI/CD | GitHub Actions, GitHub Pages, GitHub Releases | testy, buildy wszystkich platform, publikacja wersji web |
| Ikony | `flutter_launcher_icons` | ikony aplikacji z pakietu marki |

## Funkcje

- **Kod kierunku zamiast konta.** Wpisujesz raz (np. `IS1-7KQM`), wybierasz grupę (np. `1-3-1`) i aplikacja to pamięta. W ustawieniach: zmień grupę, zmień kierunek, wyloguj z kierunku.
- **Tygodnie semestru.** Zajęcia „T1 - T9” znikają po 9. tygodniu, przy „T1 - T7.5” w 8. tygodniu widać „może się nie odbyć”. Przerwy i dni wolne się nie liczą.
- **Teraz / Następne.** Karta z trwającymi albo najbliższymi zajęciami, linia aktualnej godziny, przerwy między zajęciami.
- **Dzień i tydzień.** Na telefonie zakładki dni, na komputerze siatka całego tygodnia; przewijanie do kolejnych tygodni.
- **Szybki wybór grupy.** Rok → grupa → podgrupa albo specjalność; wyszukiwanie skrótem „131” lub „IO 5-2”. Przypięte grupy znajomych.
- **Offline i aktualizacje.** Plan jest zapisany na urządzeniu; co 3 godziny aplikacja sprawdza nową wersję i mówi, ile zajęć zmieniło się w Twojej grupie.
- **Powiadomienia** 5–60 minut przed zajęciami, z salą.
- **Inne urządzenie** przez link albo kod QR.

## Dla opiekunów planu

1. „Dla opiekunów planu” → „Załóż konto” (e-mail i hasło). Nowe konto zatwierdza administrator.
2. „Nowy kierunek” → dostajesz kod kierunku i kod QR dla studentów.
3. „Wgraj plan (xlsx)” → podgląd grup, ostrzeżenia, start semestru, przerwy, dokładne daty końca zajęć typu „T7.5” → „Opublikuj”.

Weryfikacja dwuetapowa (2FA) jest opcjonalna. Wyłączenie jej wymaga aktualnego kodu, a serwer nie pozwala opublikować planu, zmienić kodu kierunku ani zarządzać opiekunami bez sesji potwierdzonej kodem. Administrator może wymagać 2FA od wszystkich.

## Pobieranie

Gotowe pliki są w [Releases](https://github.com/1xnmx1/quad/releases): Android (`.apk`), Windows (`.zip`), macOS (`.zip`), Linux (`.tar.gz`). iPhone: [wersja web](https://1xnmx1.github.io/quad/) → „Udostępnij” → „Do ekranu początkowego”.

## Dla programistów

```
lib/
  core/        model planu, tygodnie semestru, parser xlsx (czysty Dart)
  data/        zapis na urządzeniu, Supabase, stan aplikacji
  services/    powiadomienia
  ui/          ekrany: kod, wybór grupy, plan, ustawienia, panel opiekuna
  brand/       kolory i motyw quad
supabase/      migracja bazy i scenariusz testu uprawnień
tool/          konwerter xlsx → JSON z linii poleceń
```

```bash
flutter pub get
flutter run -d chrome                     # albo windows / macos / linux / android
flutter test                              # z prawdziwym planem: QUAD_XLSX=plan.xlsx flutter test
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=<klucz publishable>
```

**Serwer:** projekt Supabase (plan Free) → SQL Editor → uruchom `supabase/migrations/20261130000000_init.sql` → Authentication → Sign In / Providers → Email: wyłącz „Confirm email” (wbudowana poczta Supabase wysyła maile tylko do członków zespołu; logowanie kodem z e-maila działa dopiero z własnym SMTP) → sekrety repozytorium `SUPABASE_URL` i `SUPABASE_ANON_KEY`. Pierwsze konto w panelu opiekuna zostaje administratorem. Reset 2FA po zgubieniu telefonu albo zapomniane hasło: Supabase → Authentication → Users → wybierz konto (usuń czynnik MFA albo ustaw nowe hasło).

**Wydania:** tag `v*` buduje wszystkie platformy i tworzy GitHub Release; push do `main` publikuje wersję web na GitHub Pages.

---

<div align="center">

Autorzy: **E0sy**, **1xnmx1** · czcionki Inter i Unbounded na licencji SIL OFL 1.1

</div>
