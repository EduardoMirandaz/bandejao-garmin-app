import Toybox.Communications;
import Toybox.Lang;

//! Fetches the weekly menu of one restaurant from the USP API.
//! Used both by the background service and by the foreground view.
(:background)
class MenuFetcher {
    private var _restaurant as Number = MenuModel.DEFAULT_RESTAURANT;
    private var _callback as Method;

    //! callback: function(code as Number, restaurant as Number, days as Array?)
    function initialize(callback as Method) {
        _callback = callback;
    }

    function start(restaurant as Number) as Void {
        _restaurant = restaurant;
        Communications.makeWebRequest(
            MenuModel.URL_BASE + restaurant,
            { "hash" => MenuModel.API_HASH },
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => {
                    "Content-Type" => Communications.REQUEST_CONTENT_TYPE_URL_ENCODED
                },
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onResponse)
        );
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        var days = null;
        if (code == 200) {
            days = MenuModel.parseResponse(data);
            if (days == null) {
                code = MenuModel.PARSE_ERROR;
            }
        }
        _callback.invoke(code, _restaurant, days);
    }
}
