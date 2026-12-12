import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Walk / Vest Walk. START = start (then pause / resume), BACK = save menu.
// Big number = today's steps (whole day, not just this walk) and today's grade.
// Buzz every 1,000 steps with the time to the next tier; a longer buzz + tone at each tier.
// The time estimate uses this walk's pace once it has 100 steps, else the last saved walk pace.
class WalkView extends WatchUi.View {

    private var _timer as Timer.Timer?;
    private var _lastDaily as Number = -1;
    private var _lastGrade as Number = -1;
    private var _banner as String = "";
    private var _bannerAt as Number? = null;   // getTimer() when shown (compare by difference: it wraps)

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        workout().gpsOn();   // start looking for a fix before the walk starts
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
        if (!workout().isRecording()) { workout().gpsOff(); }
    }

    function tick() as Void {
        var w = workout();
        if (w.isRecording()) {
            w.walkTick();
            var daily = w.dailySteps();
            var gNow = Steps.gradeIdx(daily, w.vestMinutesNow());
            if (_lastDaily >= 0 && gNow > _lastGrade) {
                alert(Steps.gradeWith(daily, w.vestMinutesNow()) + " done!  " + nextText(daily, w.walkSpm()), true);
            } else if (_lastDaily >= 0 && Steps.crossedMilestone(_lastDaily, daily)) {
                alert(Steps.fmtSteps(daily / Steps.EVERY * Steps.EVERY) + "  ·  "
                    + nextText(daily, w.walkSpm()), false);
            }
            _lastDaily = daily;
            _lastGrade = gNow;
        }
        WatchUi.requestUpdate();
    }

    function alert(text as String, big as Boolean) as Void {
        _banner = text;
        _bannerAt = System.getTimer();
        if (Attention has :vibrate) {
            var v = big
                ? [new Attention.VibeProfile(100, 400), new Attention.VibeProfile(0, 150),
                   new Attention.VibeProfile(100, 400), new Attention.VibeProfile(0, 150),
                   new Attention.VibeProfile(100, 800)]
                : [new Attention.VibeProfile(100, 300), new Attention.VibeProfile(0, 200),
                   new Attention.VibeProfile(100, 300)];
            Attention.vibrate(v as Array<Attention.VibeProfile>);
        }
        if (big && Attention has :playTone) { Attention.playTone(Attention.TONE_SUCCESS); }
    }

    // "B 15k in 48m", "Calibrating 40/100", or "All tiers done"
    static function nextText(daily as Number, spm as Number) as String {
        var i = Steps.nextTierIdx(daily);
        if (i < 0) { return "All tiers done"; }
        var tier = Steps.TIERS[i] as Number;
        var label = Steps.gradeWith(tier, workout().vestMinutesNow()) + " " + (tier / 1000) + "k";
        if (spm <= 0) { return label + ": calibrating"; }
        return label + " in " + Steps.fmtEta(Steps.etaSec(tier - daily, spm));
    }

    function markStart() as Void {
        _lastDaily = workout().dailySteps();
        _lastGrade = Steps.gradeIdx(_lastDaily, workout().vestMinutesNow());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        var daily = w.dailySteps();
        var rec = w.isRecording();
        var head = (w.walkVest ? "VEST WALK " + Steps.VEST_LB + " LB" : "WALK")
            + (rec ? "  ·  " + HomeView.clock(w.walkSec) : "");
        Ui.center(dc, 50, Graphics.FONT_XTINY, head, Ui.GREEN);
        Ui.center(dc, 115, Graphics.FONT_NUMBER_MEDIUM, Steps.fmtSteps(daily), Ui.WHITE);
        var g = Steps.gradeWith(daily, w.vestMinutesNow());
        Ui.center(dc, 170, Graphics.FONT_SMALL, g.equals("-") ? "Below C (10k)" : "Grade " + g, Ui.GREY);

        if (!rec) {
            var q = Position.getInfo().accuracy;
            var gps = (q != null && q >= Position.QUALITY_USABLE) ? "GPS ready" : "Finding GPS...";
            Ui.center(dc, 225, Graphics.FONT_XTINY, gps, Ui.GREY);
            Ui.center(dc, 265, Graphics.FONT_SMALL, "START to walk", Ui.ORANGE);
            var spm = w.savedSpm();
            Ui.center(dc, 305, Graphics.FONT_XTINY, nextText(daily, spm > 0 ? spm : Steps.DEFAULT_SPM), Ui.GREY);
            return;
        }

        var steps = w.walkSteps.toNumber();
        var spm = w.walkSpm();
        var walkLine = "Walk " + Steps.fmtSteps(steps)
            + (steps >= Steps.CALIB_STEPS ? "  ·  " + spm + "/min" : "  ·  calib " + steps + "/" + Steps.CALIB_STEPS);
        Ui.center(dc, 215, Graphics.FONT_XTINY, walkLine, Ui.GREY);
        if (_bannerAt != null && System.getTimer() - (_bannerAt as Number) < 8000) {
            Ui.center(dc, 265, Graphics.FONT_SMALL, _banner, Ui.ORANGE);
        } else {
            Ui.center(dc, 265, Graphics.FONT_SMALL, nextText(daily, spm), Ui.WHITE);
            var i = Steps.nextTierIdx(daily);
            if (i >= 0 && i + 1 < Steps.TIERS.size() && spm > 0) {
                var t2 = Steps.TIERS[i + 1] as Number;
                Ui.center(dc, 305, Graphics.FONT_XTINY, Steps.GRADES[i + 1] + " " + (t2 / 1000) + "k in "
                    + Steps.fmtEta(Steps.etaSec(t2 - daily, spm)), Ui.GREY);
            }
        }
        if (w.walkPaused()) { Ui.center(dc, 340, Graphics.FONT_XTINY, "PAUSED  ·  START to resume", Ui.ORANGE); }
    }
}

class WalkDelegate extends WatchUi.BehaviorDelegate {

    private var _v as WalkView;

    function initialize(v as WalkView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onSelect() as Boolean {
        var w = workout();
        if (!w.isRecording()) {
            w.startWalk();
            _v.markStart();
        } else {
            w.togglePause();
        }
        WatchUi.requestUpdate();
        return true;
    }

    function onBack() as Boolean {
        if (!workout().isRecording()) { return false; }
        var m = new WatchUi.Menu2({ :title => "Walk" });
        m.addItem(new WatchUi.MenuItem("Save", "Save the walk", :save, null));
        m.addItem(new WatchUi.MenuItem("Keep going", null, :resume, null));
        m.addItem(new WatchUi.MenuItem("Discard", "Delete this walk", :discard, null));
        WatchUi.pushView(m, new EndMenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}
