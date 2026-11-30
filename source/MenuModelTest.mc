import Toybox.Lang;
import Toybox.Test;

//! Unit tests for the pure logic in MenuModel.
//! Run with: make test  (only compiled into test builds)

(:test)
function testParseDate(logger as Logger) as Boolean {
    Test.assertEqual(MenuModel.parseDate("30/11/2026"), 20261130);
    Test.assertEqual(MenuModel.parseDate("01/02/2027"), 20270201);
    Test.assert(MenuModel.parseDate("2026-11-30") == null);
    Test.assert(MenuModel.parseDate(null) == null);
    return true;
}

(:test)
function testParseResponse(logger as Logger) as Boolean {
    // Trimmed copy of samples/menu_6.json
    var response = {
        "message" => { "error" => false, "message" => "" },
        "meals" => [
            {
                "date" => "30/11/2026",
                "lunch" => { "menu" => "Arroz/feijão\nLinguiça acebolada", "calories" => "1025" },
                "dinner" => { "menu" => "", "calories" => null }
            },
            { "date" => "bad date" }
        ]
    };
    var days = MenuModel.parseResponse(response) as Array;
    Test.assertEqual(days.size(), 1);
    var day = days[0] as Array;
    Test.assertEqual(day[0], 20261130);
    Test.assertEqual(day[1], "Arroz/feijão\nLinguiça acebolada");
    Test.assert(day[2] == null); // empty menu = closed
    Test.assertEqual(day[3], "1025");
    Test.assert(day[4] == null);

    Test.assert(MenuModel.parseResponse("<html>500</html>") == null);
    Test.assert(MenuModel.parseResponse({ "foo" => 1 }) == null);
    return true;
}

(:test)
function testCurrentSlot(logger as Logger) as Boolean {
    var days = [[20261130], [20261201]];
    Test.assertEqual(MenuModel.currentSlot(days, 20261130, 11), 0); // lunch today
    Test.assertEqual(MenuModel.currentSlot(days, 20261130, 16), 1); // dinner today
    Test.assertEqual(MenuModel.currentSlot(days, 20261130, 22), 2); // lunch tomorrow
    Test.assertEqual(MenuModel.currentSlot(days, 20261129, 16), 0); // week not started
    Test.assert(MenuModel.currentSlot(days, 20261201, 22) == null); // week over
    return true;
}

(:test)
function testText(logger as Logger) as Boolean {
    var parts = MenuModel.split("a\nb\n\nc", "\n");
    Test.assertEqual(parts.size(), 4);
    Test.assertEqual(parts[3], "c");
    Test.assertEqual(MenuModel.mainDish("Arroz/feijão\nFrango assado\nOpção: PVT"), "Frango assado");
    Test.assertEqual(MenuModel.mainDish("Fechado"), "Fechado");
    return true;
}
