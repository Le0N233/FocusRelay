# Verification record

[Project overview](../README.md) · [Setup and troubleshooting](SETUP.md)

The timer and reminder baseline below was checked on **13 November 2026** against **1.2.0 Windows x64**. The **AI relevance review** section records later verification of the current source. Automated checks use disposable data.

## AI relevance review

Checked on **8 December 2026** with Windows PowerShell 5.1. These fixtures make no provider calls.

| Fixture | Coverage |
| --- | --- |
| [`Test-AiReview.ps1`](../tests/Test-AiReview.ps1) | Official endpoint and request shapes, custom endpoints, Anthropic response normalisation, wrapped JSON fallback, invalid response handling, email redaction and simulated classifications |
| [`Test-AiReviewLayout.ps1`](../tests/Test-AiReviewLayout.ps1) | Review layout fixtures at 100%, 125%, 150% and 200%; scenario selection, Yes/No overrides and the confirmed total |
| [`Test-AiReviewIntegration.ps1`](../tests/Test-AiReviewIntegration.ps1) | Runs in the EXE smoke test. Exercises timer capture with synthetic foreground app and browser events, privacy exclusions and history reload |
| [`Test-AiReviewHistory.ps1`](../tests/Test-AiReviewHistory.ps1) and [`Test-RulesEditor.ps1`](../tests/Test-RulesEditor.ps1) | Local history and decision persistence, rule target validation, duplicate prevention and preservation of existing settings and allow rules |

### Live provider coverage

| Provider | Verified behaviour |
| --- | --- |
| Zhipu `glm-5.3-flash` | On 5 December 2026, a real FocusRelay request returned classifications for eight public test videos. Three learning items were marked related, three entertainment items were marked unrelated, lo-fi required a decision, and an ambiguous classical recording was marked unrelated. The recording result motivated a clearer default rule for instrumental audio. The first playback pass captured three of eight records and additional foreground playback was needed to capture the rest. |
| OpenAI `gpt-5.4-mini`, Claude `claude-sonnet-4-6`, DeepSeek `deepseek-flash` | Model IDs checked in official documentation. Offline request and response fixtures passed. Authenticated requests with these providers are pending. |
| Custom API | Request and response fixtures cover compatible protocols. No live custom endpoint tested. |

The README screenshot is generated with synthetic records and an illustrative OpenAI selection. Reproduce it with `powershell -NoProfile -File tests/Test-AiReviewLayout.ps1 -Preview -CapturePath assets/ai-review-preview.png`.

### Refreshed interface

The EXE preview fixture rendered the rounded desk panels, inset inputs, monitoring badge and updated illustration at 100%, 125%, 150% and 200% layout scales. The review fixture checked the context/rules switch, scrollbar appearance on overflow, resizing, decision edits and the resulting focus total. README images use the client area only. These are layout and behaviour fixtures on one monitor.

The frameless-window checks exercised the desk's minimize and restore flow, the caption-only Escape handler, and the maximized bounds against the current monitor's working area. The four layout scales passed with the caption strip outside the review layout. A Windows 11 desktop check also exercised dragging the desk, resizing history from its bottom-right corner, double-clicking the history caption to maximize and restore, and closing the review and confirmation windows with their caption buttons. Windows 10 and physical cross-monitor moves remain unverified.

## Passed automated checks

| Check | Result |
| --- | --- |
| EXE startup and built-in smoke test | Passed |
| Planner: linked fields, interval calculation and plan rebuilding | Passed |
| Rules: app/domain matching, idle threshold and exact video exceptions | Passed |
| Session accounting: focus, distraction, AFK and unknown time | Passed |
| Daily totals: accumulation, persistence, rollover and no double counting | Passed |
| Phone reminder state: escalation/deduplication logic, not delivery | Passed |
| Rules editor: normalisation, save, preservation and cancel | Passed |
| Desk states: focus credits versus elapsed time, pause, break and fresh page | Passed in the EXE smoke test |
| Taskbar minimise/restore checks | Passed in the EXE smoke test |

## Windows release package

On **9 December 2026**, all nine standalone test scripts and the EXE smoke test passed. The AI settings fixture verified that OpenAI opens first and that a saved Zhipu key only changes the Zhipu settings. The packaged ZIP contained 21 files, excluded stale output and a credential fixture, and passed the EXE smoke test after extraction to a clean folder. This release check made no live provider requests.

## DPI fixtures

The host display reported **144 DPI (150%)**. The process-local test override generated these layouts without changing Windows display settings:

| Requested scale | Recorded layout scale | Client area | Result |
| --- | --- | --- | --- |
| 100% | 1.00 | 1080 × 790 | Passed |
| 125% | 1.25 | 1350 × 988 | Passed |
| 150% | 1.50 | 1620 × 1185 | Passed |
| 200% | 2.00 | 2160 × 1448 | Passed; height capped to available work area |

Main-window previews at 100% and 200%, and the settings preview at 150%, were visually inspected. At the larger scale not all content is in the initial viewport; scrolling is enabled in the implementation. Physical cross-monitor movement and manual scrolling at every scale remain separate checks, not covered by the positive-bounds fixture alone.

## ActivityWatch: observed, not assumed

A read-only check reached the local **ActivityWatch v0.14.0** API and found one local foreground-window bucket and one local browser-tab bucket. Recent window and browser events were observed. Checks emitted only booleans, freshness and aggregate counts; no hostnames, bucket IDs, URLs or window titles were included in the report.

The first snapshots had a non-browser application in the foreground. After the user started a normal session and opened a Chrome webpage, the follow-up found matching foreground-window and browser-tab records. The installed application's own diagnostic log also recorded `websiteReady: true` (two samples in the later five-minute window), with no monitor/timer errors in that check window. This establishes that the real application can recognise webpage coverage, not only that the API is reachable.

### Observed limitation: browser-data freshness

The same follow-up exposed an integration limitation. In three consecutive snapshots at approximately **16:58 Sydney time**, Chrome was foreground and the tab title matched, but the latest browser event ended **39.7, 42.7 and 45.5 seconds** earlier. The application currently accepts browser events only within **25 seconds**, so these snapshots correctly reproduced its inactive-coverage condition.

This is not a claim that the server disconnected or that browser detection never works. It means the current freshness rule can temporarily reject otherwise matching browser data between updates. The underlying reason for the update cadence has not been isolated; watcher scheduling, buffering and other causes have not been distinguished. No watcher settings or application detection logic were changed during this verification.

**Release assessment:** basic live recognition is confirmed. Some otherwise matching records were rejected as stale in the observed snapshots; sustained webpage-reminder coverage is not fully verified. A controlled foreground-browser test over multiple update cycles is needed before deciding whether the freshness policy requires a change.

## Remaining manual checks

- Run a controlled foreground-browser test over multiple update cycles to isolate the freshness/update-cadence behaviour; address any confirmed issue and retest.
- Test a configured website rule through its grace period and verify the actual desktop notification.
- Configure optional phone reminders and confirm receipt on the physical phone.
- Check actual scrolling on a constrained display and dragging between monitors with different scaling.

Passing fixtures and connecting to the server are not a claim that all these manual checks have passed.

## FocusRelay 1.3 structure and name update

The organized EXE passed the inherited timer, accounting, phone-transition, taskbar and desk-state fixtures. All six standalone module/editor suites passed after their paths moved. A native 150% preview was generated with FocusRelay branding. These checks cover the restructuring and do not resolve the ActivityWatch freshness limitation above.
