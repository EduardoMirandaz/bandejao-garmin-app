# USP Restaurant API (unofficial)

This is the backend behind the official *Cardápio USP* app. The endpoints were
documented by [JopiterApp/USP-Restaurant-API](https://github.com/JopiterApp/USP-Restaurant-API)
and checked by hand on 2026-11-30.

- **Base URL:** `https://uspdigital.usp.br/rucard/servicos`
- **Auth:** a form field `hash=596df9effde6f877717b4e81fdb2ca9f`, a static value
  taken from the decompiled app
- **Method:** every call is a `POST` with `Content-Type: application/x-www-form-urlencoded`

## `POST /restaurants`

Lists campuses and their restaurants (about 27 KB). See [samples/restaurants.json](../samples/restaurants.json).

```bash
curl -X POST --data-urlencode "hash=596df9effde6f877717b4e81fdb2ca9f" \
  https://uspdigital.usp.br/rucard/servicos/restaurants
```

| Campus | Restaurant IDs |
|---|---|
| Cidade Universitária (Butantã) | 6 Central, 7 PUSP-CB, 8 Física, 9 Químicas |
| Quadrilátero Saúde | 12 Enfermagem, 11 Saúde Pública, 18 Medicina |
| Largo São Francisco | 14 Direito |
| USP Leste | 13 EACH |
| Bauru | 20 |
| Piracicaba ("Luiz de Queiroz") | 1 |
| Pirassununga ("Fernando Costa") | 5 |
| São Carlos | 4 CRHEA, 2 Área 1, 3 Área 2 |
| Ribeirão Preto | 19 Central (RP) |
| Lorena | 17 EEL Área 1, 23 EEL Área 2 |

The IDs rarely change, so the watch app hard-codes this list in its settings.
The health check fetches the live list every day.

## `POST /menu/{restaurant_id}`

Returns the current week's menu (about 3 KB). See [samples/menu_6.json](../samples/menu_6.json).

```json
{
  "message": { "error": false, "message": "" },
  "meals": [
    {
      "date": "30/11/2026",
      "lunch":  { "menu": "Arroz/feijão/arroz integral\nLinguiça acebolada\nOpção: Cassoulet vegetariano\n...", "calories": "1025" },
      "dinner": { "menu": "...", "calories": "985" }
    }
  ],
  "observation": { "observation": "" }
}
```

Notes:
- `date` uses the `dd/mm/yyyy` format. Dishes in `menu` are separated by `\n`.
- `calories` can be `null`. `menu` is empty when the restaurant is closed.

## Menu formats differ by campus

The `menu` text is typed by each restaurant, so the structure varies
(checked on 01/12/2026):

| Restaurant | Shape |
|---|---|
| Butantã, Direito, Medicina | `Arroz/feijão…` first, main dish on line 2, then `Opção: …` |
| São Carlos | `Saladas: Diversas/` comes before the main dish, and every line ends in `/` |
| Piracicaba | Labeled lines: `Prato principal: …`, `Opção Vegetariana: …` |
| Ribeirão Preto | Main dish first, `Arroz / Feijão` near the end, calories inside the text |
| Closed | `Fechado` / `FECHADO` instead of a menu |

The app normalizes this in `MenuModel.cleanMenu()` (trim lines, drop `/`,
treat "fechado" as closed) and `MenuModel.mainDish()` (an explicit
"Prato principal" wins; otherwise the first line that isn't rice/beans,
salad or a side-dish header). Each format has a unit test.

## Errors

| Situation | Response |
|---|---|
| Wrong or missing hash | **HTTP 500 with an HTML page** (not JSON) |
| Missing parameter | HTTP 400 |
| Restaurant closed or no menu | `message.error` / an empty `menu` string |

The watch app treats any non-200 status or JSON parse error as "API
unavailable". It then shows the cached menu when one exists.
