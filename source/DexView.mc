import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class DexView extends WatchUi.View {

    enum {
        PAGE_OVERVIEW,
        PAGE_STATS,
        PAGE_ENTRY,
        NUM_PAGES
    }

    private const DATA_CACHE_MAX = 40;
    private const SPRITE_CACHE_MAX = 8;
    private const STORE_MAX = 200;
    private const DEBOUNCE_MS = 300;

    private var _currentId as Number = 1;
    private var _page as Number = PAGE_OVERVIEW;

    private var _cache as Dictionary = {};
    private var _cacheOrder as Array<Number> = [] as Array<Number>;
    private var _sprites as Dictionary = {};
    private var _spriteOrder as Array<Number> = [] as Array<Number>;

    private var _dataPendingId as Number?;
    private var _spritePendingId as Number?;
    private var _errorText as String?;
    private var _debounce as Timer.Timer;

    function initialize() {
        View.initialize();
        _debounce = new Timer.Timer();
        var last = Application.Storage.getValue("lastId");
        if (last instanceof Number && Dex.indexForId(last) >= 0) {
            _currentId = last;
        }
    }

    function onShow() as Void {
        ensureFetch();
    }

    function onHide() as Void {
        Application.Storage.setValue("lastId", _currentId);
    }

    // ---- navigation (called by DexDelegate) ----

    function nextPokemon() as Void {
        var total = Dex.totalCount();
        setPokemon(Dex.idForIndex((Dex.indexForId(_currentId) + 1) % total));
    }

    function prevPokemon() as Void {
        var total = Dex.totalCount();
        setPokemon(Dex.idForIndex((Dex.indexForId(_currentId) + total - 1) % total));
    }

    function jumpTo(id as Number) as Void {
        if (Dex.indexForId(id) >= 0) {
            setPokemon(id);
        }
    }

    function randomPokemon() as Void {
        setPokemon(Dex.idForIndex(Math.rand() % Dex.totalCount()));
    }

    function cyclePage() as Void {
        if (lookup(_currentId) == null) {
            // Nothing loaded yet: treat SELECT as retry.
            _errorText = null;
            ensureFetch();
        } else {
            _page = (_page + 1) % NUM_PAGES;
        }
        WatchUi.requestUpdate();
    }

    private function setPokemon(id as Number) as Void {
        _currentId = id;
        _errorText = null;
        WatchUi.requestUpdate();
        // Debounce so scrolling fast through the dex doesn't fire a request per click.
        _debounce.stop();
        _debounce.start(method(:onDebounceFired), DEBOUNCE_MS, false);
    }

    function onDebounceFired() as Void {
        ensureFetch();
    }

    // ---- caching ----

    private function memCache(id as Number, entry as Array) as Void {
        _cache[id] = entry;
        _cacheOrder.add(id);
        if (_cacheOrder.size() > DATA_CACHE_MAX) {
            _cache.remove(_cacheOrder[0]);
            _cacheOrder = _cacheOrder.slice(1, null);
        }
    }

    // Memory first, then the persistent store; returns null if the entry has
    // never been fetched (or was evicted everywhere).
    private function lookup(id as Number) as Array? {
        var e = _cache[id];
        if (e != null) {
            return e as Array;
        }
        var stored = Application.Storage.getValue("p" + id);
        if (Dex.isValidEntry(stored)) {
            memCache(id, stored as Array);
            return stored as Array;
        }
        return null;
    }

    // Persist so previously viewed Pokemon keep working with no connection.
    private function persistEntry(id as Number, entry as Array) as Void {
        try {
            Application.Storage.setValue("p" + id, entry as Application.PropertyValueType);
            var order = Application.Storage.getValue("storeOrder");
            if (!(order instanceof Array)) {
                order = [] as Array<Number>;
            }
            (order as Array).add(id);
            if ((order as Array).size() > STORE_MAX) {
                Application.Storage.deleteValue("p" + (order as Array)[0]);
                order = (order as Array).slice(1, null);
            }
            Application.Storage.setValue("storeOrder", order as Application.PropertyValueType);
        } catch (ex) {
            // Storage full or unavailable: the in-memory cache still works.
        }
    }

    // ---- networking ----

    // At most one data request and one sprite request in flight; when a
    // response lands we re-check whether the (possibly changed) current
    // Pokemon still needs a fetch.
    function ensureFetch() as Void {
        var id = _currentId;
        if (lookup(id) == null && _dataPendingId == null) {
            _dataPendingId = id;
            var params = {
                "query" => Dex.QUERY,
                "variables" => { "id" => id }
            };
            var options = {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            };
            Communications.makeWebRequest(Dex.GRAPHQL_URL, params, options, method(:onDataResponse));
        }
        if (_sprites[id] == null && _spritePendingId == null) {
            _spritePendingId = id;
            var size = (System.getDeviceSettings().screenWidth * 0.45).toNumber();
            Communications.makeImageRequest(
                Dex.spriteUrl(id),
                null,
                { :maxWidth => size, :maxHeight => size },
                method(:onSpriteResponse)
            );
        }
    }

    function onDataResponse(code as Number, data as Dictionary or String or Null) as Void {
        var id = _dataPendingId;
        _dataPendingId = null;
        if (id == null) {
            return;
        }
        if (code == 200 && data instanceof Dictionary) {
            var parsed = Dex.parsePokemon(data);
            if (parsed != null) {
                memCache(id, parsed);
                persistEntry(id, parsed);
            } else if (id == _currentId) {
                _errorText = "Unexpected\nresponse";
            }
        } else if (id == _currentId) {
            _errorText = Dex.errorMessage(code);
        }

        if (id == _currentId) {
            WatchUi.requestUpdate();
        } else {
            ensureFetch();
        }
    }

    function onSpriteResponse(code as Number, data as WatchUi.BitmapResource or Graphics.BitmapReference or Null) as Void {
        var id = _spritePendingId;
        _spritePendingId = null;
        if (id == null) {
            return;
        }
        if (code == 200 && data != null) {
            _sprites[id] = data;
            _spriteOrder.add(id);
            if (_spriteOrder.size() > SPRITE_CACHE_MAX) {
                _sprites.remove(_spriteOrder[0]);
                _spriteOrder = _spriteOrder.slice(1, null);
            }
        }
        // Sprite failures are non-fatal; the overview draws a placeholder.
        if (id == _currentId) {
            WatchUi.requestUpdate();
        } else {
            ensureFetch();
        }
    }

    // ---- drawing ----

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var data = lookup(_currentId);
        if (data == null) {
            drawWaiting(dc);
            return;
        }

        if (_page == PAGE_OVERVIEW) {
            drawOverview(dc, data);
        } else if (_page == PAGE_STATS) {
            drawStats(dc, data);
        } else {
            drawEntry(dc, data);
        }
        drawPageDots(dc);
    }

    private function drawNumber(dc as Dc) as Void {
        var label = Dex.formLabel(_currentId);
        if (label == null) {
            label = "#" + _currentId.format("%04d");
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * 0.07, Graphics.FONT_TINY,
            label, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawWaiting(dc as Dc) as Void {
        drawNumber(dc);
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        if (_errorText != null) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - dc.getFontHeight(Graphics.FONT_SMALL), Graphics.FONT_SMALL,
                _errorText, Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, dc.getHeight() * 0.75, Graphics.FONT_XTINY,
                "Press SELECT to retry", Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy, Graphics.FONT_SMALL, "Loading...",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    private function drawOverview(dc as Dc, data as Array) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        drawNumber(dc);

        // Long form names ("Mega Meowstic Female") need a smaller font
        var name = data[Dex.E_NAME] as String;
        var nameFont = Graphics.FONT_MEDIUM;
        if (dc.getTextWidthInPixels(name, nameFont) > w * 0.9) {
            nameFont = Graphics.FONT_SMALL;
            if (dc.getTextWidthInPixels(name, nameFont) > w * 0.9) {
                nameFont = Graphics.FONT_TINY;
            }
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.14, nameFont, name, Graphics.TEXT_JUSTIFY_CENTER);

        // Sprite (or a dashed placeholder while it downloads)
        var spriteCy = (h * 0.47).toNumber();
        var sprite = _sprites[_currentId];
        if (sprite != null) {
            var bw = (sprite as WatchUi.BitmapResource).getWidth();
            var bh = (sprite as WatchUi.BitmapResource).getHeight();
            dc.drawBitmap(cx - bw / 2, spriteCy - bh / 2, sprite as WatchUi.BitmapResource);
        } else {
            dc.setPenWidth(2);
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(cx, spriteCy, w * 0.16);
            dc.drawLine(cx - w * 0.16, spriteCy, cx + w * 0.16, spriteCy);
            dc.setPenWidth(1);
        }

        // Type badges
        var types = data[Dex.E_TYPES] as Array<String>;
        var badgeFont = Graphics.FONT_XTINY;
        var badgeH = dc.getFontHeight(badgeFont) + 4;
        var badgeY = (h * 0.68).toNumber();
        var pad = 10;
        var gap = 6;
        var totalW = 0;
        var widths = [] as Array<Number>;
        for (var i = 0; i < types.size(); i++) {
            var tw = dc.getTextWidthInPixels(types[i].toUpper(), badgeFont) + pad * 2;
            widths.add(tw);
            totalW += tw;
            if (i > 0) { totalW += gap; }
        }
        var bx = cx - totalW / 2;
        for (var i = 0; i < types.size(); i++) {
            dc.setColor(Dex.typeColor(types[i]), Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(bx, badgeY, widths[i], badgeH, badgeH / 2);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(bx + widths[i] / 2, badgeY + 2, badgeFont, types[i].toUpper(),
                Graphics.TEXT_JUSTIFY_CENTER);
            bx += widths[i] + gap;
        }

        // Height / weight (API units: decimeters and hectograms)
        var height = data[Dex.E_HEIGHT];
        var weight = data[Dex.E_WEIGHT];
        if (height instanceof Number && weight instanceof Number) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.78, Graphics.FONT_TINY,
                (height / 10.0).format("%.1f") + " m    " + (weight / 10.0).format("%.1f") + " kg",
                Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    private function drawStats(dc as Dc, data as Array) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.06, Graphics.FONT_TINY, data[Dex.E_NAME] as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        var stats = data[Dex.E_STATS] as Array<Number>;
        var font = Graphics.FONT_XTINY;
        var x0 = (w * 0.16).toNumber();
        var x1 = (w * 0.84).toNumber();
        var labelW = dc.getTextWidthInPixels("S.DEF ", font);
        var valueW = dc.getTextWidthInPixels(" 255", font);
        var barX = x0 + labelW;
        var barMaxW = x1 - valueW - barX;
        var rowH = (h * 0.083).toNumber();
        var y = (h * 0.17).toNumber();
        var total = 0;

        for (var i = 0; i < stats.size() && i < Dex.STAT_LABELS.size(); i++) {
            var v = stats[i];
            total += v;
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x0, y, font, Dex.STAT_LABELS[i], Graphics.TEXT_JUSTIFY_LEFT);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x1, y, font, v.toString(), Graphics.TEXT_JUSTIFY_RIGHT);

            var fh = dc.getFontHeight(font);
            var barH = 6;
            var barY = y + (fh - barH) / 2;
            var bw = barMaxW * v / 255;
            if (bw < 2) { bw = 2; }
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(barX, barY, barMaxW, barH, 3);
            dc.setColor(Dex.statColor(v), Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(barX, barY, bw, barH, 3);
            y += rowH;
        }

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y + rowH / 4, Graphics.FONT_TINY, "Total  " + total,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawEntry(dc as Dc, data as Array) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.06, Graphics.FONT_TINY, data[Dex.E_NAME] as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        var flavor = data[Dex.E_FLAVOR] as String;
        if (flavor.length() == 0) {
            flavor = "No dex entry available.";
        }
        var font = Graphics.FONT_XTINY;
        var lines = wrapText(dc, flavor, font, (w * 0.72).toNumber());
        var lineH = dc.getFontHeight(font);
        var y = (h * 0.20).toNumber();
        var maxY = h * 0.86 - lineH;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < lines.size(); i++) {
            if (y > maxY) {
                break;
            }
            dc.drawText(cx, y, font, lines[i], Graphics.TEXT_JUSTIFY_CENTER);
            y += lineH;
        }
    }

    private function drawPageDots(dc as Dc) as Void {
        var cx = dc.getWidth() / 2;
        var y = (dc.getHeight() * 0.93).toNumber();
        var gap = 10;
        var x = cx - gap;
        for (var i = 0; i < NUM_PAGES; i++) {
            if (i == _page) {
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 3);
            } else {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 2);
            }
            x += gap;
        }
    }

    private function wrapText(dc as Dc, text as String, font as Graphics.FontDefinition, maxWidth as Number) as Array<String> {
        var words = splitWords(text);
        var lines = [] as Array<String>;
        var line = "";
        for (var i = 0; i < words.size(); i++) {
            var candidate = (line.length() == 0) ? words[i] : line + " " + words[i];
            if (dc.getTextWidthInPixels(candidate, font) <= maxWidth) {
                line = candidate;
            } else {
                if (line.length() > 0) {
                    lines.add(line);
                }
                line = words[i];
            }
        }
        if (line.length() > 0) {
            lines.add(line);
        }
        return lines;
    }

    private function splitWords(text as String) as Array<String> {
        var words = [] as Array<String>;
        var chars = text.toCharArray();
        var start = 0;
        for (var i = 0; i <= chars.size(); i++) {
            if (i == chars.size() || chars[i] == ' ') {
                if (i > start) {
                    words.add(text.substring(start, i) as String);
                }
                start = i + 1;
            }
        }
        return words;
    }
}
