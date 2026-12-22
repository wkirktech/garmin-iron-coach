import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// Yoga flow: one pose per screen with its looping clip, as a guide only (user 12-22: no per-pose
// countdown or logging, you follow the video or go from memory). The recording starts when this
// screen opens, so the activity's start/stop time is the record; the top line shows the clock.
// START or DOWN = next pose, UP = back.
class YogaView extends WatchUi.View {

    private var _anim as Anim = new Anim();
    private var _timer as Timer.Timer?;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        workout().ensureRecording();
        _anim.start();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        _anim.stop();
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }

    function tick() as Void {
        WatchUi.requestUpdate();
    }

    static function clock() as String {
        var info = Activity.getActivityInfo();
        var s = (info != null && info.timerTime != null) ? (info.timerTime as Number) / 1000 : 0;
        return (s / 60) + ":" + (s % 60).format("%02d");
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        if (w.yogaDone) {
            Ui.center(dc, 150, Graphics.FONT_MEDIUM, "Namaste", Ui.GREEN);
            Ui.center(dc, 200, Graphics.FONT_SMALL, clock(), Ui.WHITE);
            Ui.center(dc, 240, Graphics.FONT_XTINY, "Yoga done. BACK to save.", Ui.GREY);
            return;
        }
        var n = Program.YOGA_FLOW.size();
        var st = Program.YOGA_FLOW[w.yogaStep] as Array;
        var pose = w.yogaPose();
        Ui.center(dc, 38, Graphics.FONT_XTINY, "YOGA  " + clock() + "  ·  " + (w.yogaStep + 1) + "/" + n, Ui.GREEN);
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
        w.yogaNext();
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
