import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Full menu screen. Opens on the meal that matters right now.
//! UP/DOWN (or drag) scrolls the dishes; past the end it continues to the
//! next meal (lunch -> dinner -> next day's lunch ...).
//! Tap / START reads on the same way. Long-press / MENU opens the picker.
class MenuView extends WatchUi.View {
    //! Scroll value meaning "show the last page" (used when going back a meal).
    private const SCROLL_END = -1;

    private var _days as Array? = null;
    private var _slot as Number? = null;
    private var _restaurant as Number = 0;
    private var _fetcher as MenuFetcher? = null;
    private var _fetching as Boolean = false;
    private var _lastCode as Number = 200;

    // Layout facts from the last onUpdate(), needed to handle input.
    private var _scroll as Number = 0;       // first visible menu line
    private var _lineCount as Number = 0;
    private var _visibleLines as Number = 0;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        reload();
        if (!MenuModel.isFresh()) {
            fetch();
        }
    }

    // ----------------------------------------------------------------- input

    //! Scrolls one page down (delta > 0) or up; at the edges moves to the
    //! next/previous meal. Returns false at the ends of the week.
    function scroll(delta as Number) as Boolean {
        var page = _visibleLines > 1 ? _visibleLines - 1 : 1;
        if (delta > 0 && _scroll + _visibleLines < _lineCount) {
            _scroll += page;
        } else if (delta < 0 && _scroll > 0) {
            _scroll = _scroll > page ? _scroll - page : 0;
        } else {
            return move(delta, delta < 0 ? SCROLL_END : 0);
        }
        WatchUi.requestUpdate();
        return true;
    }

    //! Moves delta meals forward/back. Returns false at the ends of the week.
    function move(delta as Number, scrollTo as Number) as Boolean {
        if (_days == null || _slot == null) {
            return false;
        }
        var next = _slot + delta;
        if (next < 0 || next >= _days.size() * 2) {
            return false;
        }
        _slot = next;
        _scroll = scrollTo;
        WatchUi.requestUpdate();
        return true;
    }

    // ------------------------------------------------------------------ data

    private function reload() as Void {
        var days = MenuModel.loadDays();
        var restaurant = MenuModel.restaurantId();
        // Keep the user's position unless the restaurant or week changed.
        if (days == null || _days == null || days.size() != _days.size() || restaurant != _restaurant) {
            _slot = days == null ? null
                : MenuModel.currentSlot(days, MenuModel.todayKey(), MenuModel.currentHour());
            _scroll = 0;
        }
        _days = days;
        _restaurant = restaurant;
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
        if (restaurant != MenuModel.restaurantId()) {
            fetch(); // user switched restaurant while this request was in flight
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
        var restaurantName = Restaurants.name(MenuModel.restaurantId());

        if (_days == null || _slot == null) {
            drawEmpty(dc, restaurantName);
            return;
        }

        var day = _days[_slot / 2] as Array;
        var meal = _slot % 2;
        var key = day[0] as Number;

        // Header: restaurant, "ALMOÇO", "Hoje · 30/11 · 1025 kcal"
        var top = round ? height * 8 / 100 : 2;
        top = drawRestaurantChip(dc, restaurantName, top) + 2;

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        var title = WatchUi.loadResource(meal == MenuModel.LUNCH ? Rez.Strings.Lunch : Rez.Strings.Dinner) as String;
        dc.drawText(width / 2, top, Graphics.FONT_SMALL, title.toUpper(), Graphics.TEXT_JUSTIFY_CENTER);
        top += dc.getFontHeight(Graphics.FONT_SMALL);

        var subtitle = MenuModel.dayLabel(key, MenuModel.todayKey()) + " · " +
            (key % 100).format("%02d") + "/" + (key / 100 % 100).format("%02d");
        var kcal = day[3 + meal];
        if (kcal == null || kcal.equals("0")) {
            subtitle += " · " + WatchUi.loadResource(Rez.Strings.KcalUnknown);
        } else {
            subtitle += " · " + kcal + " " + WatchUi.loadResource(Rez.Strings.Kcal);
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, top, Graphics.FONT_XTINY,
            TextUtil.ellipsize(dc, subtitle, Graphics.FONT_XTINY, width * 80 / 100),
            Graphics.TEXT_JUSTIFY_CENTER);
        top += dc.getFontHeight(Graphics.FONT_XTINY) + 4;

        // Body
        var bottom = round ? height * 84 / 100 : height - 12;
        var maxWidth = round ? width * 70 / 100 : width - 6;
        var menu = day[1 + meal];
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (menu == null) {
            _lineCount = 0;
            _visibleLines = 0;
            dc.drawText(width / 2, (top + bottom) / 2, Graphics.FONT_TINY,
                WatchUi.loadResource(Rez.Strings.NoMenu) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawMenu(dc, menu as String, top, bottom, maxWidth);
        }

        if (_lastCode != 200 && !_fetching) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, bottom + 2, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.Offline) as String, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    //! Restaurant name inside an outlined "chip" with a ▾, so it reads as a
    //! button (long-press opens the picker). Returns the chip's bottom y.
    private function drawRestaurantChip(dc as Graphics.Dc, name as String, top as Number) as Number {
        var font = Graphics.FONT_XTINY;
        var cx = dc.getWidth() / 2;
        var arrow = 12;
        var padX = 12;
        var label = TextUtil.ellipsize(dc, name, font, dc.getWidth() * 50 / 100);
        var textWidth = dc.getTextWidthInPixels(label, font);
        var chipWidth = textWidth + arrow + padX * 3;
        var chipHeight = dc.getFontHeight(font) + 6;
        var left = cx - chipWidth / 2;

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(left, top, chipWidth, chipHeight, chipHeight / 2);
        dc.setPenWidth(1);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var textX = left + padX;
        dc.drawText(textX, top + chipHeight / 2, font, label,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var ax = textX + textWidth + padX;
        var ay = top + chipHeight / 2 - 3;
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[ax, ay], [ax + arrow, ay], [ax + arrow / 2, ay + 7]]);

        return top + chipHeight;
    }

    private function drawEmpty(dc as Graphics.Dc, restaurantName as String) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        _lineCount = 0;
        _visibleLines = 0;

        drawRestaurantChip(dc, restaurantName, height * 20 / 100);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height / 2, Graphics.FONT_TINY,
            WatchUi.loadResource(_fetching ? Rez.Strings.Loading : Rez.Strings.NoData) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 75 / 100, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.PickHint) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Draws the visible page of dishes (one per line, word-wrapped) and a
    //! small arrow when there is more below.
    private function drawMenu(dc as Graphics.Dc, menu as String, top as Number, bottom as Number, maxWidth as Number) as Void {
        var font = Graphics.FONT_TINY;
        var lines = [] as Array<String>;
        var labelLengths = [] as Array<Number>; // chars drawn as a colored label
        var dishes = MenuModel.split(menu, "\n");
        for (var i = 0; i < dishes.size(); i++) {
            var wrapped = TextUtil.wrap(dc, dishes[i], font, maxWidth);
            var label = MenuModel.labelLength(dishes[i]);
            for (var w = 0; w < wrapped.size(); w++) {
                lines.add(wrapped[w]);
                // Only the first wrapped line holds the label; skip if it got split.
                labelLengths.add(w == 0 && label <= wrapped[w].length() ? label : 0);
            }
        }

        var lineHeight = dc.getFontHeight(font);
        _lineCount = lines.size();
        _visibleLines = (bottom - top) / lineHeight;
        var maxScroll = _lineCount > _visibleLines ? _lineCount - _visibleLines : 0;
        if (_scroll == SCROLL_END || _scroll > maxScroll) {
            _scroll = maxScroll;
        }

        var shown = _lineCount - _scroll < _visibleLines ? _lineCount - _scroll : _visibleLines;
        var y = maxScroll == 0 ? top + ((bottom - top) - shown * lineHeight) / 2 : top;
        for (var i = _scroll; i < _scroll + shown; i++) {
            drawDishLine(dc, y, font, lines[i], labelLengths[i]);
            y += lineHeight;
        }

        if (_scroll < maxScroll) {
            var cx = dc.getWidth() / 2;
            dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx - 10, bottom + 2], [cx + 10, bottom + 2], [cx, bottom + 12]]);
        }
    }

    //! One centered line; the first labelLength chars ("Opção:") in orange.
    private function drawDishLine(dc as Graphics.Dc, y as Number, font as Graphics.FontType, line as String, labelLength as Number) as Void {
        var cx = dc.getWidth() / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (labelLength == 0) {
            dc.drawText(cx, y, font, line, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var label = line.substring(0, labelLength) as String;
        var rest = line.substring(labelLength, line.length()) as String;
        var labelWidth = dc.getTextWidthInPixels(label, font);
        var x = cx - (labelWidth + dc.getTextWidthInPixels(rest, font)) / 2;
        dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, label, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + labelWidth, y, font, rest, Graphics.TEXT_JUSTIFY_LEFT);
    }
}

class MenuDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MenuView;

    function initialize(view as MenuView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    //! DOWN / swipe up: scroll, then next meal.
    function onNextPage() as Boolean {
        return _view.scroll(1);
    }

    //! UP / swipe down: scroll back, then previous meal.
    function onPreviousPage() as Boolean {
        return _view.scroll(-1);
    }

    //! Tap / START: read on (scroll down, then next meal).
    function onSelect() as Boolean {
        _view.scroll(1);
        return true;
    }

    //! Long-press / MENU / hold UP: restaurant picker.
    function onHold(event as WatchUi.ClickEvent) as Boolean {
        Restaurants.openPicker();
        return true;
    }

    function onMenu() as Boolean {
        Restaurants.openPicker();
        return true;
    }
}
