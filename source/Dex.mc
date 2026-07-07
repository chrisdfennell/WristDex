import Toybox.Lang;
import Toybox.Graphics;

// Shared constants and pure helpers for the Pokedex.
module Dex {

    const MAX_ID = 1025;

    const GRAPHQL_URL = "https://graphql.pokeapi.co/v1beta2";

    // Single GraphQL query returning only what fits on a watch (~1 KB response,
    // versus ~250 KB for the REST /pokemon/{id} endpoint).
    const QUERY =
        "query($id:Int){ pokemon(where:{id:{_eq:$id}}){ id name height weight" +
        " pokemontypes{type{name}} pokemonstats{base_stat}" +
        " pokemonspecy{pokemonspeciesflavortexts(where:{language_id:{_eq:9}},limit:1,order_by:{version_id:desc}){flavor_text}} } }";

    const STAT_LABELS = ["HP", "ATK", "DEF", "S.ATK", "S.DEF", "SPD"];

    // A dex entry is a plain array so it can go straight into Application.Storage
    // (symbol-keyed dictionaries are not serializable).
    const E_NAME = 0;    // String
    const E_HEIGHT = 1;  // Number or null (decimeters)
    const E_WEIGHT = 2;  // Number or null (hectograms)
    const E_TYPES = 3;   // Array<String>
    const E_STATS = 4;   // Array<Number>, api order: hp atk def spa spd spe
    const E_FLAVOR = 5;  // String

    // [label, first national dex number of the generation]
    const GENERATIONS = [
        ["Gen 1 - Kanto", 1],
        ["Gen 2 - Johto", 152],
        ["Gen 3 - Hoenn", 252],
        ["Gen 4 - Sinnoh", 387],
        ["Gen 5 - Unova", 494],
        ["Gen 6 - Kalos", 650],
        ["Gen 7 - Alola", 722],
        ["Gen 8 - Galar", 810],
        ["Gen 9 - Paldea", 906]
    ];

    // Special-form sections appended after the national dex when browsing.
    // PokeAPI models forms as extra "pokemon" rows with ids > 10000; both
    // ranges below are contiguous. [menu label, menu sublabel, header label,
    // first id, last id]
    const FORM_SECTIONS = [
        ["Hisui Forms", "Legends: Arceus", "Hisui", 10229, 10244],
        ["Mega Forms", "Legends: Z-A", "Mega", 10278, 10326]
    ];

    function totalCount() as Number {
        var n = MAX_ID;
        for (var i = 0; i < FORM_SECTIONS.size(); i++) {
            var s = FORM_SECTIONS[i] as Array;
            n += (s[4] as Number) - (s[3] as Number) + 1;
        }
        return n;
    }

    // Browse position -> PokeAPI pokemon id
    function idForIndex(index as Number) as Number {
        if (index < MAX_ID) {
            return index + 1;
        }
        var i = index - MAX_ID;
        for (var s = 0; s < FORM_SECTIONS.size(); s++) {
            var sec = FORM_SECTIONS[s] as Array;
            var len = (sec[4] as Number) - (sec[3] as Number) + 1;
            if (i < len) {
                return (sec[3] as Number) + i;
            }
            i -= len;
        }
        return 1;
    }

    // PokeAPI pokemon id -> browse position, or -1 if not browsable
    function indexForId(id as Number) as Number {
        if (id >= 1 && id <= MAX_ID) {
            return id - 1;
        }
        var base = MAX_ID;
        for (var s = 0; s < FORM_SECTIONS.size(); s++) {
            var sec = FORM_SECTIONS[s] as Array;
            var start = sec[3] as Number;
            var end = sec[4] as Number;
            if (id >= start && id <= end) {
                return base + (id - start);
            }
            base += end - start + 1;
        }
        return -1;
    }

    // Header label shown instead of the dex number for special forms
    function formLabel(id as Number) as String? {
        for (var s = 0; s < FORM_SECTIONS.size(); s++) {
            var sec = FORM_SECTIONS[s] as Array;
            if (id >= (sec[3] as Number) && id <= (sec[4] as Number)) {
                return sec[2] as String;
            }
        }
        return null;
    }

    const TYPE_COLORS = {
        "normal" => 0xA8A878,
        "fire" => 0xF08030,
        "water" => 0x6890F0,
        "electric" => 0xF8D030,
        "grass" => 0x78C850,
        "ice" => 0x98D8D8,
        "fighting" => 0xC03028,
        "poison" => 0xA040A0,
        "ground" => 0xE0C068,
        "flying" => 0xA890F0,
        "psychic" => 0xF85888,
        "bug" => 0xA8B820,
        "rock" => 0xB8A038,
        "ghost" => 0x705898,
        "dragon" => 0x7038F8,
        "dark" => 0x705848,
        "steel" => 0xB8B8D0,
        "fairy" => 0xEE99AC
    };

    function spriteUrl(id as Number) as String {
        return "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/" + id + ".png";
    }

    function typeColor(name as String) as Number {
        var c = TYPE_COLORS[name];
        return (c != null) ? c as Number : 0x888888;
    }

    function statColor(value as Number) as Number {
        if (value < 50) { return 0xF34444; }
        if (value < 65) { return 0xFF7F0F; }
        if (value < 80) { return 0xFFDD57; }
        if (value < 110) { return 0xA0E515; }
        if (value < 140) { return 0x23CD5E; }
        return 0x00C2B8;
    }

    function capitalize(s as String) as String {
        if (s.length() <= 1) {
            return s.toUpper();
        }
        return s.substring(0, 1).toUpper() + s.substring(1, s.length());
    }

    // "growlithe-hisui" -> "Hisuian Growlithe", "raichu-mega-x" -> "Mega Raichu X",
    // "tapu-koko" -> "Tapu Koko". Single-letter parts are uppercased.
    function prettifyName(raw as String) as String {
        var parts = splitOn(raw, '-');
        var isMega = false;
        var isHisui = false;
        var out = "";
        for (var i = 0; i < parts.size(); i++) {
            var p = parts[i];
            if (p.equals("mega")) {
                isMega = true;
            } else if (p.equals("hisui")) {
                isHisui = true;
            } else {
                if (out.length() > 0) {
                    out += " ";
                }
                out += capitalize(p);
            }
        }
        if (isMega) {
            out = "Mega " + out;
        }
        if (isHisui) {
            out = "Hisuian " + out;
        }
        return out;
    }

    function splitOn(text as String, delim as Char) as Array<String> {
        var parts = [] as Array<String>;
        var chars = text.toCharArray();
        var start = 0;
        for (var i = 0; i <= chars.size(); i++) {
            if (i == chars.size() || chars[i] == delim) {
                if (i > start) {
                    parts.add(text.substring(start, i) as String);
                }
                start = i + 1;
            }
        }
        return parts;
    }

    // Flavor texts embed hard newlines and form feeds; flatten to spaces.
    function cleanText(s as String) as String {
        var chars = s.toCharArray();
        var out = "";
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i];
            if (c == '\n' || c == '\r' || c == 0x0C.toChar()) {
                out += " ";
            } else {
                out += c.toString();
            }
        }
        return out;
    }

    function errorMessage(code as Number) as String {
        if (code == -104) {
            return "No phone\nconnection";
        }
        if (code == -300 || code == -2) {
            return "Request\ntimed out";
        }
        return "Network error\n(" + code + ")";
    }

    // Turn a GraphQL response into the compact entry array the view renders.
    // Returns null if the response does not have the expected shape.
    function parsePokemon(resp as Dictionary) as Array? {
        var d = resp["data"];
        if (!(d instanceof Dictionary)) {
            return null;
        }
        var arr = d["pokemon"];
        if (!(arr instanceof Array) || arr.size() == 0) {
            return null;
        }
        var p = arr[0];
        if (!(p instanceof Dictionary)) {
            return null;
        }
        var name = p["name"];
        if (!(name instanceof String)) {
            return null;
        }

        var types = [] as Array<String>;
        var pt = p["pokemontypes"];
        if (pt instanceof Array) {
            for (var i = 0; i < pt.size(); i++) {
                var entry = pt[i];
                if (entry instanceof Dictionary) {
                    var t = entry["type"];
                    if (t instanceof Dictionary && t["name"] instanceof String) {
                        types.add(t["name"] as String);
                    }
                }
            }
        }

        var stats = [] as Array<Number>;
        var ps = p["pokemonstats"];
        if (ps instanceof Array) {
            for (var i = 0; i < ps.size(); i++) {
                var entry = ps[i];
                if (entry instanceof Dictionary && entry["base_stat"] instanceof Number) {
                    stats.add(entry["base_stat"] as Number);
                }
            }
        }

        var flavor = "";
        var specy = p["pokemonspecy"];
        if (specy instanceof Dictionary) {
            var fts = specy["pokemonspeciesflavortexts"];
            if (fts instanceof Array && fts.size() > 0) {
                var ft = fts[0];
                if (ft instanceof Dictionary && ft["flavor_text"] instanceof String) {
                    flavor = cleanText(ft["flavor_text"] as String);
                }
            }
        }

        return [
            prettifyName(name),
            p["height"],
            p["weight"],
            types,
            stats,
            flavor
        ];
    }

    // A value loaded back from Storage is a valid entry if it still has the
    // expected shape (guards against format changes between app versions).
    function isValidEntry(v) as Boolean {
        return v instanceof Array && v.size() == 6
            && v[E_NAME] instanceof String
            && v[E_TYPES] instanceof Array
            && v[E_STATS] instanceof Array
            && v[E_FLAVOR] instanceof String;
    }
}
