import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// One set per screen. START = done as shown. UP/DOWN = +/-5 lb (reps for bodyweight).
// Hold UP (menu) = one rep less. Rest timer runs only between working sets.
// After the working sets: the pyramid down (bonus), BACK ends it.
class StrengthView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        var s = w.currentSet();
        if (s == null) {
            if (w.testMode) {
                Ui.center(dc, 120, Graphics.FONT_SMALL, w.liftName() + " max", Ui.GREY);
                Ui.center(dc, 195, Graphics.FONT_NUMBER_HOT, w.testBest > 0 ? w.testBest.toString() : "-", Ui.GREEN);
                var d = w.testBest - w.testOld;
                Ui.center(dc, 265, Graphics.FONT_SMALL, w.testBest > 0
                    ? "was " + w.testOld + (d > 0 ? ", +" + d + " PR" : (d == 0 ? ", tied" : ", " + d))
                    : "max stays " + w.testOld, Ui.WHITE);
                Ui.center(dc, 330, Graphics.FONT_XTINY, "BACK, then Save", Ui.GREY);
                return;
            }
            Ui.center(dc, 195, Graphics.FONT_MEDIUM, "Strength done", Ui.GREEN);
            return;
        }
        if (w.testMode) {
            drawTest(dc, w, s);
            return;
        }
        Ui.center(dc, 60, Graphics.FONT_SMALL, w.liftName(), Ui.WHITE);
        var label = s[2] == 1
            ? "Set " + w.workSetNumber() + " / " + Program.WORK_SETS
            : (s[2] == 2 ? "Pyramid " + w.typeCount(2, true) + " / " + w.typeCount(2, false) + "  ·  bonus"
                : "Warm-up " + w.warmSetNumber() + " / " + w.warmSetCount());
        Ui.center(dc, 105, Graphics.FONT_SMALL, label, s[2] == 0 ? Ui.ORANGE : (s[2] == 2 ? Ui.ORANGE : Ui.GREEN));
        var kind = w.liftKind();
        Ui.center(dc, 185, Graphics.FONT_NUMBER_HOT, Ui.weightLabel(kind, s[0]), Ui.WHITE);
        Ui.center(dc, 250, Graphics.FONT_MEDIUM, (kind == Program.KIND_BW ? "" : "lb  ") + "x " + s[1], Ui.WHITE);
        Ui.center(dc, 305, Graphics.FONT_XTINY, w.liftNote(), Ui.GREY);
        Ui.center(dc, 345, Graphics.FONT_XTINY, s[2] == 2 ? "START done  BACK = end pyramid"
            : (kind == Program.KIND_BW ? "START done  UP/DN reps" : "START done  UP/DN 5 lb"), Ui.GREY);
    }

    // Max test: warm-up ladder (orange), then single attempts (green), best so far on top.
    function drawTest(dc as Graphics.Dc, w as Workout, s as Array<Number>) as Void {
        Ui.center(dc, 60, Graphics.FONT_SMALL, w.liftName() + " max", Ui.WHITE);
        var att = s[2] == 3;
        var label = att ? "Attempt " + w.attemptNumber() + (w.testBest > 0 ? "  ·  best " + w.testBest : "")
            : "Warm-up " + w.warmSetNumber() + " / " + w.warmSetCount();
        Ui.center(dc, 105, Graphics.FONT_SMALL, label, att ? Ui.GREEN : Ui.ORANGE);
        Ui.center(dc, 185, Graphics.FONT_NUMBER_HOT, s[0].toString(), Ui.WHITE);
        Ui.center(dc, 250, Graphics.FONT_MEDIUM, "lb  x " + s[1], Ui.WHITE);
        var d = s[0] - w.testOld;
        Ui.center(dc, 305, Graphics.FONT_XTINY, !att ? "Max now " + w.testOld + " lb"
            : (d > 0 ? "+" + d + " over your max" : (d == 0 ? "Your max: own it" : d + " vs your max")), Ui.GREY);
        Ui.center(dc, 345, Graphics.FONT_XTINY, att ? "START made  hold UP missed" : "START done  UP/DN 5 lb", Ui.GREY);
    }
}

class StrengthDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        var w = workout();
        if (w.currentSet() == null) {   // the max test result screen
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        var rest = w.completeSet();
        if (w.currentSet() == null && !w.testMode) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        if (rest) {
            var rv = new RestView(w.testMode ? Program.TEST_REST : Program.REST_SECS);
            WatchUi.pushView(rv, new RestDelegate(rv), WatchUi.SLIDE_UP);
        }
        WatchUi.requestUpdate();
        return true;
    }

    // BACK on a pyramid set ends the pyramid; elsewhere it goes back to Today (sets kept).
    function onBack() as Boolean {
        var w = workout();
        if (w.inPyramid()) { w.endPyramid(); }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onPreviousPage() as Boolean { return bump(1); }
    function onNextPage() as Boolean { return bump(-1); }

    function bump(dir as Number) as Boolean {
        var w = workout();
        if (w.liftKind() == Program.KIND_BW) {
            w.adjustReps(dir);
        } else {
            w.adjustWeight(5 * dir);
        }
        WatchUi.requestUpdate();
        return true;
    }

    // Hold UP: one rep less; on a max test attempt = missed.
    function onMenu() as Boolean {
        var w = workout();
        var s = w.currentSet();
        if (w.testMode && s != null && s[2] == 3) {
            if (w.missSet()) {
                var rv = new RestView(Program.TEST_REST);
                WatchUi.pushView(rv, new RestDelegate(rv), WatchUi.SLIDE_UP);
            }
            WatchUi.requestUpdate();
            return true;
        }
        w.adjustReps(-1);
        WatchUi.requestUpdate();
        return true;
    }
}

// 2:00 countdown after a working set. Buzzes at the end, START/BACK skips.
class RestView extends WatchUi.View {

    var left as Number;
    private var _timer as Timer.Timer?;

    function initialize(secs as Number) {
        View.initialize();
        left = secs;
    }

    function onShow() as Void {
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        if (_timer != null) {
            (_timer as Timer.Timer).stop();
            _timer = null;
        }
    }

    function tick() as Void {
        left -= 1;
        if (left <= 0) {
            if (Attention has :vibrate) {
                Attention.vibrate([new Attention.VibeProfile(100, 400),
                    new Attention.VibeProfile(0, 150), new Attention.VibeProfile(100, 400)]);
            }
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Ui.clear(dc);
        Ui.center(dc, 80, Graphics.FONT_SMALL, "REST", Ui.GREY);
        var mm = left / 60;
        var ss = left % 60;
        Ui.center(dc, 185, Graphics.FONT_NUMBER_HOT, mm + ":" + ss.format("%02d"), Ui.WHITE);
        var s = workout().currentSet();
        if (s != null) {
            Ui.center(dc, 275, Graphics.FONT_SMALL,
                "Next " + Ui.weightLabel(workout().liftKind(), s[0]) + " x " + s[1], Ui.GREEN);
        }
        Ui.center(dc, 340, Graphics.FONT_XTINY, "START to skip", Ui.GREY);
    }
}

class RestDelegate extends WatchUi.BehaviorDelegate {

    private var _v as RestView;

    function initialize(v as RestView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function onBack() as Boolean {
        return onSelect();
    }
}
