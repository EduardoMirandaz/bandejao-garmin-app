# Architecture & decisions

## Goals

1. A USP student checks today's menu for **their** restaurant in under 2 seconds,
   without taking out their phone.
2. Zero running cost and nothing to operate.
3. Find out about breakage before users do.

## Components

| Component | Tech | Responsibility |
|---|---|---|
| Watch app | Monkey C, Connect IQ SDK | Widget + glance UI, background fetch, cache |
| Settings | `properties.xml` / `settings.xml` | Restaurant picker in the Garmin Connect app |
| Monitoring | GitHub Actions + Python | Daily API check with a Discord alert |
| Crash reports | Garmin ERA (Exception Reporting App) | Stack traces from apps installed through the Store |

## Data flow

1. A **background temporal event** fires early each morning (and when the
   cache is stale). It calls `POST /menu/{id}` through
   `Communications.makeWebRequest`. The phone's Garmin Connect app relays the
   request.
2. The response holds the whole week. The app keeps only what it needs (date,
   lunch, dinner) in `Application.Storage`.
3. The glance and the full view read **only from the cache**. They never block
   on the network.

## Decision 1: call USP directly (no proxy)

**Context.** The API needs a static hash and returns HTML on errors. A small
proxy (for example a Cloudflare Worker) could hide the hash, trim the payload
and cache responses.

**Decision.** The watch calls USP directly.

**Why.**
- A weekly menu is about 3 KB, well within the Connect IQ response limits.
- Connect IQ supports form-encoded `POST`, so no translation layer is needed.
- No server means no cost, no uptime to look after, and no extra point of failure.

**Trade-off accepted.** The hash is built into the app. If USP rotates it, the
app needs a new release. We reduce this risk by *detecting* it quickly (see
Decision 2). If rotations turn out to be frequent, the hash could later move to
an app setting, or a proxy could be added.

## Decision 2: monitoring with a Discord alert

Two kinds of failure, each with its own tool:

| Failure | Detected by | Alert |
|---|---|---|
| USP API down, hash rotated, or schema changed | [`scripts/healthcheck.py`](../scripts/healthcheck.py), daily cron in GitHub Actions | Discord webhook message + failed workflow email |
| App crash on a watch (unhandled exception) | Garmin **ERA** reports (Store builds only) | Checked in ERA. Not automated: ERA has no public API |

Why not report crashes from the watch itself? A Connect IQ app can't catch
its own fatal errors, and it shouldn't make network calls that the user didn't
expect. Inside the app, expected failures (no phone connection, HTTP errors,
bad JSON) are **handled**: the app shows the cached menu or a friendly message.
Unexpected ones end up in ERA.

The health check replays exactly the calls the watch makes and validates the
fields it parses (`meals[].date`, `lunch.menu`, `dinner.menu`). Because of
that, a green check is a strong signal that the app's data source still works.

## Testing strategy

| Layer | How |
|---|---|
| API contract | Daily health check against production |
| Parsing / date logic | Monkey C unit tests (`(:test)` annotation), fed with [samples/](../samples/) |
| UI on different screens | Connect IQ simulator: a small MIP screen (Forerunner 255) and a large AMOLED one (Fenix 8 / Venu 3) |
| Edge cases | Simulator: no connection, closed restaurant, weekend, long dish names, accented text |
| Real device | Sideload the `.prg` to `GARMIN/APPS/` over USB |
