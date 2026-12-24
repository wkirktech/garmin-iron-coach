import Toybox.Lang;

// Daily steps: tiers, time-to-tier, and the all-day background check (walk detection, 1k alerts
// while walking, tier alerts, behind-pace nudges, end-of-day recap).
// Pure logic only, no device calls, so it is unit tested and small enough for the background
// process (which only loads code marked (:background)).
(:background)
module Steps {

    // Rebalance 12-24 (user): 10k = a solid B, big days highly rewarded. Same tiers as day_score.STEP_TIERS.
    const TIERS = [7500, 10000, 15000, 20000, 25000, 30000];
    const GRADES = ["C", "B", "A", "A+", "A++", "A+++"];
    const GOAL = 10000;           // the daily goal (B): pace line, nudges and the vest boost start here
    const EVERY = 1000;           // 1k alerts
    const CALIB_STEPS = 100;      // a walk session's own pace takes over after this many steps
    const DEFAULT_SPM = 110;      // brisk walk, until a pace has been learned
    const VEST_LB = 40;
    // Vest boost: once the day has 10k steps, vest-walk minutes raise the grade
    // 20 min = +1 grade, 30 = +2, 45+ = +3 (max A+++). Below 10k there is no grade to raise.
    const VEST_BOOST_MIN = [20, 30, 45];

    // ---- the day ----
    const DAY_START = 360;        // 6:00, minutes after midnight: pace line starts here
    const CUTOFF = 1430;          // 23:50: the day ends with the 11:59 PM nightly report (user 12-22); recap after
    const QUIET_END = 1440;       // midnight: the recap window is 23:50-24:00 (two 5-min checks); quiet before DAY_START
    const NUDGES_WEEKDAY = [690, 840, 960, 1080];            // 11:30, 14:00, 16:00, 18:00
    const NUDGES_WEEKEND = [540, 690, 840, 960, 1080];       // + 9:00 on Sat / Sun
    const NUDGE_WINDOW = 30;      // a nudge fires on the first check within 30 min of its time

    // ---- walk detection (from step-count deltas between checks) ----
    const WALK_SPM = 60;          // average over the interval: at or above this = walking
    const LEARN_SPM = 90;         // only fully-walking intervals update the learned pace
    const MAX_GAP = 20;           // minutes; a longer gap just re-baselines
    const DETECT_GAP = 30;        // minutes between "walk detected" messages
    const PENDING_MAX = 20;       // minutes an unsent message is retried
    const BAD_ZERO_AFTER = 600;   // 10:00: a 0-step reading after this is a USB / charging glitch

    function gradeFor(steps as Number) as String {
        var g = "-";
        for (var i = 0; i < TIERS.size(); i++) {
            if (steps >= (TIERS[i] as Number)) { g = GRADES[i] as String; }
        }
        return g;
    }

    function vestBoost(vestMin as Number) as Number {
        var b = 0;
        for (var i = 0; i < VEST_BOOST_MIN.size(); i++) {
            if (vestMin >= (VEST_BOOST_MIN[i] as Number)) { b = i + 1; }
        }
        return b;
    }

    // Grade index with the vest boost: -1 below 7.5k, else step tier + boost (only from 10k), capped at A+++.
    function gradeIdx(steps as Number, vestMin as Number) as Number {
        var i = -1;
        for (var t = 0; t < TIERS.size(); t++) {
            if (steps >= (TIERS[t] as Number)) { i = t; }
        }
        if (i < 0) { return -1; }
        var g = i + (steps >= GOAL ? vestBoost(vestMin) : 0);
        return g >= GRADES.size() ? GRADES.size() - 1 : g;
    }

    function gradeWith(steps as Number, vestMin as Number) as String {
        var i = gradeIdx(steps, vestMin);
        return i < 0 ? "-" : GRADES[i] as String;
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

    // "B 15k in 48m" (grade includes today's vest boost), or "all tiers done"
    function nextText(steps as Number, spm as Number, vestMin as Number) as String {
        var i = nextTierIdx(steps);
        if (i < 0 || gradeIdx(steps, vestMin) == GRADES.size() - 1) { return "all tiers done"; }
        var t = TIERS[i] as Number;
        return gradeWith(t, vestMin) + " " + fmtK(t) + " in " + fmtEta(etaSec(t - steps, spm));
    }

    // 7500 -> "7.5k", 10000 -> "10k"
    function fmtK(n as Number) as String {
        return (n / 1000) + (n % 1000 == 0 ? "" : "." + (n % 1000 / 100)) + "k";
    }

    // "grade A" or, with a vest boost, "grade A (11,200 steps + vest 32 min)"
    function gradeText(steps as Number, vestMin as Number) as String {
        var g = "grade " + gradeWith(steps, vestMin);
        return steps >= GOAL && vestBoost(vestMin) > 0
            ? g + " (" + fmtSteps(steps) + " steps + vest " + vestMin + " min)" : g;
    }

    // Steps you should have by `min` to reach the minimum (10k) by the cutoff, on a straight line.
    function paceTarget(min as Number) as Number {
        if (min <= DAY_START) { return 0; }
        if (min >= CUTOFF) { return GOAL; }
        return GOAL * (min - DAY_START) / (CUTOFF - DAY_START);
    }

    // ---- the background check ----
    // st: saved state, changed in place. Keys:
    //   "d" day key, "s" steps at last check, "t" minute of last check, "w" walking at last check,
    //   "p" learned walking pace (kept across days), "nf" nudge bitmask fired today, "r" recap sent,
    //   "wd" minute of the last walk-detected message, "g" best grade index announced today,
    //   "q" unsent message, "qt" its minute.
    // ctx: "day" day key, "min" minutes after midnight, "weekend" Boolean, "steps" today's steps,
    //   "session" true while a Walk session is recording (it does its own buzzes),
    //   "vest" vest-walk minutes saved today (grade boost),
    //   "skip" true when nudges are off for today, "seed" saved session pace (0 = none).
    // Returns the message to send now, or null. Several events in one check are joined by newlines.
    function check(st as Dictionary, ctx as Dictionary) as String? {
        var day = ctx["day"] as Number;
        var min = ctx["min"] as Number;
        var steps = ctx["steps"] as Number;
        var session = ctx["session"] as Boolean;
        var skip = ctx["skip"] as Boolean;
        var vest = ctx["vest"] instanceof Number ? ctx["vest"] as Number : 0;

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
            st["g"] = -1;
            st.remove("q");
            st.remove("qt");
        }
        // fill anything missing (first run, or a value lost from storage)
        if (!(st["nf"] instanceof Number)) { st["nf"] = 0; }
        if (!(st["wd"] instanceof Number)) { st["wd"] = -999; }
        if (!(st["r"] instanceof Boolean)) { st["r"] = false; }
        if (!(st["g"] instanceof Number)) { st["g"] = gradeIdx(steps, vest); }
        // Bad reading: the counter reads 0 while the watch is on USB / charging, and steps
        // never go down within a day. Skip this check entirely (a nudge still fires on the next
        // good check inside its 30-min window; an unsent message stays queued).
        if ((!newDay && st["s"] instanceof Number && steps < (st["s"] as Number))
                || (steps <= 0 && min >= BAD_ZERO_AFTER)) {
            return null;
        }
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

        var gi = gradeIdx(steps, vest);
        var raised = gi > (st["g"] as Number);
        st["g"] = gi > (st["g"] as Number) ? gi : st["g"];
        if (awake && prevSteps >= 0) {
            if (raised) {
                // a new step tier, or a vest walk that lifted the grade
                lines.add(vestBoost(vest) == 0 || steps < GOAL
                    ? fmtSteps(steps) + "! Grade " + gradeWith(steps, vest) + " done. " + upper(nextText(steps, pace, vest))
                    : upper(gradeText(steps, vest)) + "! " + upper(nextText(steps, pace, vest)));
            } else if (!session && (walking || wasWalking) && crossedMilestone(prevSteps, steps)) {
                lines.add(fmtSteps(steps / EVERY * EVERY) + " steps. " + upper(nextText(steps, pace, vest)));
            } else if (!session && !skip && walking && !wasWalking
                    && min - (st["wd"] as Number) >= DETECT_GAP && min < CUTOFF) {
                lines.add("Walk detected. " + fmtSteps(steps) + " today, " + nextText(steps, pace, vest) + ".");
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
                var left = GOAL - steps;
                lines.add(fmtClock(cp) + ": " + fmtSteps(steps) + " steps, " + fmtSteps(gap) + " behind pace ("
                    + fmtEta(etaSec(gap, pace)) + " walk). 10k by midnight needs " + fmtEta(etaSec(left, pace)) + ".");
            }
        }

        // end-of-day recap, once
        if (min >= CUTOFF && min < QUIET_END && st["r"] != true) {
            st["r"] = true;
            lines.add(steps < GOAL
                ? "Day done: " + fmtSteps(steps) + " steps" + (gradeIdx(steps, vest) >= 0 ? " (grade C)" : "") + ", " + fmtSteps(GOAL - steps) + " short of B (10k)."
                : (vestBoost(vest) > 0 ? "Day done: " + gradeText(steps, vest) + "."
                    : "Day done: " + fmtSteps(steps) + " steps, grade " + gradeWith(steps, vest) + "."));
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
