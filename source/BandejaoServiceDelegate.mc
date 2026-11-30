import Toybox.Background;
import Toybox.Lang;
import Toybox.System;

//! Runs periodically in the background (see BandejaoApp.scheduleRefresh)
//! and hands the fetched menu to the app via Background.exit().
(:background)
class BandejaoServiceDelegate extends System.ServiceDelegate {
    private var _fetcher as MenuFetcher?;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        _fetcher = new MenuFetcher(method(:onFetched));
        _fetcher.start(MenuModel.restaurantId());
    }

    function onFetched(code as Number, restaurant as Number, days as Array?) as Void {
        try {
            Background.exit({ "code" => code, "rid" => restaurant, "days" => days });
        } catch (e) {
            // Payload too large: let the foreground fetch it when opened.
            Background.exit({ "code" => code, "rid" => restaurant, "days" => null });
        }
    }
}
