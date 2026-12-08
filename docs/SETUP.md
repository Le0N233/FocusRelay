# Setup and technical reference

[Back to the project overview](../README.md)

## Requirements

- Windows 10 or Windows 11, x64.
- .NET Framework 4.8 and built-in Windows PowerShell 5.1.
- A writable folder containing the **complete** application distribution.
- ActivityWatch Classic v0.14.0, the version used during development.
- ActivityWatch Web Watcher for Chrome webpage detection.
- Optional: ntfy on a phone and an internet connection.

The portable build does not require a terminal, Python, Node.js or development tools. Its EXE hosts the PowerShell engine in its own graphical process; supporting scripts are still required.

The app is unsigned. Managed computers may restrict it; follow your organisation's security policies. This is not a single-file executable or an installer.

## Start the portable build

1. Extract the entire Windows portable ZIP into a writable folder.
2. Keep `FocusRelay.exe`, `FocusRelay.exe.config` and the supplied `app/` folder together. The first launch creates `data/` for settings and history.
3. Open `FocusRelay.exe`. First run creates local settings from `config.example.json`, including a random ntfy topic. Phone reminders start disabled.
4. Set up ActivityWatch before relying on activity classifications.

Download `FocusRelay-win-x64.zip` for the compiled Windows app. [Latest Windows release](https://github.com/Le0N233/FocusRelay/releases/latest)

## ActivityWatch and Chrome

Install and start [ActivityWatch Classic v0.14.0](https://github.com/ActivityWatch/activitywatch/releases/tag/v0.14.0), with its window watcher running. Alternatively, put its **complete portable distribution** under `app/activitywatch/`, including `app/activitywatch/aw-qt.exe`.

The app connects to `http://127.0.0.1:5600`. ActivityWatch is not bundled or automatically downloaded.

For Chrome webpages, use **Settings → Chrome extension** to install [ActivityWatch Web Watcher](https://chromewebstore.google.com/detail/activitywatch-web-watcher/nglaklhklhcoonedhgnpgddginnjdadi). The extension supplies the tab titles and URLs used by website reminders and AI review. During a session, check for **Web monitoring active**.

### What each component supplies

| Component | Role |
| --- | --- |
| ActivityWatch local server | Serves the local API on port 5600. |
| Window watcher | Supplies the current foreground application and window title. |
| Chrome Web Watcher | Supplies browser-tab titles and URLs. A browser tab can continue reporting while another application is foreground. |
| FocusRelay | Matches fresh browser data to the foreground window, applies reminder rules and maintains the timer/accounting. Idle checks use the Windows last-input API, not the ActivityWatch AFK bucket. |

The app discovers data belonging to the local ActivityWatch host. It treats an event as fresh using its timestamp **plus duration**, not its start timestamp alone. For browser coverage, it matches the browser and checks that the foreground window title contains the reported tab title; the event freshness limit is 25 seconds. A URL reported directly by the window watcher can also supply coverage.

Title matching is a heuristic, not a unique tab identifier: pages with identical titles, multiple browser profiles or unusual window titles can make matching ambiguous or unavailable. The verified setup target is Classic v0.14.0 with Chrome Web Watcher; this is not a claim that every supported browser name has been tested end to end.

### Connection check in normal use

1. Start ActivityWatch and confirm that its dashboard opens at `http://127.0.0.1:5600`.
2. Start a focus session in the app.
3. Bring a normal Chrome webpage to the foreground and leave it there briefly. Avoid using a `chrome://` page as the test; private windows or restricted pages may not supply the expected data.
4. Return to the app and inspect its recent status/diagnostic samples. A non-browser app may already have become foreground again by the time you check the screen, so the live status can legitimately change.
5. To test a configured website rule, use a normal page that matches that rule, confirm it is not allowlisted, and remain active beyond the configured distraction grace period. Test real notification display separately from API connectivity.

| Status | Meaning |
| --- | --- |
| `Website detection active` | A fresh foreground-browser URL is available for website rules. |
| `App monitoring active` | Foreground application monitoring is working; it does not by itself establish website coverage. |
| `Website reminders INACTIVE: URL unavailable` | The foreground browser lacks a usable/matching URL. This is not evidence of focused work. |
| `Waiting for fresh ActivityWatch foreground data` | Current foreground records are missing or stale. |
| `ActivityWatch unavailable. Idle reminders still active` | During an already-running session, the ActivityWatch request failed. Windows idle checks continue; unavailable activity coverage is not silently counted as focus. |

If the local dashboard works but webpage coverage does not, check that the window watcher and Chrome extension are both producing current records, the extension is running in the Chrome profile being used, and its event title matches the foreground window. Do not infer success only from the extension being installed or from old data appearing on the dashboard.

**Known limitation found in live checking:** the foreground window and browser title can match while the latest browser event is older than the app's fixed 25-second freshness limit. The current version then temporarily disables website coverage, even though the feed has worked in other samples. This timing compatibility has not been fixed in this documentation pass; see [the verification record](VALIDATION.md). Do not describe occasional successful recognition as proof of uninterrupted monitoring.

The source uses ActivityWatch's local [REST API](https://docs.activitywatch.net/en/latest/api/rest.html); it does not send an API-key authentication header. The documented setup uses the local Classic service. Do not expose that API to the public internet.

## Display scaling (DPI)

The EXE manifest declares Per-Monitor V2 awareness. `dpi.ps1` requests awareness before the first application window is created. Main and settings layouts use 96-DPI logical bounds, scale controls/fonts for the current window DPI and handle `DpiChanged` events. The desk drawing renders at the current scale rather than relying on a stretched screenshot.

Where the enlarged layout exceeds the screen work area, window dimensions are capped and scrolling is enabled. At larger scales some content can therefore be outside the initial viewport; that is different from claiming the whole layout fits every display.

The current test pass generated previews at 100%, 125%, 150% and 200% on a 144-DPI host. Cross-monitor dragging and every hardware combination have not been manually verified. See [the verification record](VALIDATION.md).

## Daily use

1. Set the total focus goal in **Hours** and **Minutes**. For example, enter `1` and `35` for 1 hour 35 minutes of focus. Enter a focus-session length or a number of breaks. Changing either one recalculates the other.
2. After changing break length, enter the session length or break count again.
3. Select **Start focus**. Pause or stop whenever needed.
4. When a focus interval ends, select **Start break** when ready. Extra work before confirmation is accounted for separately.
5. The next focus interval starts automatically after the break.
6. Open **Settings** for rules, reminder tests, diagnostics and phone options.

Notebook marks reflect credited estimated focus in the current interval. Elapsed time, distraction and unmeasured time are not interchangeable with that estimate. Pages are not saved notes or collectible rewards.

## Optional phone reminders

In **Settings**, use **Copy** next to **Phone push topic (ntfy.sh)**. Follow the [ntfy phone setup guide](https://docs.ntfy.sh/subscribe/phone/) to subscribe to that topic. Enable reminders, save settings and use **Test phone**. **Test desktop alert** checks the computer's notifications.

Check actual receipt on the phone. Service acceptance is not delivery confirmation. Keep the topic private: its name is not account authentication, and someone who knows it may be able to subscribe or publish to it.

Messages contain generic reminders, not browser URLs, window titles or app names. The integration does not measure phone usage.

## Build from source

Run from the source folder in **Windows PowerShell 5.1**, not PowerShell 7:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build.ps1
```

[Build.ps1](../scripts/Build.ps1) uses the Windows .NET Framework C# compiler to compile [Launcher.cs](../src/launcher/Program.cs), with [app.manifest](../src/launcher/app.manifest) and an app icon. The resulting EXE still needs its configuration and supporting files.

The launcher sets PowerShell policy for its own process; it does not change user or machine execution policy. Organisational restrictions still apply.

## Verification

The EXE supports `--preview` to render the interface without starting a session, and `--smoke-test` for fixture-based checks. Run them in a **disposable copy** because local settings, test logs or preview images may be written there. Output is recorded in `data/verification.txt`.

The internal preview check also accepts the process environment variable `FOCUSRELAY_TEST_SCALE` with values such as `1`, `1.25`, `1.5` or `2`. This simulates layout scale for fixtures; it does not change Windows display settings or replace a physical multi-monitor test.

[Test-DeskView.ps1](../tests/Test-DeskView.ps1) checks elapsed progress versus credited focus, pause preservation, break state and fresh-page transitions. Fixture tests do not establish real-device notification delivery, learning outcomes or support for every Windows environment.

## Source map

| File | Role |
| --- | --- |
| [Launcher.cs](../src/launcher/Program.cs) / [Build.ps1](../scripts/Build.ps1) | Graphical EXE host and build |
| [FocusRelay.ps1](../src/app/FocusRelay.ps1) | App and monitoring orchestration |
| [desk-theme.ps1](../src/app/ui/desk-theme.ps1) / [DeskScene.cs](../src/app/ui/DeskScene.cs) | Layout and illustrated session states |
| [dpi.ps1](../src/app/ui/dpi.ps1) | Display-scaling support |
| [planner.ps1](../src/app/modules/planner.ps1) | Work-and-break calculations |
| [accounting.ps1](../src/app/modules/accounting.ps1) / [daily.ps1](../src/app/modules/daily.ps1) | Session estimates and daily totals |
| [rules.ps1](../src/app/modules/rules.ps1) / [rules-editor.ps1](../src/app/modules/rules-editor.ps1) | Matching rules and editor |
| [phone.ps1](../src/app/modules/phone.ps1) | Phone reminder state |

## Before publishing

Exclude personal `config.json`, ntfy topics, logs, ActivityWatch records and backups. Inspect screenshots and commit history, not only current files. The README images are reviewed UI/fixture previews, not exports of personal activity records.

These documentation files do not create a GitHub repository or publish a release.

## FocusRelay 1.3 layout and upgrades

Build with `scripts/Build.ps1`. Output goes to `artifacts/FocusRelay/`. Run `scripts/Package.ps1` to produce `artifacts/FocusRelay-win-x64.zip`; the packager excludes runtime data even if you tested the built application first.

The source is grouped into `src/launcher/`, `src/app/modules/`, `src/app/ui/`, and `tests/`. The ZIP includes the launcher, `app/` runtime files and the two fixtures used by `--smoke-test`. Standalone tests, screenshots and documentation stay in the repository. The app creates `data/` locally for settings and history.

When upgrading the earlier flat portable layout in place, the first launch copies its root `config.json` and `logs/` into `data/` if no new settings exist. It preserves the existing ntfy topic and history; the original files remain available as a backup. Close the old version before launching FocusRelay. A shared singleton key prevents parallel old/new sessions. It intentionally retains the legacy key internally; visible app names, EXE metadata, menu text and new random topic prefixes use FocusRelay.

The `--preview` command writes `data/desk-preview.png`; the UI fixture writes `data/desk-states.png`. Those use test settings, not personal records. A generated `data/` directory must never be committed or uploaded.

## Optional AI session review (Windows)

Open **Settings → AI settings**, select a provider and enter its model API key. Leave the field empty for local review, or select **Clear provider key** to clear the selected provider's key. **Remember API key** is off by default. Enable it to encrypt the key locally for your Windows account and load it on startup. A live request is needed to verify account access. Failures show the HTTP status and a numeric provider error code when available.

While review is enabled, FocusRelay samples fresh foreground app/window titles and matching browser page titles/domains during work blocks. Browser collection requires Web Watcher and an explicitly non-private event; it does not fall back to browser window titles when privacy or matching is unknown. Known idle time, breaks and stale tracking gaps are excluded. Credential/security-tool titles are excluded. No document contents, full URLs, URL query strings or background audio are collected for review. An open or playing tab alone is not proof of foreground attention.

Stopping or completing a captured session saves it to **data/review-history.json**. The newest **five** sessions are retained locally, including app names, titles/domains, estimated seconds and any saved session context/rules. These survive restart; older records are replaced. AI keys and raw API requests are never saved there. **Settings → Session history** lets you choose one or more sessions, preview their individual activities, and optionally forget FocusRelay's history. ActivityWatch has its own separate storage; this command does not erase ActivityWatch records. Collection starts with sessions run after enabling the feature; it does not backfill earlier personal browsing history.

At the end, describe every topic you worked on under **What I worked on**. In **AI rules**, choose **Study & Coursework**, **Coding & Debugging** or **Admin & Research** to load editable instructions. Select **View system prompt** to read the fixed system instructions. Edited rules are saved with an individual session's notes when the review closes.

The app fills **Yes** or **No** for activities the model marks related or unrelated. Background support, uncertain activities and activities left out of the request appear first for your decision. You can change any answer or choose **Review manually** for a local review. **Show summary** adds the recorded foreground duration of the Yes answers and saves your decisions in recent session history. The live dashboard continues to report its running estimate.

Before **Send for review**, uncheck anything you do not want to share. One request sends up to 40 selected activity titles, app or domain names, saved per-session context, your summary and review rules. Recognisable email addresses in activity titles are replaced with `[email]`. Check titles and your free-text notes for other sensitive information before sending. Foreground seconds remain local. The model may use credits or incur charges. The app sends the request to the selected provider and model.

For a manually marked **No** activity, **Add to distraction rules** opens a confirmation showing the exact app or domain. A confirmed domain rule applies to that host and its subdomains. Existing allow rules still take priority. The model's output cannot write a rule.

The built-in model is the live-tested Zhipu `glm-5.3-flash`. **Custom API** offers editable connection templates for additional providers. The verification record lists live coverage. [Zhipu `glm-5.3-flash`](https://docs.bigmodel.cn/cn/guide/models/vlm/glm-5.3-flash) · [OpenAI `gpt-5.4-mini`](https://developers.openai.com/api/docs/models/gpt-5.4-mini) · [Claude `claude-sonnet-4-6`](https://platform.claude.com/docs/en/about-claude/models/model-ids-and-versions) · [DeepSeek `deepseek-flash`](https://api-docs.deepseek.com/)

Open **Settings → AI settings → Custom API**. Choose a connection template or enter the full HTTPS endpoint, model ID and provider key. Select **Chat Completions** or **Anthropic** to match the endpoint. An existing provider key can be reused with its exact template endpoint and protocol. One custom profile is supported. Its saved key is bound to the endpoint and protocol. Choose the configured profile in the review model selector.
