# Chasqui – Google Sheets private sign-in (desktop / local only)

Updated for the RStudio Addin OAuth correction (option 1). Chasqui remains a local R package, not an .exe.

## What changes (auto-detection and saved sessions)
- `Load data` tries Google Sheets **without sign-in first**. Public or link-shared sheets work immediately.
- On an access error, it retries with the **existing saved Google session**. If none exists, DATA displays **Connect with Google**. No `Private sheet` checkbox is needed.
- If the saved Google account has no access, DATA displays **Change account** (or the user must obtain sharing permission). Login always requires browser consent; it never launches by itself.
- Authorization uses the local interactive RStudio session and is stored in the local OS user application data directory (`chasqui/google-sheets/token.rds`). The app restores that token when a new local Shiny session starts and resaves it after successful private reads to retain refreshed credentials.
- `Disconnect` removes Chasqui's saved token. It does not erase an Excel dataset or public sheet. Account changes clear any previously loaded private sheet.
- Quota/rate-limit and disabled API errors are **not** treated as sign-in requests. A 404 can mean a private/inaccessible sheet *or* an incorrect URL; the UI asks the user to verify sharing and the link.
- The DATA Google controls now show a single short account state, with Change account / Disconnect only when connected, and an abbreviated image-format hint.
- `Continue to template` remains next to Rows / Columns / Cell images, and imports do not navigate automatically.

## Developer setup
For initial local tests, googlesheets4's built-in OAuth client can be used. For shipping your own Chasqui OAuth identity, create a **Desktop app** OAuth client in Google Cloud, enable the Sheets API, configure its consent screen and test users, download its client JSON and set the environment variable `CHASQUI_GOOGLE_OAUTH_CLIENT_JSON` to its absolute location **before opening Chasqui**. Do not commit that file. It is a developer configuration, not an end-user action. Set up Google application verification before broader public distribution as required by Google.

## Caveats
- Local desktop Shiny only: browser hostname must be localhost or 127.0.0.1. **Do not deploy this token store on a shared public Shiny server.** A hosted / multi-user app requires per-user OAuth flows and per-user encrypted, access-controlled token storage.
- Credentials are protected by your OS user account and file permissions, **not encrypted by Chasqui**. Never sync app data credentials to a public repository.
- Google may revoke tokens or expire testing-mode authorizations, in which case the user clicks Reconnect / change. A saved token means previous authorization, not a guarantee that the account still has sheet access.
- The Google sign-in page is launched by R when Connect is clicked. This is an interactive one-time handshake, so the Shiny app may be unresponsive until the browser flow completes. There is no in-app Cancel button during sign-in.
- Images inside native Google Sheets cells or `IMAGE()` formulas are still unsupported; use direct HTTPS URLs in the sheet.
- Requires gargle >= 1.7.0. `callr` is no longer required for the sign-in path. A real end-to-end test requires browser authorization and network access; unit tests cannot prove Google accepts a login.

## Install / test
In Git Bash from your `chasqui` project folder:

```sh
git -c core.whitespace=cr-at-eol apply --check Chasqui_Fase8_Sheets_Auto_Sesion_UI.patch
git -c core.whitespace=cr-at-eol apply Chasqui_Fase8_Sheets_Auto_Sesion_UI.patch
git diff --check
```

In RStudio:

```r
devtools::load_all()
devtools::test(filter = "phase8-google-oauth-local")
devtools::test()
devtools::document()
devtools::check()
devtools::install(pkg = ".", dependencies = FALSE, upgrade = FALSE)
```

**Real browser test:** restart R and open `chasqui::chasqui()`. On DATA > Google Sheets: (1) load a public URL directly, without signing in; (2) load a private URL, click Connect with Google when prompted, authorize and press Load data again; (3) fully restart RStudio and confirm Google connected is restored and the private sheet loads without reauthorizing; (4) click Change account and verify a new Google authorization is requested; (5) disconnect, confirm the private sheet requires connection again, while Excel and public Sheets remain readable. Also test wrong URLs, expired tokens, denied consent and network errors. The browser handshake requires local interactive RStudio; automated tests cannot prove Google authorizes a real account.


## November 11 stabilization: disconnect, session state and 403 messages
- The **Connect with Google** action remains visible even without a saved
  token. Public Sheets still do not require connecting; private Sheets use
  the connected account when the anonymous request is denied.
- A token restored from disk is shown as **Google authorization saved** until
  it succeeds in a private read. This does not contact Google on app startup.
- Change account avoids reading a Shiny reactive value outside its reactive
  context in the `onFlushed` OAuth callback (previously could close the app).
- Disconnect deletes Chasqui's saved authorization and deauthorizes
  `googlesheets4` in the local R process. Restarting the app shows Connect
  rather than silently hiding it. A token removal failure is surfaced.
- API, permission, rate-limit and connectivity errors are summarized in DATA
  without raw ANSI color codes or a duplicate error toast.
- **Limitation:** the initial browser OAuth dance is synchronous in a local
  RStudio session; Chasqui may temporarily stop responding until the user
  finishes or cancels Google authorization. Do not run two Chasqui sessions
  concurrently when testing it. No OAuth handshake is performed automatically.
- The current code and regression tests can be checked statically anywhere.
  R-level tests and an end-to-end private-sheet check must run from RStudio on
  a machine with R, Google access and the package dependencies installed.
