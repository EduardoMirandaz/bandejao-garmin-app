import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

(:background, :glance)
class BandejaoApp extends Application.AppBase {
    //! How often the background service refreshes the menu.
    const REFRESH_INTERVAL = 6 * 3600;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        scheduleRefresh();
        var view = new MenuView();
        return [view, new MenuDelegate(view)];
    }

    (:glanceUi)
    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        scheduleRefresh();
        return [new BandejaoGlanceView()];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new BandejaoServiceDelegate()];
    }

    //! Receives what BandejaoServiceDelegate passed to Background.exit().
    function onBackgroundData(data as Application.PersistableType) as Void {
        if (data instanceof Dictionary) {
            var days = data["days"];
            var restaurant = data["rid"];
            if (days instanceof Array && restaurant instanceof Number) {
                MenuModel.saveDays(restaurant, days);
                WatchUi.requestUpdate();
            }
        }
    }

    //! The user picked another restaurant in Garmin Connect.
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }

    private function scheduleRefresh() as Void {
        if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(REFRESH_INTERVAL));
        }
    }
}
