import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Home screen: today's day + week, gym/home, and a check for each part of the session.
class TodayView extends WatchUi.View {

    var cursor as Number = 2;
    const LIFT_ROWS = 9;
    const ROW_H = 48;
    const VISIBLE = 5;

    function initialize() {
        View.initialize();
        cursor = workout().mode == Program.MODE_LIFT ? 2 : 1;
    }

    // Lift days have 9 rows; yoga and home have 4: mode, session, knee night, save/exit.
    // Walk has 6: mode, walk, nudges today, test alert, knee night, save/exit.
    function rows() as Number {
        var m = workout().mode;
        return m == Program.MODE_LIFT ? LIFT_ROWS : (m == Program.MODE_WALK ? 6 : 4);
    }

    // Walk rows 2 and 3 sit between the session row and the knee row.
    static function walkRow(i as Number) as Number {
        if (workout().mode != Program.MODE_WALK || i < 2) { return i; }
        if (i == 2) { return 10; }   // nudges toggle
        if (i == 3) { return 11; }   // test alert
        return i - 2;                // 4 -> knee (2), 5 -> exit (3)
    }

    var status as String = "";   // result of the last test alert

    function rowText(i as Number) as String {
        var w = workout();
        if (w.mode != Program.MODE_LIFT) {
            switch (walkRow(i)) {
                case 10: return StepStore.skipToday() ? "Nudges: off today" : "Nudges: on";
                case 11: return status.length() > 0 ? status : "Send test alert";
                case 0: return "< " + w.modeName() + " >";
                case 1: return w.mode == Program.MODE_YOGA ? "Yoga flow"
                    : (w.mode == Program.MODE_WALK ? (w.isRecording() ? "Back to walk" : "Start walk") : "Workout");
                case 2: return "Knee night " + Program.nightLetter(w.night);
                default: return w.isRecording() ? "Save & finish" : "Exit";
            }
        }
        switch (i) {
            case 0: return "< " + w.dayInfo()[:name] + " >";
            case 1: return w.home ? "Where: Home" : "Where: Gym";
            case 2: return "Warm-up";
            case 3:
                var p = w.powerMove();
                return p == null ? "Power (Jan 1)" : "Power: " + p[0];
            case 4: return w.liftName();
            case 5: return "Aux circuit";
            case 6: return "Finisher (bonus)";
            case 7: return "Knee night " + Program.nightLetter(w.night);
            default: return w.isRecording() ? "Save & finish" : "Exit";
        }
    }

    function rowCheck(i as Number) as Boolean? {
        var w = workout();
        if (w.mode != Program.MODE_LIFT) {
            switch (walkRow(i)) {
                case 1: return w.mode == Program.MODE_YOGA ? w.yogaDone
                    : (w.mode == Program.MODE_WALK ? null : w.homeDone);
                case 2: return w.kneeDone;
                default: return null;
            }
        }
        switch (i) {
            case 2: return w.warmDone;
            case 3: return w.powerMove() == null ? null : w.powerDone;
            case 4: return w.strengthDone;
            case 5: return w.auxDone;
            case 6: return w.finDone;
            case 7: return w.kneeDone;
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
                : (w.mode == Program.MODE_LIFT && i == 3 && c == null ? Ui.GREY : Ui.WHITE);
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
        if (w.mode != Program.MODE_LIFT) {
            switch (TodayView.walkRow(_v.cursor)) {
                case 10: w.toggleSkipToday(); break;
                case 11: sendTest(); break;
                case 0:
                    w.cycleMode();
                    if (w.mode == Program.MODE_LIFT) { _v.cursor = 0; }
                    break;
                case 1:
                    if (w.mode == Program.MODE_YOGA) {
                        WatchUi.pushView(new YogaView(), new YogaDelegate(), WatchUi.SLIDE_LEFT);
                    } else if (w.mode == Program.MODE_WALK) {
                        var walkV = new WalkView();
                        WatchUi.pushView(walkV, new WalkDelegate(walkV), WatchUi.SLIDE_LEFT);
                    } else {
                        var hv = new HomeView();
                        WatchUi.pushView(hv, new HomeDelegate(hv), WatchUi.SLIDE_LEFT);
                    }
                    break;
                case 2:
                    var kv2 = new KneeView();
                    WatchUi.pushView(kv2, new KneeDelegate(kv2), WatchUi.SLIDE_LEFT);
                    break;
                default: return onBack();
            }
            WatchUi.requestUpdate();
            return true;
        }
        switch (_v.cursor) {
            case 0: w.cycleMode(); break;
            case 1: w.toggleHome(); break;
            case 2:
                var wv = new WarmupView();
                WatchUi.pushView(wv, new WarmupDelegate(wv), WatchUi.SLIDE_LEFT);
                break;
            case 3:
                if (w.powerMove() != null && !w.powerDone) {
                    WatchUi.pushView(new PowerView(), new PowerDelegate(), WatchUi.SLIDE_LEFT);
                }
                break;
            case 4:
                if (!w.strengthDone) {
                    w.startStrength();
                    WatchUi.pushView(new StrengthView(), new StrengthDelegate(), WatchUi.SLIDE_LEFT);
                }
                break;
            case 5:
                if (!w.auxDone) {
                    WatchUi.pushView(new AuxView(), new AuxDelegate(), WatchUi.SLIDE_LEFT);
                }
                break;
            case 6: w.finDone = !w.finDone; break;
            case 7:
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
