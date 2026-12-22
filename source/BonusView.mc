import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Bonus sets (user 12-22): pick any extra move, log as many sets as you like.
// Picker: last move first, gym machines (lift day at the gym), then the home moves.
module BonusPicker {
    function menu() as WatchUi.Menu2 {
        var w = workout();
        var m = new WatchUi.Menu2({ :title => "Bonus" });
        var order = w.bonusOrder();
        for (var k = 0; k < order.size(); k++) {
            var i = order[k];
            var b = Program.BONUS[i] as Array;
            var n = w.bonusDoneCount(i);
            m.addItem(new WatchUi.MenuItem(b[0] as String,
                (n > 0 ? n + " today  ·  " : "") + w.bonusLast(i), i, null));
        }
        return m;
    }
}

class BonusPickDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    // The set screen replaces the picker: BACK from it returns to Today, and the picker
    // reopens with the move just done on top.
    function onSelect(item as WatchUi.MenuItem) as Void {
        var v = new BonusView(item.getId() as Number);
        WatchUi.switchToView(v, new BonusDelegate(v), WatchUi.SLIDE_LEFT);
    }
}

// One move: START logs a set at the reps shown. UP/DOWN = reps. Hold UP = weight (weighted moves).
class BonusView extends WatchUi.View {

    var idx as Number;
    var reps as Number;

    function initialize(i as Number) {
        View.initialize();
        idx = i;
        reps = workout().bonusReps(i);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        var b = Program.BONUS[idx] as Array;
        Ui.clear(dc);
        Ui.center(dc, 55, Graphics.FONT_XTINY, "BONUS  ·  SET " + (w.bonusDoneCount(idx) + 1), Ui.ORANGE);
        var name = b[0] as String;
        var f = dc.getTextWidthInPixels(name, Graphics.FONT_SMALL) > 290 ? Graphics.FONT_TINY : Graphics.FONT_SMALL;
        Ui.center(dc, 100, f, name, Ui.WHITE);
        Ui.center(dc, 185, Graphics.FONT_NUMBER_HOT, reps.toString(), Ui.WHITE);
        var weighted = w.bonusWeighted(idx);
        Ui.center(dc, 250, Graphics.FONT_MEDIUM, weighted ? "reps @ " + w.bonusWeight(idx) + " lb" : "reps", Ui.WHITE);
        Ui.center(dc, 292, Graphics.FONT_XTINY, b[4] as String, Ui.GREY);
        Ui.center(dc, 322, Graphics.FONT_XTINY, w.bonusDoneCount(idx) > 0 ? w.bonusDoneCount(idx) + " sets done" : w.bonusLast(idx), Ui.GREY);
        Ui.center(dc, 350, Graphics.FONT_XTINY, weighted ? "START log  ·  hold UP weight" : "START log  ·  BACK done", Ui.GREY);
    }
}

class BonusDelegate extends WatchUi.BehaviorDelegate {

    private var _v as BonusView;

    function initialize(v as BonusView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        workout().bonusSet(_v.idx, _v.reps);
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() as Boolean { return step(1); }
    function onNextPage() as Boolean { return step(-1); }

    function step(d as Number) as Boolean {
        _v.reps = _v.reps + d < 1 ? 1 : _v.reps + d;
        WatchUi.requestUpdate();
        return true;
    }

    function onMenu() as Boolean {
        var w = workout();
        if (!w.bonusWeighted(_v.idx)) { return false; }
        var m = new WatchUi.Menu2({ :title => "Weight " + w.bonusWeight(_v.idx) + " lb" });
        var steps = [5, -5, 10, -10, 25, -25];
        for (var i = 0; i < steps.size(); i++) {
            var s = steps[i];
            m.addItem(new WatchUi.MenuItem((s > 0 ? "+" : "") + s + " lb", null, s, null));
        }
        WatchUi.pushView(m, new BonusWeightDelegate(_v.idx), WatchUi.SLIDE_UP);
        return true;
    }
}

class BonusWeightDelegate extends WatchUi.Menu2InputDelegate {

    private var _i as Number;

    function initialize(i as Number) {
        Menu2InputDelegate.initialize();
        _i = i;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        workout().adjustBonusWeight(_i, item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
