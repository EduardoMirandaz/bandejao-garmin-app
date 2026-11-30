import Toybox.Graphics;
import Toybox.Lang;

//! Text layout helpers (Connect IQ 2.4 has no built-in word wrap).
(:glance)
module TextUtil {
    //! Greedy word wrap of a single paragraph into lines no wider than maxWidth.
    function wrap(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxWidth as Number) as Array<String> {
        var lines = [] as Array<String>;
        var words = MenuModel.split(text, " ");
        var line = "";
        for (var i = 0; i < words.size(); i++) {
            var candidate = line.length() == 0 ? words[i] : line + " " + words[i];
            if (line.length() > 0 && dc.getTextWidthInPixels(candidate, font) > maxWidth) {
                lines.add(line);
                line = words[i];
            } else {
                line = candidate;
            }
        }
        lines.add(line);
        return lines;
    }

    //! Cuts text with "…" so it fits in maxWidth.
    function ellipsize(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxWidth as Number) as String {
        if (dc.getTextWidthInPixels(text, font) <= maxWidth) {
            return text;
        }
        var length = text.length();
        while (length > 1) {
            length--;
            var candidate = text.substring(0, length) + "…";
            if (dc.getTextWidthInPixels(candidate, font) <= maxWidth) {
                return candidate;
            }
        }
        return "…";
    }
}
