# Bandejão USP for Garmin Devices

A Garmin Connect IQ widget that shows today's menu for your favorite
University of São Paulo (USP) restaurant ("bandejão") right on your wrist.

<!-- TODO: add the Connect IQ Store link after approval -->
**[Get it on the Connect IQ Store](https://apps.garmin.com/)** · App language: PT-BR / English 

## Features

- **Glance view**: today's main dish for lunch or dinner, depending on the time.
- **Full view**: complete lunch and dinner menu, with calories.
- **Configurable restaurant**: pick any of the 18 USP restaurants across 10
  campuses on the watch (long-press / MENU) or in the Garmin Connect phone app.
- **Offline-friendly**: the weekly menu is fetched in the background and cached.

## Supported devices

67 watches with Connect IQ 3.1+, chosen from the most common Garmin models in Brazil:

| Family | Models |
|---|---|
| Forerunner | 55, 70, 165/165M, 170/170M, 245/245M, 255 (all), 265/265S, 570, 645/645M, 745, 935, 945/945 LTE, 955, 965, 970 |
| vívoactive | 3/3M/3M LTE, 4/4S, 5, 6 |
| Venu | Venu, Venu 2/2S/2 Plus, Venu 3/3S, Venu 4, Venu Sq/Sq Music, Venu Sq 2/Sq 2 Music, Venu X1 |
| fēnix / epix | fēnix 6, 7 and 8 (all sizes), epix Gen 2 / Pro |

The full list is in [manifest.xml](manifest.xml).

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

Requirements: [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/)
(SDK 9.x), VS Code with the *Monkey C* extension, Java 17+, and a developer key
at `~/.Garmin/developer_key` (or pass `KEY=...`).

```bash
make build                       # compile for the default device (fr165)
make run                         # build and open in the simulator
make test                        # run the unit tests in the simulator
make run DEVICE=vivoactive5      # any device from manifest.xml
make package                     # signed .iq for every device, for the Connect IQ Store

python3 scripts/healthcheck.py   # check the USP API by hand
```

In the simulator, use **Simulation → Background Events → Temporal Event** to
trigger the background refresh, and **File → Edit Persistent Storage → Edit
Application.Properties** to switch restaurants.

### Source overview

| File | Role |
|---|---|
| [MenuModel.mc](source/MenuModel.mc) | Parsing, caching and "which meal now?" logic (shared by every part of the app) |
| [MenuFetcher.mc](source/MenuFetcher.mc) | HTTP call to the USP API |
| [BandejaoServiceDelegate.mc](source/BandejaoServiceDelegate.mc) | Background refresh every 6 h |
| [GlanceView.mc](source/GlanceView.mc) | Glance: next meal + main dish |
| [MenuView.mc](source/MenuView.mc) | Full menu, swipe through the week |
| [RestaurantPicker.mc](source/RestaurantPicker.mc) | In-app restaurant picker |
| [MenuModelTest.mc](source/MenuModelTest.mc) | Unit tests |

## Roadmap

- [x] Validate the USP API and record sample responses
- [x] API health monitoring with a Discord alert
- [x] Connect IQ project (widget + glance; Forerunner 165, vívoactive 5/6)
- [x] In-app restaurant picker (long-press / MENU)
- [x] Fetch, parse and cache the menu (background + on open)
- [x] Restaurant picker in app settings
- [x] Unit tests (Monkey C `(:test)`)
- [x] Support the most popular watches in Brazil (Forerunner, vívoactive, Venu, fēnix, epix)
- [x] Release on the Connect IQ Store
- [ ] Instinct support (monochrome screens need their own layout)

## Releasing

1. `make package` → `bin/BandejaoUSP.iq`
2. Upload it at [apps.garmin.com/developer](https://apps.garmin.com/developer/upload)
   (we should use the same developer key for every version (already had problems with this on the past!!!)).
3. Tag the release: `git tag -a vX.Y.Z -m "..." && git push --tags` :)

## License

[MIT](LICENSE)

## Disclaimer

This project is not affiliated with USP.
Menu data belongs to USP / SAS (Superintendência de Assistência Social).
API details come from the community work at [JopiterApp/USP-Restaurant-API](https://github.com/JopiterApp/USP-Restaurant-API).
