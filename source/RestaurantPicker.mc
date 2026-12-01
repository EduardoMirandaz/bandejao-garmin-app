import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Restaurants offered in the picker, grouped by campus (same order as
//! resources/settings/settings.xml). IDs come from the USP API, see docs/api.md.
module Restaurants {
    const IDS = [6, 7, 8, 9, 12, 11, 18, 14, 13, 20, 1, 5, 4, 2, 3, 19, 17, 23];

    //! Storage key for the most-recently-used restaurant ids (newest first).
    const RECENT_KEY = "recentRestaurants";

    function names() as Array<ResourceId> {
        return [
            Rez.Strings.R6, Rez.Strings.R7, Rez.Strings.R8, Rez.Strings.R9,
            Rez.Strings.R12, Rez.Strings.R11, Rez.Strings.R18, Rez.Strings.R14,
            Rez.Strings.R13, Rez.Strings.R20, Rez.Strings.R1, Rez.Strings.R5,
            Rez.Strings.R4, Rez.Strings.R2, Rez.Strings.R3, Rez.Strings.R19,
            Rez.Strings.R17, Rez.Strings.R23
        ] as Array<ResourceId>;
    }

    //! Display name of a restaurant id ("" when unknown).
    function name(id as Number) as String {
        var index = IDS.indexOf(id);
        return index < 0 ? "" : WatchUi.loadResource(names()[index]) as String;
    }

    //! Picker order: current restaurant, then recently used ones (newest
    //! first), then all the others in campus order. Unknown ids are ignored.
    function ordered(current as Number, recent as Array) as Array<Number> {
        var result = [] as Array<Number>;
        var candidates = [current] as Array;
        candidates.addAll(recent);
        candidates.addAll(IDS);
        for (var i = 0; i < candidates.size(); i++) {
            var id = candidates[i];
            if (id instanceof Number && IDS.indexOf(id) >= 0 && result.indexOf(id) < 0) {
                result.add(id);
            }
        }
        return result;
    }

    //! New recent list after choosing id: id first, without duplicates.
    function pushRecent(id as Number, recent as Array) as Array<Number> {
        var result = [id] as Array<Number>;
        for (var i = 0; i < recent.size(); i++) {
            var other = recent[i];
            if (other instanceof Number && other != id) {
                result.add(other);
            }
        }
        return result;
    }

    function recent() as Array {
        var value = Application.Storage.getValue(RECENT_KEY);
        return value instanceof Array ? value : [];
    }

    function select(id as Number) as Void {
        Application.Properties.setValue("restaurantId", id);
        Application.Storage.setValue(RECENT_KEY, pushRecent(id, recent()));
    }

    //! Opens the picker with the current and recent restaurants on top.
    function openPicker() as Void {
        var menu = new WatchUi.Menu2({ :title => Rez.Strings.RestaurantTitle });
        var labels = names();
        var ids = ordered(MenuModel.restaurantId(), recent());
        for (var i = 0; i < ids.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(labels[IDS.indexOf(ids[i])], null, ids[i], null));
        }
        WatchUi.pushView(menu, new RestaurantPickerDelegate(), WatchUi.SLIDE_UP);
    }
}

//! Saves the chosen restaurant in the same property the Garmin Connect
//! settings use, so phone and watch always agree. MenuView.onShow() then
//! sees the cache is for another restaurant and fetches the new menu.
class RestaurantPickerDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Restaurants.select(item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
