import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Yoga flow: one pose per screen with its looping clip. START or DOWN = next pose, UP = back.
// Each pose runs a YOGA_HOLD_S countdown (ring + seconds), buzzes at 0 and turns green.
// START logs the pose with the seconds held; pressing it early still advances (logged as skipped).
class YogaView extends WatchUi.View {

    private var _anim as Anim = new Anim();
    private var _timer as Timer.Timer?;
    private var _forStep as Number = -1;
    private var _startMs as Number = 0;
    private var _buzzed as Boolean = false;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        _anim.start();
        _forStep = -1;   // restart the clock when coming back to this screen
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        _anim.stop();
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }

    // Seconds on the current pose (the clock restarts whenever the pose changes).
    function held() as Number {
        var w = workout();
        if (_forStep != w.yogaStep) {
            _forStep = w.yogaStep;
            _startMs = System.getTimer();
            _buzzed = false;
        }
        return (System.getTimer() - _startMs) / 1000;
    }

    function tick() as Void {
        if (workout().yogaDone) { return; }
        if (held() >= Program.YOGA_HOLD_S && !_buzzed) {
            _buzzed = true;
            if (Attention has :vibrate) {
                Attention.vibrate([new Attention.VibeProfile(60, 300)] as Array<Attention.VibeProfile>);
            }
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        if (w.yogaDone) {
            Ui.center(dc, 170, Graphics.FONT_MEDIUM, "Namaste", Ui.GREEN);
            Ui.center(dc, 215, Graphics.FONT_XTINY, "Yoga done. BACK to save.", Ui.GREY);
            return;
        }
        var n = Program.YOGA_FLOW.size();
        var st = Program.YOGA_FLOW[w.yogaStep] as Array;
        var pose = w.yogaPose();
        var s = held();
        var ok = s >= Program.YOGA_HOLD_S;
        // countdown ring around the bezel: orange while counting, green once the pose is held
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        dc.setPenWidth(6);
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, cx - 4);
        var frac = ok ? 1.0 : s.toFloat() / Program.YOGA_HOLD_S;
        if (frac > 0) {
            dc.setColor(ok ? Ui.GREEN : Ui.ORANGE, Graphics.COLOR_TRANSPARENT);
            if (frac >= 1.0) {
                dc.drawCircle(cx, cy, cx - 4);
            } else {
                dc.drawArc(cx, cy, cx - 4, Graphics.ARC_CLOCKWISE, 90, (90 - 360 * frac).toNumber());
            }
        }
        dc.setPenWidth(1);
        Ui.center(dc, 38, Graphics.FONT_XTINY, (w.yogaStep + 1) + "/" + n + "  ·  "
            + (ok ? "held " + s + "s" : (Program.YOGA_HOLD_S - s) + "s"), ok ? Ui.GREEN : Ui.ORANGE);
        _anim.draw(dc, pose[2] as Number, 75, 56, pose[1] as String);
        Ui.center(dc, 262, Graphics.FONT_SMALL, pose[0] as String, Ui.WHITE);
        Ui.center(dc, 292, Graphics.FONT_XTINY, st[1] as String, Ui.ORANGE);
        Ui.center(dc, 318, Graphics.FONT_XTINY, pose[1] as String, Ui.GREY);
        if (w.yogaStep + 1 < n) {
            var nx = Program.YOGA_POSES[(Program.YOGA_FLOW[w.yogaStep + 1] as Array)[0] as Number] as Array;
            Ui.center(dc, 346, Graphics.FONT_XTINY, "Next: " + nx[0], Ui.GREY);
        }
    }
}

class YogaDelegate extends WatchUi.BehaviorDelegate {

    private var _view as YogaView;

    function initialize(view as YogaView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        var w = workout();
        if (w.yogaDone) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        w.yogaNext(_view.held());
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() as Boolean {
        return onSelect();
    }

    function onPreviousPage() as Boolean {
        workout().yogaBack();
        WatchUi.requestUpdate();
        return true;
    }
}
