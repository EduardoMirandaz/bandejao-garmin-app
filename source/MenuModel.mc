import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Pure data logic shared by the foreground app, the glance and the
//! background service: API constants, response parsing, caching and
//! "which meal should I show right now?".
//!
//! A day is stored compactly as:
//!   [dateKey, lunchMenu, dinnerMenu, lunchKcal, dinnerKcal]
//! where dateKey is a yyyymmdd Number (e.g. 20261130) and the other fields
//! are Strings or null. Meals are addressed by a flat "slot" index:
//!   slot = dayIndex * 2 + meal   (meal: LUNCH = 0, DINNER = 1)
(:background, :glance)
module MenuModel {
    const URL_BASE = "https://uspdigital.usp.br/rucard/servicos/menu/";
    //! Static hash from the official Cardápio USP app (see docs/api.md).
    const API_HASH = "596df9effde6f877717b4e81fdb2ca9f";
    const DEFAULT_RESTAURANT = 6; // Central (Butantã)

    const CACHE_KEY = "menu";
    const MAX_AGE_SECONDS = 6 * 3600;

    const LUNCH = 0;
    const DINNER = 1;
    //! From this hour on, show dinner instead of lunch.
    const DINNER_FROM_HOUR = 15;
    //! From this hour on, show tomorrow's lunch.
    const NEXT_DAY_FROM_HOUR = 21;

    //! Response code we use when the HTTP call worked but the JSON didn't make sense.
    const PARSE_ERROR = -1000;

    // ---------------------------------------------------------------- settings

    function restaurantId() as Number {
        var value = Application.Properties.getValue("restaurantId");
        return value instanceof Number ? value : DEFAULT_RESTAURANT;
    }

    // ----------------------------------------------------------------- parsing

    //! "30/11/2026" -> 20261130, or null when malformed.
    function parseDate(text) as Number? {
        if (!(text instanceof String) || text.length() != 10 ||
                !text.substring(2, 3).equals("/") || !text.substring(5, 6).equals("/")) {
            return null;
        }
        var day = text.substring(0, 2).toNumber();
        var month = text.substring(3, 5).toNumber();
        var year = text.substring(6, 10).toNumber();
        if (day == null || month == null || year == null) {
            return null;
        }
        return year * 10000 + month * 100 + day;
    }

    //! Converts the raw API response into the compact days array.
    //! Returns null when the response doesn't have the expected shape.
    function parseResponse(data) as Array? {
        if (!(data instanceof Dictionary)) {
            return null;
        }
        var meals = data["meals"];
        if (!(meals instanceof Array)) {
            return null;
        }
        var days = [];
        for (var i = 0; i < meals.size(); i++) {
            var meal = meals[i];
            if (!(meal instanceof Dictionary)) {
                continue;
            }
            var key = parseDate(meal["date"]);
            if (key == null) {
                continue;
            }
            days.add([
                key,
                cleanMenu(field(meal["lunch"], "menu")),
                cleanMenu(field(meal["dinner"], "menu")),
                field(meal["lunch"], "calories"),
                field(meal["dinner"], "calories")
            ]);
        }
        return days;
    }

    //! Non-empty string field of a meal object, or null.
    function field(meal, name as String) as String? {
        if (meal instanceof Dictionary) {
            var value = meal[name];
            if (value instanceof String && value.length() > 0) {
                return value;
            }
        }
        return null;
    }

    // ------------------------------------------------------------- time logic

    function dateKey(moment as Time.Moment) as Number {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return info.year * 10000 + (info.month as Number) * 100 + info.day;
    }

    function todayKey() as Number {
        return dateKey(Time.now());
    }

    //! The day after the given yyyymmdd key.
    function nextDayKey(key as Number) as Number {
        var noon = Gregorian.moment({
            :year => key / 10000, :month => key / 100 % 100, :day => key % 100, :hour => 12
        });
        return dateKey(noon.add(new Time.Duration(Gregorian.SECONDS_PER_DAY)));
    }

    const WEEKDAYS = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"];

    //! "Hoje", "Amanhã" or the weekday ("Qua") for a yyyymmdd key.
    function dayLabel(key as Number, today as Number) as String {
        if (key == today) {
            return "Hoje";
        }
        if (key == nextDayKey(today)) {
            return "Amanhã";
        }
        var noon = Gregorian.moment({
            :year => key / 10000, :month => key / 100 % 100, :day => key % 100, :hour => 12
        });
        // FORMAT_SHORT day_of_week: 1 = Sunday ... 7 = Saturday
        return WEEKDAYS[(Gregorian.info(noon, Time.FORMAT_SHORT).day_of_week as Number) - 1];
    }

    function currentHour() as Number {
        return Gregorian.info(Time.now(), Time.FORMAT_SHORT).hour;
    }

    //! Slot (dayIndex * 2 + meal) to show at the given date and hour, or null
    //! when the cached week doesn't cover it anymore.
    function currentSlot(days as Array, nowKey as Number, hour as Number) as Number? {
        var meal = hour < DINNER_FROM_HOUR ? LUNCH : DINNER;
        var nextDay = hour >= NEXT_DAY_FROM_HOUR;
        for (var i = 0; i < days.size(); i++) {
            var key = (days[i] as Array)[0] as Number;
            if (key == nowKey && !nextDay) {
                return i * 2 + meal;
            }
            if (key > nowKey) {
                return i * 2 + LUNCH; // first meal of the next available day
            }
        }
        return null;
    }

    // ------------------------------------------------------------------ cache

    function saveDays(restaurant as Number, days as Array) as Void {
        try {
            Application.Storage.setValue(CACHE_KEY, {
                "rid" => restaurant,
                "at" => Time.now().value(),
                "days" => days
            });
        } catch (e) {
            // Storage can be read-only in some contexts (e.g. glance); ignore.
        }
    }

    //! Cached days for the *currently selected* restaurant, or null.
    function loadDays() as Array? {
        var cache = Application.Storage.getValue(CACHE_KEY);
        if (cache instanceof Dictionary && cache["rid"] == restaurantId()) {
            var days = cache["days"];
            return days instanceof Array ? days : null;
        }
        return null;
    }

    //! True when the cache is for this restaurant, recent, and covers today.
    function isFresh() as Boolean {
        var cache = Application.Storage.getValue(CACHE_KEY);
        if (!(cache instanceof Dictionary) || cache["rid"] != restaurantId()) {
            return false;
        }
        var at = cache["at"];
        if (!(at instanceof Number) || Time.now().value() - at > MAX_AGE_SECONDS) {
            return false;
        }
        var days = cache["days"];
        return days instanceof Array &&
            currentSlot(days, todayKey(), 0) != null;
    }

    // ------------------------------------------------------------------- text

    function split(text as String, separator as String) as Array<String> {
        var parts = [] as Array<String>;
        var rest = text;
        var index = rest.find(separator);
        while (index != null) {
            parts.add(rest.substring(0, index) as String);
            rest = rest.substring(index + separator.length(), rest.length()) as String;
            index = rest.find(separator);
        }
        parts.add(rest);
        return parts;
    }

    //! Trims spaces and stray "/" separators from both ends of a line
    //! (some campuses end every line with "/").
    function trim(text as String) as String {
        var chars = text.toCharArray();
        var start = 0;
        var end = chars.size();
        while (start < end && (chars[start] == ' ' || chars[start] == '/' || chars[start] == '\t')) {
            start++;
        }
        while (end > start && (chars[end - 1] == ' ' || chars[end - 1] == '/' || chars[end - 1] == '\t')) {
            end--;
        }
        return text.substring(start, end) as String;
    }

    //! Normalizes a menu: trimmed lines, no blank lines. "Fechado" (any case)
    //! means the restaurant is closed, which we store as null.
    function cleanMenu(menu as String?) as String? {
        if (menu == null) {
            return null;
        }
        var lines = split(menu, "\n");
        var result = "";
        for (var i = 0; i < lines.size(); i++) {
            var line = trim(lines[i]);
            if (line.length() > 0) {
                result += (result.length() > 0 ? "\n" : "") + line;
            }
        }
        if (result.length() == 0 || result.toLower().equals("fechado")) {
            return null;
        }
        return result;
    }

    //! Length of a leading "Label:" (including the colon) in a dish line, or 0.
    //! "Opção: PVT com vagem" -> 6. Long prefixes aren't labels, they're food
    //! that happens to contain a colon.
    function labelLength(line as String) as Number {
        var colon = line.find(":");
        return colon != null && colon > 0 && colon <= 30 ? colon + 1 : 0;
    }

    //! Best guess of the main dish. Each campus formats menus differently:
    //!   "Arroz/feijão\nFrango assado..."            (Butantã)
    //!   "Arroz/Feijão\nSaladas: Diversas\nLasanha"  (São Carlos)
    //!   "Acompanhamentos: ...\nPrato principal: Lombo" (Piracicaba)
    //!   "Carne Louca\n...\nArroz / Feijão"           (Ribeirão Preto)
    //! So: an explicit "Prato principal:" wins; otherwise the first line that
    //! isn't rice/beans, salad or a side-dish header.
    function mainDish(menu as String) as String {
        var lines = split(menu, "\n");
        for (var i = 0; i < lines.size(); i++) {
            var lower = lines[i].toLower();
            if (lower.find("prato principal") == 0) {
                var colon = lines[i].find(":");
                return colon == null ? lines[i]
                    : trim(lines[i].substring(colon + 1, lines[i].length()) as String);
            }
        }
        for (var i = 0; i < lines.size(); i++) {
            var lower = lines[i].toLower();
            if (lower.find("arroz") == null && lower.find("salada") != 0 &&
                    lower.find("acompanhamento") != 0) {
                return lines[i];
            }
        }
        return lines[0];
    }
}
