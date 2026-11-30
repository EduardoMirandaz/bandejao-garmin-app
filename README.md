# Bandejão USP for Garmin

A Garmin Connect IQ widget that shows today's menu for your favorite
University of São Paulo (USP) restaurant ("bandejão") right on your wrist.

> 🚧 Work in progress. See the [roadmap](#roadmap).

## Features (planned)

- **Glance view**: today's main dish for lunch or dinner, depending on the time.
- **Full view**: complete lunch and dinner menu, with calories.
- **Configurable restaurant**: pick any of the 21 USP restaurants across 10
  campuses in the Garmin Connect phone app.
- **Offline-friendly**: the weekly menu is fetched in the background and cached.

## How it works

```
Garmin watch ──BLE──> Garmin Connect (phone) ──HTTPS POST──> uspdigital.usp.br/rucard/servicos
                                                                    ▲
GitHub Actions (daily cron) ── health check ───────────────────────┘
        └── on failure ──> Discord webhook
```

The watch talks directly to USP's backend, the same one the official
*Cardápio USP* app uses. A daily GitHub Actions job checks that the API still
works and alerts a Discord channel if it doesn't. Details and trade-offs are in
[docs/architecture.md](docs/architecture.md).

## Repository layout

| Path | What |
|---|---|
| [docs/architecture.md](docs/architecture.md) | Design decisions and their trade-offs |
| [docs/api.md](docs/api.md) | USP restaurant API reference (unofficial) |
| [samples/](samples/) | Real API responses used as test fixtures |
| [scripts/healthcheck.py](scripts/healthcheck.py) | API health check with a Discord alert |
| [.github/workflows/](.github/workflows/) | CI and scheduled monitoring |

## Development

Requirements: [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/),
VS Code with the *Monkey C* extension, and Java 17+.

```bash
# Check the USP API by hand
python3 scripts/healthcheck.py
```

## Roadmap

- [x] Validate the USP API and record sample responses
- [x] API health monitoring with a Discord alert
- [ ] Connect IQ project scaffold (widget + glance)
- [ ] Fetch, parse and cache the menu
- [ ] Restaurant picker in app settings
- [ ] Unit tests (Monkey C `(:test)`)
- [ ] Beta release on the Connect IQ Store

## Disclaimer

This is an unofficial student project. It is not affiliated with USP.
Menu data belongs to USP / SAS (Superintendência de Assistência Social).
API details come from the community work at
[JopiterApp/USP-Restaurant-API](https://github.com/JopiterApp/USP-Restaurant-API).
