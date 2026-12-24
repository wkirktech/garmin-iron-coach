import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Today screen row ids. Lift rows keep 0-8; the rest are shared.
module TodayRows {
    const R_MODE = 0;   const R_WHERE = 1;  const R_WARM = 2;   const R_POWER = 3;  const R_LIFT = 4;
    const R_AUX = 5;    const R_KNEE = 7;   // 6 was the finisher row (removed 12-12; :fin kept in DAYS for later)
      const R_EXIT = 8;
    const R_SESSION = 20; const R_NUDGE = 21; const R_TEST = 22;
    const R_DRILLS = 23;  const R_BANDS = 24; const R_YOGA = 25; const R_MAX = 26;
}

// Home screen: today's day + week, gym/home, and a check for each part of the session.
class TodayView extends WatchUi.View {

    var cursor as Number = 2;
    const ROW_H = 48;
    const VISIBLE = 5;

    function initialize() {
        View.initialize();
        cursor = workout().mode == Program.MODE_LIFT ? 2 : 1;
    }

    // Run Drills, Maintenance and Yoga sit on every screen (user 12-12): do them any day, and they
    // stay in sight as a reminder.
    function rowIds() as Array<Number> {
        var m = workout().mode;
        if (m == Program.MODE_LIFT) {
            var w = workout();
            var out = [TodayRows.R_MODE, TodayRows.R_WHERE, TodayRows.R_WARM, TodayRows.R_POWER] as Array<Number>;
            if (w.canTest()) { out.add(TodayRows.R_MAX); }   // monthly max test, in place of the 3x5
            if (!w.testMode) { out.add(TodayRows.R_LIFT); }
            return out.addAll([TodayRows.R_AUX, TodayRows.R_DRILLS, TodayRows.R_BANDS, TodayRows.R_YOGA, TodayRows.R_KNEE, TodayRows.R_EXIT]);
        }
        if (m == Program.MODE_WALK) {
            return [TodayRows.R_MODE, TodayRows.R_SESSION, TodayRows.R_NUDGE, TodayRows.R_TEST, TodayRows.R_DRILLS, TodayRows.R_BANDS, TodayRows.R_YOGA, TodayRows.R_KNEE, TodayRows.R_EXIT];
        }
        return [TodayRows.R_MODE, TodayRows.R_SESSION, TodayRows.R_DRILLS, TodayRows.R_BANDS, TodayRows.R_YOGA, TodayRows.R_KNEE, TodayRows.R_EXIT];
    }

    function rows() as Number {
        return rowIds().size();
    }

    function rowId(i as Number) as Number {
        return rowIds()[i];
    }

    var status as String = "";   // result of the last test alert

    function rowText(i as Number) as String {
        var w = workout();
        switch (rowId(i)) {
            case TodayRows.R_MODE: return "< " + (w.mode == Program.MODE_LIFT ? w.dayInfo()[:name] as String : w.modeName()) + " >";
            case TodayRows.R_WHERE: return w.home ? "Where: Home" : "Where: Gym";
            case TodayRows.R_WARM: return "Warm-up";
            case TodayRows.R_POWER:
                var p = w.powerMove();
                return p == null ? "Power (Jan 1)" : "Power: " + p[0];
            case TodayRows.R_LIFT: return w.liftName();
            case TodayRows.R_MAX:
                if (w.testMode) { return w.testBest > 0 ? "Max test: " + w.testBest : "Max test"; }
                if (w.testDue()) { return "Max test due"; }
                return "Max test (" + (w.today - w.lastTestDay()) + "d ago)";
            case TodayRows.R_AUX: return "Aux pairs";
            case TodayRows.R_SESSION: return w.mode == Program.MODE_WALK ? (w.isRecording() ? "Back to walk" : "Start walk") : "Workout";
            case TodayRows.R_NUDGE: return StepStore.skipToday() ? "Nudges: off today" : "Nudges: on";
            case TodayRows.R_TEST: return status.length() > 0 ? status : "Send test alert";
            case TodayRows.R_DRILLS: return "Run Drills 5 min";
            case TodayRows.R_BANDS: return "Maint: " + Program.HOME_NAMES[w.nextBands()];
            case TodayRows.R_YOGA: return "Yoga";
            case TodayRows.R_KNEE: return "Knee night " + Program.nightLetter(w.night);
            default: return w.isRecording() ? "Save & finish" : "Exit";
        }
    }

    function rowCheck(i as Number) as Boolean? {
        var w = workout();
        switch (rowId(i)) {
            case TodayRows.R_WARM: return w.warmDone;
            case TodayRows.R_POWER: return w.powerMove() == null ? null : w.powerDone;
            case TodayRows.R_LIFT: return w.strengthDone;
            case TodayRows.R_MAX: return w.testMode ? w.strengthDone : null;
            case TodayRows.R_AUX: return w.auxDone;
            case TodayRows.R_SESSION: return w.mode == Program.MODE_WALK ? null : w.homeDone;
            case TodayRows.R_DRILLS: return w.drillsDone;
            case TodayRows.R_BANDS: return w.bandsDone;
            case TodayRows.R_YOGA: return w.yogaDone;
            case TodayRows.R_KNEE: return w.kneeDone;
            default: return null;
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        var n = rows();
        if (cursor >= n) { cursor = n - 1; }
        if (w.mode == Program.MODE_YOGA) {
            Ui.center(dc, 52, Graphics.FONT_SMALL, "Morning flow", Ui.GREY);
            Ui.center(dc, 90, Graphics.FONT_MEDIUM, Program.YOGA_FLOW.size() + " poses · 20 min", Ui.WHITE);
        } else if (w.mode == Program.MODE_WALK) {
            var st = w.dailySteps();
            var g = Steps.gradeWith(st, w.vestMinutesNow());
            Ui.center(dc, 52, Graphics.FONT_SMALL, w.walkVest ? "Vest " + Steps.VEST_LB + " lb" : "Steps today", Ui.GREY);
            Ui.center(dc, 90, Graphics.FONT_MEDIUM, Steps.fmtSteps(st) + (g.equals("-") ? "" : "  ·  " + g), Ui.WHITE);
        } else if (w.mode == Program.MODE_HOME) {
            Ui.center(dc, 52, Graphics.FONT_SMALL, Program.HOME_SUBS[w.homeIdx] as String, Ui.GREY);
            Ui.center(dc, 90, Graphics.FONT_MEDIUM, w.homeSteps.size() + " sets", Ui.WHITE);
        } else if (w.testMode) {
            Ui.center(dc, 52, Graphics.FONT_SMALL, "Max test", Ui.ORANGE);
            Ui.center(dc, 90, Graphics.FONT_MEDIUM, "Max " + w.testOld + " lb", Ui.WHITE);
        } else {
            var wk = w.week == 4 ? "Dead week" : "Week " + w.week;
            Ui.center(dc, 52, Graphics.FONT_SMALL, wk, w.week == 4 ? Ui.ORANGE : Ui.GREY);
            var plan = w.liftKind() == Program.KIND_BW
                ? "3 x " + w.liftReps()
                : "3x" + w.liftReps() + " @ " + Ui.weightLabel(w.liftKind(), w.plannedWork());
            Ui.center(dc, 90, Graphics.FONT_MEDIUM, plan, Ui.WHITE);
        }

        var first = cursor - 2;
        if (first < 0) { first = 0; }
        if (first > n - VISIBLE) { first = n - VISIBLE; }
        if (first < 0) { first = 0; }
        for (var r = 0; r < VISIBLE && first + r < n; r++) {
            var i = first + r;
            var y = 145 + r * ROW_H;
            if (i == cursor) { Ui.highlight(dc, y, ROW_H - 6); }
            var c = rowCheck(i);
            var color = (i == n - 1) ? Ui.GREEN
                : (rowId(i) == TodayRows.R_POWER && c == null ? Ui.GREY
                : (rowId(i) == TodayRows.R_MAX && !w.testMode ? (w.testDue() ? Ui.ORANGE : Ui.GREY) : Ui.WHITE));
            if (c != null) {
                Ui.check(dc, 80, y, c);
                Ui.text(dc, 102, y, Graphics.FONT_SMALL, rowText(i), color, Graphics.TEXT_JUSTIFY_LEFT);
            } else {
                Ui.center(dc, y, Graphics.FONT_SMALL, rowText(i), color);
            }
        }
    }
}

class TodayDelegate extends WatchUi.BehaviorDelegate {

    private var _v as TodayView;

    function initialize(v as TodayView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onNextPage() as Boolean {
        _v.cursor = (_v.cursor + 1) % _v.rows();
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() as Boolean {
        _v.cursor = (_v.cursor + _v.rows() - 1) % _v.rows();
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() as Boolean {
        var w = workout();
        switch (_v.rowId(_v.cursor)) {
            case TodayRows.R_MODE:
                w.cycleMode();
                _v.cursor = 0;
                break;
            case TodayRows.R_WHERE: w.toggleHome(); break;
            case TodayRows.R_WARM:
                var wv = new WarmupView();
                WatchUi.pushView(wv, new WarmupDelegate(wv), WatchUi.SLIDE_LEFT);
                break;
            case TodayRows.R_POWER:
                if (w.powerMove() != null && !w.powerDone) {
                    WatchUi.pushView(new PowerView(), new PowerDelegate(), WatchUi.SLIDE_LEFT);
                }
                break;
            case TodayRows.R_LIFT:
                if (!w.strengthStarted || w.currentSet() != null) {   // reopens for the pyramid too
                    w.startStrength();
                    WatchUi.pushView(new StrengthView(), new StrengthDelegate(), WatchUi.SLIDE_LEFT);
                }
                break;
            case TodayRows.R_MAX:
                w.startTest();
                WatchUi.pushView(new StrengthView(), new StrengthDelegate(), WatchUi.SLIDE_LEFT);
                break;
            case TodayRows.R_AUX:
                if (!w.auxDone) { WatchUi.pushView(new AuxView(), new AuxDelegate(), WatchUi.SLIDE_LEFT); }
                break;
            case TodayRows.R_SESSION:
                if (w.mode == Program.MODE_WALK) {
                    var walkV = new WalkView();
                    WatchUi.pushView(walkV, new WalkDelegate(walkV), WatchUi.SLIDE_LEFT);
                } else {
                    var hv = new HomeView();
                    WatchUi.pushView(hv, new HomeDelegate(hv), WatchUi.SLIDE_LEFT);
                }
                break;
            case TodayRows.R_NUDGE: w.toggleSkipToday(); break;
            case TodayRows.R_TEST: sendTest(); break;
            case TodayRows.R_DRILLS:
            case TodayRows.R_BANDS:
                if (w.mode == Program.MODE_WALK && w.isRecording()) { break; }   // finish the walk first
                w.openAddon(_v.rowId(_v.cursor) == TodayRows.R_DRILLS ? Program.DRILLS : w.nextBands());
                var av = new HomeView();
                WatchUi.pushView(av, new HomeDelegate(av), WatchUi.SLIDE_LEFT);
                break;
            case TodayRows.R_YOGA:
                if (w.mode == Program.MODE_WALK && w.isRecording()) { break; }
                var yv = new YogaView();
                WatchUi.pushView(yv, new YogaDelegate(yv), WatchUi.SLIDE_LEFT);
                break;
            case TodayRows.R_KNEE:
                var kv = new KneeView();
                WatchUi.pushView(kv, new KneeDelegate(kv), WatchUi.SLIDE_LEFT);
                break;
            default: return onBack();
        }
        WatchUi.requestUpdate();
        return true;
    }

    // Sends a test message through the same path as the background check.
    function sendTest() as Void {
        if (!StepSender.configured()) { _v.status = "No webhook in build"; return; }
        _v.status = "Sending...";
        StepSender.send("Iron Coach test: " + Steps.fmtSteps(StepStore.steps()) + " steps today. Step alerts work.",
            method(:onTestSent));
    }

    function onTestSent(code as Number, data as Dictionary or String or Null) as Void {
        _v.status = (code == 200 || code == 204) ? "Test sent" : "Failed (" + code + ")";
        WatchUi.requestUpdate();
    }

    function onBack() as Boolean {
        if (!workout().isRecording()) {
            return false;   // nothing recorded: just exit
        }
        var m = new WatchUi.Menu2({ :title => "Workout" });
        m.addItem(new WatchUi.MenuItem("Save", "Save + next weights", :save, null));
        m.addItem(new WatchUi.MenuItem("Keep going", null, :resume, null));
        m.addItem(new WatchUi.MenuItem("Discard", "Delete this workout", :discard, null));
        WatchUi.pushView(m, new EndMenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}

class EndMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :save) {
            workout().save();
            System.exit();
        } else if (id == :discard) {
            workout().discard();
            System.exit();
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }
}
