import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! One-line summary in the glance loop, e.g.
//!   ALMOÇO
//!   Linguiça acebolada
//! Reads only from the cache; the background service keeps it up to date.
(:glance, :glanceUi)
class BandejaoGlanceView extends WatchUi.GlanceView {
    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_BLACK);
        dc.clear();

        var title = WatchUi.loadResource(Rez.Strings.AppName) as String;
        var detail = "--";

        var days = MenuModel.loadDays();
        if (days != null) {
            var slot = MenuModel.currentSlot(days, MenuModel.todayKey(), MenuModel.currentHour());
            if (slot != null) {
                var day = days[slot / 2] as Array;
                var meal = slot % 2;
                title = WatchUi.loadResource(meal == MenuModel.LUNCH ? Rez.Strings.Lunch : Rez.Strings.Dinner) as String;
                var menu = day[1 + meal];
                detail = menu instanceof String
                    ? MenuModel.mainDish(menu)
                    : WatchUi.loadResource(Rez.Strings.NoMenu) as String;
            }
        }

        var width = dc.getWidth();
        var half = dc.getHeight() / 2;
        var lineOffset = dc.getFontHeight(Graphics.FONT_GLANCE) / 2;
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, half - lineOffset, Graphics.FONT_GLANCE,
            TextUtil.ellipsize(dc, title.toUpper(), Graphics.FONT_GLANCE, width),
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, half + lineOffset,
            Graphics.FONT_GLANCE, TextUtil.ellipsize(dc, detail, Graphics.FONT_GLANCE, width),
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
