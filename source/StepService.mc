import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// The all-day step check. Runs in the background every 5 minutes (the Connect IQ minimum),
// reads today's step count, runs Steps.check, and posts any message to your Discord webhook.
// Your phone gets the Discord notification and the watch mirrors it with a normal buzz
// (a background app can't buzz the watch by itself).
// The webhook lives in source-secrets/Secrets.mc, which is generated locally and never committed.
(:background)
class StepService extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var st = StepStore.load();
        var msg = Steps.check(st, StepStore.context());
        if (msg == null || !StepSender.configured()) {
            StepStore.save(st);
            Background.exit(null);
            return;
        }
        // Save it as pending first: if the send fails or never answers, the next check retries it.
        st["q"] = msg;
        st["qt"] = StepStore.context()["min"];
        StepStore.save(st);
        StepSender.send(msg as String, method(:onSent));
    }

    function onSent(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 || code == 204) {
            var st = StepStore.load();
            st.remove("q");
            st.remove("qt");
            StepStore.save(st);
        }
        Background.exit(null);
    }
}

// Shared by the background check and the app (test alert, walk session flag, skip-today toggle).
(:background)
module StepStore {

    const KEY = "auto";

    function load() as Dictionary {
        var v = Application.Storage.getValue(KEY);
        return (v instanceof Dictionary) ? v as Dictionary : {};
    }

    function save(st as Dictionary) as Void {
        Application.Storage.setValue(KEY, st as Dictionary<Application.PropertyKeyType, Application.PropertyValueType>);
    }

    function dayKey(g as Gregorian.Info) as Number {
        return (g.year as Number) * 400 + (g.month as Number) * 32 + (g.day as Number);
    }

    function today() as Number {
        return dayKey(Gregorian.info(Time.now(), Time.FORMAT_SHORT));
    }

    function steps() as Number {
        var s = ActivityMonitor.getInfo().steps;
        return s == null ? 0 : s as Number;
    }

    function num(key as String) as Number {
        var v = Application.Storage.getValue(key);
        return (v instanceof Number) ? v as Number : 0;
    }

    // A Walk session marks itself as recording with its start time (stale after 4 h, in case
    // the app was killed without saving).
    function sessionActive() as Boolean {
        var t = num("walkRec");
        return t > 0 && Time.now().value() - t < 4 * 3600;
    }

    // Vest-walk minutes saved today (Workout.save adds each Vest Walk).
    function vestToday() as Number {
        return num("vestDay") == today() ? num("vestMin") : 0;
    }

    function addVest(min as Number) as Void {
        Application.Storage.setValue("vestMin", vestToday() + min);
        Application.Storage.setValue("vestDay", today());
    }

    function skipToday() as Boolean {
        return num("skipDay") == today();
    }

    function context() as Dictionary {
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dow = g.day_of_week as Number;   // 1 = Sunday
        return {
            "day" => dayKey(g),
            "min" => (g.hour as Number) * 60 + (g.min as Number),
            "weekend" => dow == 1 || dow == 7,
            "steps" => steps(),
            "session" => sessionActive(),
            "skip" => skipToday(),
            "vest" => vestToday(),
            "seed" => num("walkSpm")
        };
    }
}

// Posts a message to the Discord webhook (through the phone's connection).
(:background)
module StepSender {

    function configured() as Boolean {
        return Secrets.WEBHOOK.length() > 0;
    }

    function send(msg as String, cb as Method(code as Number, data as Dictionary or String or Null) as Void) as Void {
        // ?wait=true makes Discord answer 200 + JSON instead of an empty 204
        Communications.makeWebRequest(Secrets.WEBHOOK + "?wait=true",
            { "content" => msg, "username" => "Iron Coach" },
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            cb);
    }
}
