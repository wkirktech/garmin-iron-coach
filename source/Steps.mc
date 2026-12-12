import Toybox.Lang;

// Daily steps: tiers, time-to-tier, and the all-day background check (walk detection, 1k alerts
// while walking, tier alerts, behind-pace nudges, end-of-day recap).
// Pure logic only, no device calls, so it is unit tested and small enough for the background
// process (which only loads code marked (:background)).
(:background)
module Steps {

    const TIERS = [10000, 15000, 20000, 25000, 30000];
    const GRADES = ["C", "B", "A", "A+", "A+++"];   // C = the daily minimum
    const EVERY = 1000;           // 1k alerts
    const CALIB_STEPS = 100;      // a walk session's own pace takes over after this many steps
    const DEFAULT_SPM = 110;      // brisk walk, until a pace has been learned
    const VEST_LB = 40;

    // ---- the day ----
    const DAY_START = 360;        // 6:00, minutes after midnight: pace line starts here
    const CUTOFF = 1260;          // 21:00: the minimum should be done by now; recap after
    const QUIET_END = 1380;       // 23:00: nothing is sent after this, or before DAY_START
    const NUDGES_WEEKDAY = [690, 840, 960, 1080];            // 11:30, 14:00, 16:00, 18:00
    const NUDGES_WEEKEND = [540, 690, 840, 960, 1080];       // + 9:00 on Sat / Sun
    const NUDGE_WINDOW = 30;      // a nudge fires on the first check within 30 min of its time

    // ---- walk detection (from step-count deltas between checks) ----
    const WALK_SPM = 60;          // average over the interval: at or above this = walking
    const LEARN_SPM = 90;         // only fully-walking intervals update the learned pace
    const MAX_GAP = 20;           // minutes; a longer gap just re-baselines
    const DETECT_GAP = 30;        // minutes between "walk detected" messages
    const PENDING_MAX = 20;       // minutes an unsent message is retried

    function gradeFor(steps as Number) as String {
        var g = "-";
        for (var i = 0; i < TIERS.size(); i++) {
            if (steps >= (TIERS[i] as Number)) { g = GRADES[i] as String; }
        }
        return g;
    }

    // Index of the next tier not yet reached, or -1 when all are done.
    function nextTierIdx(steps as Number) as Number {
        for (var i = 0; i < TIERS.size(); i++) {
            if (steps < (TIERS[i] as Number)) { return i; }
        }
        return -1;
    }

    function crossedMilestone(prev as Number, now as Number) as Boolean {
        return now / EVERY > prev / EVERY;
    }

    function crossedTier(prev as Number, now as Number) as Boolean {
        return nextTierIdx(prev) != nextTierIdx(now);
    }

    // Pace for a walk session: its own once it has CALIB_STEPS, else the saved pace (0 = none yet).
    function paceSpm(walkSteps as Number, movingSec as Number, savedSpm as Number) as Number {
        if (walkSteps >= CALIB_STEPS && movingSec > 0) { return walkSteps * 60 / movingSec; }
        return savedSpm;
    }

    function etaSec(steps as Number, spm as Number) as Number {
        return spm > 0 ? (steps * 60 + spm - 1) / spm : 0;
    }

    // 900 -> "15m", 4800 -> "1:20"
    function fmtEta(sec as Number) as String {
        var m = (sec + 59) / 60;
        return m < 60 ? m + "m" : (m / 60) + ":" + (m % 60).format("%02d");
    }

    // 12345 -> "12,345"
    function fmtSteps(n as Number) as String {
        return n < 1000 ? n.toString() : (n / 1000) + "," + (n % 1000).format("%03d");
    }

    // 840 -> "2:00 PM"
    function fmtClock(min as Number) as String {
        var h = min / 60;
        var h12 = h % 12 == 0 ? 12 : h % 12;
        return h12 + ":" + (min % 60).format("%02d") + (h < 12 ? " AM" : " PM");
    }

    // "B 15k in 48m", or "all tiers done"
    function nextText(steps as Number, spm as Number) as String {
        var i = nextTierIdx(steps);
        if (i < 0) { return "all tiers done"; }
        var t = TIERS[i] as Number;
        return GRADES[i] + " " + (t / 1000) + "k in " + fmtEta(etaSec(t - steps, spm));
    }

    // Steps you should have by `min` to reach the minimum (10k) by the cutoff, on a straight line.
    function paceTarget(min as Number) as Number {
        if (min <= DAY_START) { return 0; }
        if (min >= CUTOFF) { return TIERS[0] as Number; }
        return (TIERS[0] as Number) * (min - DAY_START) / (CUTOFF - DAY_START);
    }

    // ---- the background check ----
    // st: saved state, changed in place. Keys:
    //   "d" day key, "s" steps at last check, "t" minute of last check, "w" walking at last check,
    //   "p" learned walking pace (kept across days), "nf" nudge bitmask fired today, "r" recap sent,
    //   "wd" minute of the last walk-detected message, "q" unsent message, "qt" its minute.
    // ctx: "day" day key, "min" minutes after midnight, "weekend" Boolean, "steps" today's steps,
    //   "session" true while a Walk session is recording (it does its own buzzes),
    //   "skip" true when nudges are off for today, "seed" saved session pace (0 = none).
    // Returns the message to send now, or null. Several events in one check are joined by newlines.
    function check(st as Dictionary, ctx as Dictionary) as String? {
        var day = ctx["day"] as Number;
        var min = ctx["min"] as Number;
        var steps = ctx["steps"] as Number;
        var session = ctx["session"] as Boolean;
        var skip = ctx["skip"] as Boolean;

        if (!(st["p"] instanceof Number) || (st["p"] as Number) <= 0) {
            var seed = ctx["seed"] as Number;
            st["p"] = seed > 0 ? seed : 0;
        }
        var newDay = !(st["d"] instanceof Number) || (st["d"] as Number) != day;
        if (newDay) {
            st["d"] = day;
            st["nf"] = 0;
            st["r"] = false;
            st["w"] = false;
            st["wd"] = -999;
            st.remove("q");
            st.remove("qt");
        }
        // fill anything missing (first run, or a value lost from storage)
        if (!(st["nf"] instanceof Number)) { st["nf"] = 0; }
        if (!(st["wd"] instanceof Number)) { st["wd"] = -999; }
        if (!(st["r"] instanceof Boolean)) { st["r"] = false; }
        var lines = [] as Array<String>;

        // retry a message the last check couldn't send
        if (st["q"] instanceof String && st["qt"] instanceof Number
                && min - (st["qt"] as Number) <= PENDING_MAX && min >= (st["qt"] as Number)) {
            lines.add(st["q"] as String);
        }
        st.remove("q");
        st.remove("qt");

        var prevSteps = (!newDay && st["s"] instanceof Number) ? st["s"] as Number : -1;
        var prevMin = (!newDay && st["t"] instanceof Number) ? st["t"] as Number : -1;
        var wasWalking = st["w"] == true;
        var walking = false;
        var dt = min - prevMin;
        if (prevSteps >= 0 && dt > 0 && dt <= MAX_GAP && steps >= prevSteps) {
            var spm = (steps - prevSteps) / dt;
            walking = spm >= WALK_SPM;
            if (spm >= LEARN_SPM && spm <= 180) {
                var p = st["p"] as Number;
                st["p"] = p > 0 ? (p * 3 + spm) / 4 : spm;
            }
        }
        st["s"] = steps;
        st["t"] = min;
        st["w"] = walking;

        var pace = st["p"] as Number;
        if (pace <= 0) { pace = DEFAULT_SPM; }
        var awake = min >= DAY_START && min < QUIET_END;

        if (awake && prevSteps >= 0) {
            if (crossedTier(prevSteps, steps)) {
                lines.add(fmtSteps(steps) + "! Grade " + gradeFor(steps) + " done. " + upper(nextText(steps, pace)));
            } else if (!session && (walking || wasWalking) && crossedMilestone(prevSteps, steps)) {
                lines.add(fmtSteps(steps / EVERY * EVERY) + " steps. " + upper(nextText(steps, pace)));
            } else if (!session && !skip && walking && !wasWalking
                    && min - (st["wd"] as Number) >= DETECT_GAP && min < CUTOFF) {
                lines.add("Walk detected. " + fmtSteps(steps) + " today, " + nextText(steps, pace) + ".");
                st["wd"] = min;
            }
        }

        // behind-pace nudges (only when behind; each checkpoint once a day)
        var cps = (ctx["weekend"] as Boolean) ? NUDGES_WEEKEND : NUDGES_WEEKDAY;
        for (var i = 0; i < cps.size(); i++) {
            var cp = cps[i] as Number;
            var bit = 1 << i;
            if (((st["nf"] as Number) & bit) != 0 || min < cp || min >= cp + NUDGE_WINDOW) { continue; }
            st["nf"] = (st["nf"] as Number) | bit;
            var target = paceTarget(cp);
            if (!skip && !session && steps < target) {
                var gap = target - steps;
                var left = (TIERS[0] as Number) - steps;
                lines.add(fmtClock(cp) + ": " + fmtSteps(steps) + " steps, " + fmtSteps(gap) + " behind pace ("
                    + fmtEta(etaSec(gap, pace)) + " walk). 10k by 9 PM needs " + fmtEta(etaSec(left, pace)) + ".");
            }
        }

        // end-of-day recap, once
        if (min >= CUTOFF && min < QUIET_END && st["r"] != true) {
            st["r"] = true;
            var g = gradeFor(steps);
            lines.add(g.equals("-")
                ? "Day done: " + fmtSteps(steps) + " steps, " + fmtSteps((TIERS[0] as Number) - steps) + " short of C (10k)."
                : "Day done: " + fmtSteps(steps) + " steps, grade " + g + ".");
        }

        if (lines.size() == 0) { return null; }
        var msg = lines[0];
        for (var j = 1; j < lines.size(); j++) { msg += "\n" + lines[j]; }
        return msg;
    }

    function upper(s as String) as String {
        return s.length() == 0 ? s : s.substring(0, 1).toUpper() + s.substring(1, s.length());
    }
}
