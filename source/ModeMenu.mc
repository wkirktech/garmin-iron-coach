import Toybox.Lang;
import Toybox.WatchUi;

// Mode picker (user 12-12): Strength (D1-D4 + home), Walk (walk / vest), Yoga, Run Drills, Maintenance.
// Opened from the Today screen's top row. The title shows the build so you can tell a new install landed.
module ModeMenu {

    function open() as Void {
        var w = workout();
        var m = new WatchUi.Menu2({ :title => "Iron Coach " + Program.VERSION });
        var strength = w.mode == Program.MODE_LIFT ? w.dayInfo()[:name] as String
            : (w.mode == Program.MODE_HOME && w.homeIdx < Program.BANDS_A ? w.modeName() : "D1-D4, home");
        m.addItem(new WatchUi.MenuItem("Strength", strength, :strength, null));
        m.addItem(new WatchUi.MenuItem("Walk", "Walk or vest walk", :walk, null));
        m.addItem(new WatchUi.MenuItem("Yoga", "Morning flow, 20 min", :yoga, null));
        m.addItem(new WatchUi.MenuItem("Run Drills", "5 min skips, before a run", :drills, null));
        m.addItem(new WatchUi.MenuItem("Maintenance", "Bands A / B", :maint, null));
        WatchUi.pushView(m, new ModeDelegate(1), WatchUi.SLIDE_UP);
    }

    function openStrength() as Void {
        var m = new WatchUi.Menu2({ :title => "Strength" });
        for (var d = 0; d < Program.DAYS.size(); d++) {
            var day = Program.DAYS[d] as Dictionary;
            m.addItem(new WatchUi.MenuItem(day[:name] as String, (day[:gym] as Array)[0] as String, d, null));
        }
        for (var h = 0; h < Program.BANDS_A; h++) {
            m.addItem(new WatchUi.MenuItem(Program.HOME_NAMES[h] as String, Program.HOME_SUBS[h] as String, 10 + h, null));
        }
        WatchUi.pushView(m, new ModeDelegate(2), WatchUi.SLIDE_LEFT);
    }

    function openWalk() as Void {
        var m = new WatchUi.Menu2({ :title => "Walk" });
        m.addItem(new WatchUi.MenuItem("Walk", null, :walkPlain, null));
        m.addItem(new WatchUi.MenuItem("Vest Walk", Steps.VEST_LB + " lb vest", :walkVest, null));
        WatchUi.pushView(m, new ModeDelegate(2), WatchUi.SLIDE_LEFT);
    }

    function openMaint() as Void {
        var next = workout().nextBands();
        var m = new WatchUi.Menu2({ :title => "Maintenance" });
        for (var h = Program.BANDS_A; h < Program.DRILLS; h++) {
            m.addItem(new WatchUi.MenuItem(Program.HOME_NAMES[h] as String,
                (Program.HOME_SUBS[h] as String) + (h == next ? " (next)" : ""), 10 + h, null));
        }
        WatchUi.pushView(m, new ModeDelegate(2), WatchUi.SLIDE_LEFT);
    }
}

class ModeDelegate extends WatchUi.Menu2InputDelegate {

    private var _depth as Number;   // menus to close after a pick

    function initialize(depth as Number) {
        Menu2InputDelegate.initialize();
        _depth = depth;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var w = workout();
        var id = item.getId();
        if (id == :strength) { ModeMenu.openStrength(); return; }
        if (id == :walk) { ModeMenu.openWalk(); return; }
        if (id == :maint) { ModeMenu.openMaint(); return; }
        if (id == :yoga) { w.pickYoga(); }
        else if (id == :drills) { w.setHome(Program.DRILLS); }
        else if (id == :walkPlain) { w.pickWalk(false); }
        else if (id == :walkVest) { w.pickWalk(true); }
        else if (id instanceof Number && (id as Number) >= 10) { w.setHome((id as Number) - 10); }
        else if (id instanceof Number) { w.pickLift(id as Number); }
        for (var i = 0; i < _depth; i++) { WatchUi.popView(WatchUi.SLIDE_IMMEDIATE); }
        WatchUi.requestUpdate();
    }
}
