import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Aux in pairs (user 12-22): pair A x3 rounds, then pair B x3. START = next exercise. No rest timer.
// Moves with a video show the animation; the rest show big text.
class AuxView extends WatchUi.View {

    private var _anim as Anim = new Anim();

    function initialize() {
        View.initialize();
    }

    function onShow() as Void { _anim.start(); }
    function onHide() as Void { _anim.stop(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        if (w.auxDone) {
            Ui.center(dc, 195, Graphics.FONT_MEDIUM, "Aux done", Ui.GREEN);
            return;
        }
        var ex = w.auxCurrent();
        var head = "AUX  ·  PAIR " + ["A", "B", "C"][w.auxPair()] + "  ·  R" + w.auxRound() + "/" + w.AUX_ROUNDS;
        var media = ex[2] as Number;
        if (media >= 0) {
            Ui.center(dc, 38, Graphics.FONT_XTINY, head, Ui.GREEN);
            _anim.draw(dc, media, 105, 58, "");
            Ui.center(dc, 318, Graphics.FONT_SMALL, ex[0] as String, Ui.WHITE);
            Ui.center(dc, 348, Graphics.FONT_XTINY, ex[1] as String, Ui.GREY);
        } else {
            Ui.center(dc, 70, Graphics.FONT_XTINY, head, Ui.GREEN);
            Ui.center(dc, 165, Graphics.FONT_MEDIUM, ex[0] as String, Ui.WHITE);
            Ui.center(dc, 225, Graphics.FONT_LARGE, ex[1] as String, Ui.WHITE);
            if (w.auxStep + 1 < w.auxTotal()) {
                Ui.center(dc, 290, Graphics.FONT_XTINY, "then " + w.auxNextMove()[0], Ui.GREY);
            }
        }
        Ui.dots(dc, 374, w.auxPairLen(), w.auxPairStep(), null);
    }
}

class AuxDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        var w = workout();
        w.auxNext();
        if (w.auxDone) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        WatchUi.requestUpdate();
        return true;
    }
}

// Power block: one jump move, a few sets, START per set, no timer (rest ~60 s on your own).
class PowerView extends WatchUi.View {

    private var _anim as Anim = new Anim();

    function initialize() {
        View.initialize();
    }

    function onShow() as Void { _anim.start(); }
    function onHide() as Void { _anim.stop(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = workout();
        Ui.clear(dc);
        var p = w.powerMove();
        if (p == null || w.powerDone) {
            Ui.center(dc, 195, Graphics.FONT_MEDIUM, p == null ? "Power: from Jan 1" : "Power done", Ui.GREEN);
            return;
        }
        Ui.center(dc, 38, Graphics.FONT_XTINY, "POWER  ·  Set " + (w.powerStep + 1) + "/" + p[1], Ui.ORANGE);
        _anim.draw(dc, p[3] as Number, 105, 58, "");
        Ui.center(dc, 318, Graphics.FONT_SMALL, p[0] as String, Ui.WHITE);
        Ui.center(dc, 348, Graphics.FONT_XTINY, p[2] as String, Ui.GREY);
        Ui.dots(dc, 374, p[1] as Number, w.powerStep, null);
    }
}

class PowerDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        var w = workout();
        if (w.powerMove() == null) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        w.powerNext();
        if (w.powerDone) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        WatchUi.requestUpdate();
        return true;
    }
}
