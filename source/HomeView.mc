import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Home strength checklist, one set per screen.
//   Sets:     START = set done. UP/DOWN = reps you got. Hold UP = weight +/-5 lb (weighted moves).
//   Ladder:   same, reps step down each rung.
//   Burnout:  UP/DOWN = reps you got, START = log them.
//   Hold:     START = start the countdown (buzz at 0, logs itself), START again = stop early.
//   Hold max: START = start the clock, START again = stop and log the seconds.
class HomeView extends WatchUi.View {

    var reps as Number = 0;          // reps shown for the current set / burnout
    var running as Boolean = false;
    var startMs as Number = 0;
    private var _timer as Timer.Timer?;
    private var _forStep as Number = -1;
    private var _anim as Anim = new Anim();

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        _anim.start();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        _anim.stop();
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }

    function tick() as Void {
        if (!running) { return; }
        var w = workout();
        var item = w.homeItem();
        if ((item[1] as Number) == Program.HT_HOLD && elapsed() >= w.homeTarget(item)) {
            buzz();
            finishHold();
        }
        WatchUi.requestUpdate();
    }

    function elapsed() as Number {
        return (System.getTimer() - startMs) / 1000;
    }

    function finishHold() as Void {
        var s = elapsed();
        running = false;
        workout().homeNext(s);
        _forStep = -1;
    }

    // Reset the rep counter when a new step comes up.
    function sync() as Void {
        var w = workout();
        if (_forStep == w.homeStep) { return; }
        _forStep = w.homeStep;
        var item = w.homeItem();
        var t = item[1] as Number;
        if (t == Program.HT_SETS || t == Program.HT_LADDER) {
            reps = w.homeGoal();
        } else if (t == Program.HT_BURN) {
            var last = w.homeLast(item);
            reps = last > 0 ? last : 10;
        }
    }

    function buzz() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 600)] as Array<Attention.VibeProfile>);
        }
    }

    static function clock(s as Number) as String {
        return (s / 60) + ":" + (s % 60).format("%02d");
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        if (w.homeDone) {
            Ui.center(dc, 170, Graphics.FONT_MEDIUM, w.modeName() + " done", Ui.GREEN);
            Ui.center(dc, 215, Graphics.FONT_XTINY, w.addon >= 0 ? "START to go back" : "BACK to save", Ui.GREY);
            return;
        }
        sync();
        var item = w.homeItem();
        var t = item[1] as Number;
        var target = w.homeTarget(item);
        var nm = w.modeName();
        var head = (nm.find("Home ") == 0 ? nm.substring(5, nm.length()) : nm).toUpper()   // drop "Home "
            + "  ·  " + (w.homeRound() > w.homeRoundCount ? "FINISHER"
                : "R" + w.homeRound() + "/" + w.homeRoundCount);
        var media = item[8] as Number;
        if (media < 0) {
            Ui.center(dc, 50, Graphics.FONT_XTINY, head, Ui.GREEN);
            Ui.center(dc, 110, Graphics.FONT_MEDIUM, item[0] as String, Ui.WHITE);
        }

        var big = "";
        var sub = "";
        if (t == Program.HT_SETS || t == Program.HT_LADDER) {
            big = reps.toString();   // number font: digits only, weight goes on the line below
            var n = Program.homeSetCount(item, target);
            sub = (t == Program.HT_LADDER ? "Rung " : "Set ") + w.homeSetNo() + "/" + n + "  ·  goal " + w.homeGoal()
                + ((item[4] as Number) > 0 ? "  ·  " + w.homeWeight(item) + " lb" : "");
        } else if (t == Program.HT_BURN) {
            big = reps.toString();
            sub = w.homeBest(item) > 0 ? "Last " + w.homeLast(item) + "  ·  best " + w.homeBest(item) : "First try: log your max";
        } else if (t == Program.HT_HOLD) {
            var left = running ? target - elapsed() : target;
            big = clock(left < 0 ? 0 : left);
            sub = "Set " + w.homeSetNo() + "/" + item[2] + (running ? "" : "  ·  START to go");
        } else {
            big = clock(running ? elapsed() : 0);
            var best = w.homeBest(item);
            sub = (best > 0 ? "Best " + clock(best) : "First try") + (running ? "" : "  ·  START");
        }
        if (media >= 0) {
            // Clip on top; name, count and set info below it.
            Ui.center(dc, 32, Graphics.FONT_XTINY, head, Ui.GREEN);
            _anim.draw(dc, media, 105, 44, "");
            var line = item[0] + "  " + big;
            var f = dc.getTextWidthInPixels(line, Graphics.FONT_SMALL) > 300 ? Graphics.FONT_TINY : Graphics.FONT_SMALL;
            Ui.center(dc, 304, f, line, running ? Ui.ORANGE : Ui.WHITE);
            Ui.center(dc, 334, Graphics.FONT_XTINY, sub, Ui.GREY);
            return;
        }
        Ui.center(dc, 185, Graphics.FONT_NUMBER_MEDIUM, big, running ? Ui.ORANGE : Ui.WHITE);
        Ui.center(dc, 250, Graphics.FONT_XTINY, sub, Ui.GREY);
        Ui.center(dc, 280, Graphics.FONT_XTINY, item[6] as String, Ui.GREY);
        if (w.homeStep + 1 < w.homeSteps.size()) {
            var nx = w.homeItems()[w.homeSteps[w.homeStep + 1][0]] as Array;
            Ui.center(dc, 320, Graphics.FONT_XTINY, "Next: " + nx[0], Ui.GREY);
        }
    }
}

class HomeDelegate extends WatchUi.BehaviorDelegate {

    private var _v as HomeView;

    function initialize(v as HomeView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        var w = workout();
        if (w.homeDone) {
            w.closeAddon();
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        var t = w.homeItem()[1] as Number;
        if (t == Program.HT_HOLD || t == Program.HT_HOLDMAX) {
            if (_v.running) {
                _v.finishHold();
            } else {
                _v.running = true;
                _v.startMs = System.getTimer();
            }
        } else {
            w.homeNext(_v.reps);
        }
        WatchUi.requestUpdate();
        return true;
    }

    function step(delta as Number) as Boolean {
        var w = workout();
        if (w.homeDone || _v.running) { return true; }
        var item = w.homeItem();
        var t = item[1] as Number;
        var sets = t == Program.HT_SETS || t == Program.HT_LADDER;
        if (sets || t == Program.HT_BURN) {   // UP/DOWN = reps everywhere; weight is on hold UP
            _v.reps = _v.reps + delta < 0 ? 0 : _v.reps + delta;
        }
        WatchUi.requestUpdate();
        return true;
    }

    function onBack() as Boolean {
        workout().closeAddon();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onPreviousPage() as Boolean { return step(1); }
    function onNextPage() as Boolean { return step(-1); }

    // Hold UP on a weighted move: change the weight (UP/DOWN logs reps).
    function onMenu() as Boolean {
        var w = workout();
        if (w.homeDone || (w.homeItem()[4] as Number) == 0) { return false; }
        var m = new WatchUi.Menu2({ :title => "Weight " + w.homeWeight(w.homeItem()) + " lb" });
        m.addItem(new WatchUi.MenuItem("+5 lb", null, 5, null));
        m.addItem(new WatchUi.MenuItem("-5 lb", null, -5, null));
        WatchUi.pushView(m, new HomeWeightDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}

class HomeWeightDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        workout().adjustHomeWeight(item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
