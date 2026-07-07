import Toybox.Lang;
import Toybox.WatchUi;

class DexDelegate extends WatchUi.BehaviorDelegate {

    private var _view as DexView;

    function initialize(view as DexView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.nextPokemon();
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.prevPokemon();
        return true;
    }

    function onSelect() as Boolean {
        _view.cyclePage();
        return true;
    }

    function onMenu() as Boolean {
        var menu = new WatchUi.Menu2({:title => "Jump to"});
        menu.addItem(new WatchUi.MenuItem("Random", null, :random, {}));
        for (var i = 0; i < Dex.GENERATIONS.size(); i++) {
            var gen = Dex.GENERATIONS[i] as Array;
            menu.addItem(new WatchUi.MenuItem(
                gen[0] as String,
                "#" + (gen[1] as Number).format("%04d"),
                gen[1],
                {}
            ));
        }
        for (var i = 0; i < Dex.FORM_SECTIONS.size(); i++) {
            var sec = Dex.FORM_SECTIONS[i] as Array;
            menu.addItem(new WatchUi.MenuItem(
                sec[0] as String,
                sec[1] as String,
                sec[3],
                {}
            ));
        }
        WatchUi.pushView(menu, new JumpMenuDelegate(_view), WatchUi.SLIDE_UP);
        return true;
    }
}

class JumpMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as DexView;

    function initialize(view as DexView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :random) {
            _view.randomPokemon();
        } else if (id instanceof Number) {
            _view.jumpTo(id);
        }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
