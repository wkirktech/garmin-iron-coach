import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

var gWorkout as Workout? = null;

function workout() as Workout {
    if (gWorkout == null) {
        gWorkout = new Workout();
    }
    return gWorkout as Workout;
}

// (:background) so the 5-minute step check (StepService) can start from this class.
(:background)
class LiftCoachApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new StepService()];
    }

    function getInitialView() {
        // Opening the app once turns the all-day step check on; it then keeps running.
        if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(5 * 60));
            if (WatchUi has :showToast) {
                WatchUi.showToast("Step checks on", null);
            }
        }
        var v = new TodayView();
        return [v, new TodayDelegate(v)];
    }
}
