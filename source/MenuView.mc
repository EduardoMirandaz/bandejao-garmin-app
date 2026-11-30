import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Full menu screen. Opens on the meal that matters right now and lets the
//! user page through the rest of the week (lunch -> dinner -> next lunch ...).
class MenuView extends WatchUi.View {
    private var _days as Array? = null;
    private var _slot as Number? = null;
    private var _fetcher as MenuFetcher? = null;
    private var _fetching as Boolean = false;
    private var _lastCode as Number = 200;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        reload();
        if (!MenuModel.isFresh()) {
            fetch();
        }
    }

    //! Moves delta meals forward/back. Returns false at the ends of the week.
    function move(delta as Number) as Boolean {
        if (_days == null || _slot == null) {
            return false;
        }
        var next = _slot + delta;
        if (next < 0 || next >= _days.size() * 2) {
            return false;
        }
        _slot = next;
        WatchUi.requestUpdate();
        return true;
    }

    // ------------------------------------------------------------------ data

    private function reload() as Void {
        var days = MenuModel.loadDays();
        // Keep the user's position unless the data changed restaurant/week.
        if (days == null || _days == null || days.size() != _days.size()) {
            _slot = days == null ? null
                : MenuModel.currentSlot(days, MenuModel.todayKey(), MenuModel.currentHour());
        }
        _days = days;
    }

    private function fetch() as Void {
        if (_fetching) {
            return;
        }
        _fetching = true;
        _fetcher = new MenuFetcher(method(:onFetched));
        _fetcher.start(MenuModel.restaurantId());
    }

    function onFetched(code as Number, restaurant as Number, days as Array?) as Void {
        _fetching = false;
        _lastCode = code;
        if (days != null) {
            MenuModel.saveDays(restaurant, days);
        }
        reload();
        WatchUi.requestUpdate();
    }

    // -------------------------------------------------------------------- UI

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var width = dc.getWidth();
        var height = dc.getHeight();
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;

        if (_days == null || _slot == null) {
            var message = _fetching ? Rez.Strings.Loading : Rez.Strings.NoData;
            dc.drawText(width / 2, height / 2, Graphics.FONT_SMALL,
                WatchUi.loadResource(message) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var day = _days[_slot / 2] as Array;
        var meal = _slot % 2;
        var key = day[0] as Number;

        // Header: "ALMOÇO" + "30/11 · 1025 kcal"
        var top = round ? height * 12 / 100 : 4;
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        var title = WatchUi.loadResource(meal == MenuModel.LUNCH ? Rez.Strings.Lunch : Rez.Strings.Dinner) as String;
        dc.drawText(width / 2, top, Graphics.FONT_SMALL, title.toUpper(), Graphics.TEXT_JUSTIFY_CENTER);
        top += dc.getFontHeight(Graphics.FONT_SMALL);

        var subtitle = (key % 100).format("%02d") + "/" + (key / 100 % 100).format("%02d");
        var kcal = day[3 + meal];
        if (kcal != null) {
            subtitle += " · " + kcal + " " + WatchUi.loadResource(Rez.Strings.Kcal);
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, top, Graphics.FONT_XTINY, subtitle, Graphics.TEXT_JUSTIFY_CENTER);
        top += dc.getFontHeight(Graphics.FONT_XTINY) + 4;

        // Body: one dish per line, wrapped; shrink font if it doesn't fit.
        var bottom = round ? height * 90 / 100 : height - 2;
        var maxWidth = round ? width * 70 / 100 : width - 6;
        var menu = day[1 + meal];
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (menu == null) {
            dc.drawText(width / 2, (top + bottom) / 2, Graphics.FONT_TINY,
                WatchUi.loadResource(Rez.Strings.NoMenu) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawMenu(dc, menu as String, top, bottom, maxWidth);
        }

        if (_lastCode != 200 && !_fetching) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, bottom, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.Offline) as String, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    private function drawMenu(dc as Graphics.Dc, menu as String, top as Number, bottom as Number, maxWidth as Number) as Void {
        var dishes = MenuModel.split(menu, "\n");
        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var lines = [] as Array<String>;
        var font = Graphics.FONT_XTINY;
        for (var f = 0; f < fonts.size(); f++) {
            font = fonts[f];
            lines = [] as Array<String>;
            for (var i = 0; i < dishes.size(); i++) {
                lines.addAll(TextUtil.wrap(dc, dishes[i], font, maxWidth));
            }
            if (lines.size() * dc.getFontHeight(font) <= bottom - top) {
                break;
            }
        }

        var lineHeight = dc.getFontHeight(font);
        var y = top + ((bottom - top) - lines.size() * lineHeight) / 2;
        if (y < top) {
            y = top;
        }
        for (var i = 0; i < lines.size(); i++) {
            dc.drawText(dc.getWidth() / 2, y, font, lines[i], Graphics.TEXT_JUSTIFY_CENTER);
            y += lineHeight;
        }
    }
}

class MenuDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MenuView;

    function initialize(view as MenuView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        return _view.move(1);
    }

    function onPreviousPage() as Boolean {
        return _view.move(-1);
    }

    //! Tap / START: next meal, wrapping back to the first one.
    function onSelect() as Boolean {
        if (!_view.move(1)) {
            while (_view.move(-1)) {}
        }
        return true;
    }
}
