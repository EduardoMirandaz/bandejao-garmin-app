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
    Test.assertEqual(MenuModel.trim(" Lasanha à bolonhesa/  "), "Lasanha à bolonhesa");
    return true;
}

(:test)
function testCleanMenu(logger as Logger) as Boolean {
    Test.assertEqual(MenuModel.cleanMenu("Arroz/Feijão/ Arroz integral/\n\nLasanha/  "),
        "Arroz/Feijão/ Arroz integral\nLasanha");
    Test.assert(MenuModel.cleanMenu("FECHADO") == null);
    Test.assert(MenuModel.cleanMenu(" Fechado ") == null);
    Test.assert(MenuModel.cleanMenu(null) == null);
    return true;
}

(:test)
function testMainDish(logger as Logger) as Boolean {
    // Real formats from different campuses (samples from 01/12/2026)
    Test.assertEqual(MenuModel.mainDish("Arroz/feijão/arroz integral\nFrango assado\nOpção: Moussaka de PVT"),
        "Frango assado");
    Test.assertEqual(MenuModel.mainDish("Arroz/Feijão/ Arroz integral\nSaladas: Diversas\nLasanha à bolonhesa"),
        "Lasanha à bolonhesa");
    Test.assertEqual(MenuModel.mainDish("Acompanhamentos: Arroz / Feijão Preto\nPrato principal:  Lombo\nOpção Vegetariana: Lentilha"),
        "Lombo");
    Test.assertEqual(MenuModel.mainDish("Carne Louca (Coxão Duro)\nSoja à Moda Indiana\nArroz / Feijão / Integral"),
        "Carne Louca (Coxão Duro)");
    return true;
}

(:test)
function testDayLabel(logger as Logger) as Boolean {
    Test.assertEqual(MenuModel.nextDayKey(20261130), 20261201); // month change
    Test.assertEqual(MenuModel.nextDayKey(20261231), 20270101); // year change
    Test.assertEqual(MenuModel.dayLabel(20261130, 20261130), "Hoje");
    Test.assertEqual(MenuModel.dayLabel(20261201, 20261130), "Amanhã");
    Test.assertEqual(MenuModel.dayLabel(20261202, 20261130), "Qua"); // 02/12/2026 is a Wednesday
    return true;
}

(:test)
function testRestaurantOrder(logger as Logger) as Boolean {
    // current first, then recent, then the rest in campus order
    var ids = Restaurants.ordered(8, [13, 8, 999, 6]);
    Test.assertEqual(ids[0], 8);
    Test.assertEqual(ids[1], 13);
    Test.assertEqual(ids[2], 6);
    Test.assertEqual(ids[3], 7);                       // first "other" in campus order
    Test.assertEqual(ids.size(), Restaurants.IDS.size()); // no duplicates, 999 ignored

    var recent = Restaurants.pushRecent(13, [6, 13, 8]);
    Test.assertEqual(recent.size(), 3);
    Test.assertEqual(recent[0], 13);
    Test.assertEqual(recent[1], 6);
    return true;
}

(:test)
function testLabelLength(logger as Logger) as Boolean {
    Test.assertEqual(MenuModel.labelLength("Opção: PVT com vagem"), 6);
    Test.assertEqual(MenuModel.labelLength("Prato principal: Lombo"), 16);
    Test.assertEqual(MenuModel.labelLength("Frango assado"), 0);
    Test.assertEqual(MenuModel.labelLength(": nada"), 0);
    return true;
}
