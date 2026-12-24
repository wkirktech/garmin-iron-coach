import Toybox.Lang;
import Toybox.Test;

// Build with -t, run with monkeydo /t.

(:test)
function warmupsForHeavyBar(logger as Logger) as Boolean {
    var w = Program.warmupSets(Program.KIND_BAR, 205);   // 45x5, 125x5, 165x3
    return w.size() == 3 && w[0][0] == 45 && w[1][0] == 125 && w[2][0] == 165 && w[2][1] == 3;
}

(:test)
function warmupsForLightBar(logger as Logger) as Boolean {
    var w = Program.warmupSets(Program.KIND_BAR, 85);    // 45x5 only (60% = 50 is too close)
    return w.size() == 1 && w[0][0] == 45;
}

(:test)
function warmupsForKettlebellAndBodyweight(logger as Logger) as Boolean {
    var kb = Program.warmupSets(Program.KIND_KB, 35);    // one set at 20
    var bw = Program.warmupSets(Program.KIND_BW, 0);
    return kb.size() == 1 && kb[0][0] == 20 && bw.size() == 0;
}

(:test)
function weekCycleHasDeadWeek(logger as Logger) as Boolean {
    return Program.weekOf(0) == 1 && Program.weekOf(4) == 2 && Program.weekOf(11) == 3
        && Program.weekOf(12) == 1 && Program.weekOf(16) == 2
        && Program.suggestedDay(0) == 2 && Program.suggestedDay(1) == 3 && Program.suggestedDay(2) == 0;
}

(:test)
function deadWeekIsLighter(logger as Logger) as Boolean {
    return Program.plannedWeight(Program.KIND_BAR, 135, 4) == 80
        && Program.plannedWeight(Program.KIND_BAR, 65, 4) == 45
        && Program.plannedWeight(Program.KIND_BAR, 135, 2) == 135;
}

(:test)
function progression(logger as Logger) as Boolean {
    var up = Program.nextBase(135, 10, 1, 135, true) == 145;      // all sets hit
    var hold = Program.nextBase(135, 10, 1, 135, false) == 135;   // missed reps
    var drop = Program.nextBase(135, 10, 2, 125, true) == 125;    // lowered the weight
    var dead = Program.nextBase(135, 10, 4, 80, true) == 135;     // dead week: no change
    return up && hold && drop && dead;
}

(:test)
function kneeNightsMatchCalendar(logger as Logger) as Boolean {
    // Dec 10 = A, Dec 11 = B, Dec 12 = C, Dec 13 = A, Dec 30 = C
    var e = Program.KNEE_EPOCH_DAY;
    return Program.kneeNight(e) == 0 && Program.kneeNight(e + 1) == 1
        && Program.kneeNight(e + 2) == 2 && Program.kneeNight(e + 3) == 0
        && Program.kneeNight(e + 20) == 2 && Program.kneeNight(e - 1) == 2;
}

(:test)
function kneeLevelsAndPowerGate(logger as Logger) as Boolean {
    var baseA = Program.kneeMoves(0, false);
    var advC = Program.kneeMoves(2, true);
    var locked = Program.powerMove(0, Program.POWER_START_DAY - 1) == null;
    var easy = Program.powerMove(2, Program.POWER_START_DAY) as Array;
    var full = Program.powerMove(2, Program.POWER_PHASE2_DAY) as Array;
    return baseA.size() == 4 && advC.size() == 7 && locked
        && (easy[0] as String).equals("Box Jumps") && (full[0] as String).equals("Broad Jumps");
}

// ---- shape checks: every list a clip can be attached to ----
// Moves are positional arrays, so one missing value shifts every field after it and the
// app crashes on that screen. These checks catch that, and a media number past the end of
// the media list, before anything goes on the watch. When a new list gets clips, add it here.

function okMedia(m as Object?) as Boolean {
    return (m instanceof Number) && (m as Number) >= -1 && (m as Number) < Media.COUNT;
}

function okRow(row as Object?, size as Number, logger as Logger, where as String) as Boolean {
    if (!(row instanceof Array) || (row as Array).size() != size) {
        logger.debug("wrong size: " + where);
        return false;
    }
    return true;
}

(:test)
function liftDaysAreWellFormed(logger as Logger) as Boolean {
    for (var d = 0; d < Program.DAYS.size(); d++) {
        var day = Program.DAYS[d] as Dictionary;
        var syms = [:gym, :home] as Array<Symbol>;
        for (var k = 0; k < 2; k++) {
            var l = day[syms[k]];   // [name, kind, weight, reps, step, note]
            if (!okRow(l, 6, logger, "day " + d + " lift " + k)) { return false; }
            var a = l as Array;
            if (!(a[0] instanceof String) || !(a[1] instanceof Number) || !(a[2] instanceof Number)
                    || !(a[3] instanceof Number) || !(a[4] instanceof Number) || !(a[5] instanceof String)) {
                logger.debug("bad lift day " + d + " / " + k); return false;
            }
        }
        var aux = day[:aux] as Array;   // [name, target, media]
        if (aux.size() % 2 != 0) { logger.debug("aux must be pairs, day " + d); return false; }
        for (var i = 0; i < aux.size(); i++) {
            if (!okRow(aux[i], 3, logger, "day " + d + " aux " + i)) { return false; }
            var x = aux[i] as Array;
            if (!(x[0] instanceof String) || !(x[1] instanceof String) || !okMedia(x[2])) {
                logger.debug("bad aux day " + d + " / " + i); return false;
            }
        }
        var warm = day[:warm] as Array;
        for (var i = 0; i < warm.size(); i++) {
            if (!(warm[i] instanceof String)) { logger.debug("bad warm-up day " + d + " / " + i); return false; }
        }
        if (!(day[:name] instanceof String) || !(day[:fin] instanceof String)) { return false; }
    }
    return true;
}

(:test)
function powerAndKneeAreWellFormed(logger as Logger) as Boolean {
    var power = [Program.POWER_EASY, Program.POWER_FULL] as Array<Array>;
    for (var p = 0; p < 2; p++) {
        if (power[p].size() != Program.DAYS.size()) { logger.debug("power needs one move per day"); return false; }
        for (var i = 0; i < power[p].size(); i++) {   // [name, sets, target, media]
            if (!okRow(power[p][i], 4, logger, "power " + p + " / " + i)) { return false; }
            var x = power[p][i] as Array;
            if (!(x[0] instanceof String) || !(x[1] instanceof Number) || !(x[2] instanceof String) || !okMedia(x[3])) {
                logger.debug("bad power " + p + " / " + i); return false;
            }
        }
    }
    for (var adv = 0; adv < 2; adv++) {
        for (var n = 0; n < 3; n++) {
            var ms = Program.kneeMoves(n, adv == 1);   // [name, sets, media, cue]
            for (var i = 0; i < ms.size(); i++) {
                if (!okRow(ms[i], 4, logger, "knee " + adv + "/" + n + "/" + i)) { return false; }
                var x = ms[i] as Array;
                if (!(x[0] instanceof String) || !(x[1] instanceof String) || !okMedia(x[2]) || !(x[3] instanceof String)) {
                    logger.debug("bad knee move " + adv + "/" + n + "/" + i); return false;
                }
            }
        }
    }
    return true;
}

(:test)
function yogaIsWellFormed(logger as Logger) as Boolean {
    var poses = Program.YOGA_POSES;   // [name, cue, media]
    for (var i = 0; i < poses.size(); i++) {
        if (!okRow(poses[i], 3, logger, "yoga pose " + i)) { return false; }
        var x = poses[i] as Array;
        if (!(x[0] instanceof String) || !(x[1] instanceof String) || !okMedia(x[2])) {
            logger.debug("bad yoga pose " + i); return false;
        }
    }
    var flow = Program.YOGA_FLOW;     // [pose, what to do]
    for (var i = 0; i < flow.size(); i++) {
        if (!okRow(flow[i], 2, logger, "yoga step " + i)) { return false; }
        var x = flow[i] as Array;
        if (!(x[0] instanceof Number) || (x[0] as Number) < 0 || (x[0] as Number) >= poses.size()
                || !(x[1] instanceof String)) {
            logger.debug("bad yoga step " + i); return false;
        }
    }
    return true;
}

function countsFor(items as Array, tops as Array<Number>) as Array<Number> {
    var c = [] as Array<Number>;
    for (var i = 0; i < items.size(); i++) { c.add(Program.homeSetCount(items[i] as Array, tops[i])); }
    return c;
}

(:test)
function homeLaddersAndRotation(logger as Logger) as Boolean {
    var vest = Program.HOME[0] as Array;   // pull-ups/dips 3-2-1 paired, negatives, HLR 3, plank 2 + 1
    var v = Program.homeSteps(vest, countsFor(vest, [3, 3, 0, 8, 60, 0, 8]));
    var bw = Program.HOME[2] as Array;     // 8-7-6-5-4 paired, negatives, HLR 3, plank 2 + 1
    var b = Program.homeSteps(bw, countsFor(bw, [8, 8, 8, 0, 8, 60, 0, 15]));
    var legs = Program.HOME[1] as Array;
    var l = Program.homeSteps(legs, countsFor(legs, [10, 6, 8, 60, 0, 10, 10]));
    var pull = vest[0] as Array;
    var pullBw = bw[0] as Array;
    // circuits: vest R1 = pull, dip, knee raise, plank; R3 ends with the plank burnout; negatives last
    // BW: 5 rounds, plank burnout in R5, then negatives. Legs: 3 rounds of 6 (swing last), wall-sit burnout in R3.
    // push-ups close each round, after the plank (never right after dips)
    return v.size() == 16 && v[0][0] == 0 && v[1][0] == 1 && v[2][0] == 3 && v[3][0] == 4 && v[4][0] == 6
        && v[13][0] == 5 && v[13][2] == 3 && v[15][0] == 2 && v[15][2] == 4
        && b.size() == 23 && b[5][0] == 7 && b[21][0] == 6 && b[22][0] == 3
        && l.size() == 18 && l[0][0] == 0 && l[1][0] == 1 && l[5][0] == 6 && l[6][0] == 0 && l[15][0] == 4 && l[17][0] == 6
        && Program.homeRounds(legs, countsFor(legs, [10, 6, 8, 60, 0, 10, 10])) == 3
        && Program.homeGoal(pull, 3, 1) == 3 && Program.homeGoal(pull, 3, 3) == 1
        && Program.homeGoal(pullBw, 8, 5) == 4
        && Program.nextLadderTop(pull, 3, true) == 4 && Program.nextLadderTop(pull, 5, true) == 5
        && Program.nextLadderTop(pull, 3, false) == 3 && Program.nextLadderTop(pullBw, 8, true) == 8
        && Program.homeRotation(0) == 0 && Program.homeRotation(1) == 1
        && Program.homeRotation(2) == 2 && Program.homeRotation(3) == Program.HOME_B2 && Program.homeRotation(4) == 0;
}

(:test)
function homeProgression(logger as Logger) as Boolean {
    return Program.nextSetReps(5, true, 10) == 6 && Program.nextSetReps(5, true, 9) == 5
        && Program.nextSetReps(5, false, 15) == 5 && Program.nextSetReps(8, true, 20) == 8
        && Program.nextHold(60, 90) == 70 && Program.nextHold(60, 89) == 60;
}

(:test)
function yogaFlowIsValid(logger as Logger) as Boolean {
    var flow = Program.YOGA_FLOW;
    for (var i = 0; i < flow.size(); i++) {
        var p = (flow[i] as Array)[0] as Number;
        if (p < 0 || p >= Program.YOGA_POSES.size()) { return false; }
        var m = (Program.YOGA_POSES[p] as Array)[2] as Number;
        if (m >= Media.COUNT) { return false; }
    }
    return flow.size() == 60 && Program.modeFor(1) == Program.MODE_WALK && Program.modeFor(3) == Program.MODE_LIFT;
}

(:test)
function homeItemsAreWellFormed(logger as Logger) as Boolean {
    for (var d = 0; d < Program.HOME.size(); d++) {
        var items = Program.HOME[d] as Array;
        for (var i = 0; i < items.size(); i++) {
            var it = items[i] as Array;
            if (it.size() != 9 || !(it[0] instanceof String) || !(it[5] instanceof String)
                    || !(it[6] instanceof String) || !(it[7] instanceof Boolean) || !okMedia(it[8])
                    || !(it[1] instanceof Number) || !(it[2] instanceof Number) || !(it[3] instanceof Number)
                    || !(it[4] instanceof Number)) {
                logger.debug("bad home item " + d + "/" + i);
                return false;
            }
            // A burnout / hold-max key must be another item's key + "B" (it drives that progression).
            var t = it[1] as Number;
            if (t == Program.HT_BURN || t == Program.HT_HOLDMAX) {
                var key = it[5] as String;
                var base = key.substring(0, key.length() - 1);
                var found = key.substring(key.length() - 1, key.length()).equals("B") ? false : true;
                for (var j = 0; j < items.size() && !found; j++) {
                    if (((items[j] as Array)[5] as String).equals(base)) { found = true; }
                }
                if (!found || !key.substring(key.length() - 1, key.length()).equals("B")) {
                    logger.debug("burnout key has no lift: " + key);
                    return false;
                }
            }
        }
    }
    return true;
}

(:test)
function walkTiersAndEta(logger as Logger) as Boolean {
    var grades = Steps.gradeFor(7499).equals("-") && Steps.gradeFor(7500).equals("C") && Steps.gradeFor(10000).equals("B")
        && Steps.gradeFor(19999).equals("A") && Steps.gradeFor(25000).equals("A++") && Steps.gradeFor(31000).equals("A+++");
    var tiers = Steps.nextTierIdx(0) == 0 && Steps.nextTierIdx(15000) == 3 && Steps.nextTierIdx(30000) == -1;
    var ms = Steps.crossedMilestone(1999, 2001) && !Steps.crossedMilestone(2001, 2999)
        && Steps.crossedTier(9990, 10010) && !Steps.crossedTier(10010, 11000);
    // calibrating with no saved pace = 0; saved pace until 100 steps; then this walk's pace
    var pace = Steps.paceSpm(60, 30, 0) == 0 && Steps.paceSpm(60, 30, 105) == 105
        && Steps.paceSpm(240, 120, 105) == 120;
    var eta = Steps.etaSec(1000, 120) == 500 && Steps.etaSec(10, 0) == 0
        && Steps.fmtEta(900).equals("15m") && Steps.fmtEta(4800).equals("1:20")
        && Steps.fmtEta(3600).equals("1:00");
    var fmt = Steps.fmtSteps(999).equals("999") && Steps.fmtSteps(12045).equals("12,045");
    if (!(grades && tiers && ms && pace && eta && fmt)) {
        logger.debug("g " + grades + " t " + tiers + " m " + ms + " p " + pace + " e " + eta + " f " + fmt);
    }
    return grades && tiers && ms && pace && eta && fmt;
}

// ---- all-day step check (Steps.check) ----
// Checks are collected one by one (a long && chain over nullable strings makes the type checker blow up).

function ctxAt(min as Number, steps as Number) as Dictionary {
    return { "day" => 1, "min" => min, "weekend" => false, "steps" => steps,
             "session" => false, "skip" => false, "seed" => 0 };
}

function contains(msg as String?, part as String) as Boolean {
    if (msg == null) { return false; }
    return (msg as String).find(part) != null;
}

function isNone(msg as String?) as Boolean {
    return msg == null;
}

function expect(ok as Boolean, what as String, logger as Logger) as Number {
    if (!ok) { logger.debug("FAILED: " + what); return 1; }
    return 0;
}

(:test)
function stepCheckWalkAndMilestones(logger as Logger) as Boolean {
    var st = {};
    var bad = 0;
    bad += expect(isNone(Steps.check(st, ctxAt(600, 3000))), "baseline silent", logger);
    var start = Steps.check(st, ctxAt(605, 3550));          // 110 spm -> walk detected
    bad += expect(contains(start, "Walk detected"), "walk detected", logger);
    bad += expect(st["p"] == 110, "pace learned", logger);
    var k1 = Steps.check(st, ctxAt(610, 4100));             // crosses 4,000 while walking
    bad += expect(contains(k1, "4,000 steps"), "1k while walking", logger);
    bad += expect(contains(k1, "C 7.5k in"), "eta in 1k msg", logger);
    bad += expect(isNone(Steps.check(st, ctxAt(615, 4600))), "no repeat", logger);
    bad += expect(isNone(Steps.check(st, ctxAt(620, 4650))), "stopped silent", logger);
    var lazy = Steps.check(st, ctxAt(625, 5010));           // 5k just after the walk ended: still told
    bad += expect(contains(lazy, "5,000"), "1k right after walk", logger);
    bad += expect(isNone(Steps.check(st, ctxAt(640, 5050))), "idle silent", logger);
    var idleK = Steps.check(st, ctxAt(700, 6010));          // 6k reached slowly: not told
    bad += expect(!contains(idleK, "6,000"), "idle 1k silent", logger);
    return bad == 0;
}

(:test)
function stepCheckTiersNudgesRecap(logger as Logger) as Boolean {
    var bad = 0;
    var st = {};
    Steps.check(st, ctxAt(680, 2000));
    var behind = Steps.check(st, ctxAt(692, 2050));         // 11:32; pace target at 11:30 = 3,666
    bad += expect(contains(behind, "11:30 AM"), "nudge time", logger);
    bad += expect(contains(behind, "behind pace"), "nudge text", logger);
    bad += expect(isNone(Steps.check(st, ctxAt(697, 2060))), "nudge once", logger);
    var st2 = {};
    Steps.check(st2, ctxAt(835, 9000));
    bad += expect(isNone(Steps.check(st2, ctxAt(841, 9100))), "ahead at 2 PM silent", logger);
    var tier = Steps.check(st2, ctxAt(846, 10050));
    bad += expect(contains(tier, "Grade B done"), "tier", logger);
    bad += expect(contains(tier, "A 15k in"), "next tier eta", logger);
    bad += expect(!contains(Steps.check(st2, ctxAt(1262, 12300)), "Day done"), "no recap at 21:02", logger);
    var recap = Steps.check(st2, ctxAt(1432, 12400));       // 23:52, 12,400 = grade B
    bad += expect(contains(recap, "grade B"), "recap", logger);
    bad += expect(isNone(Steps.check(st2, ctxAt(1437, 12450))), "recap once", logger);
    return bad == 0;
}

(:test)
function stepCheckSessionSkipRetryNewDay(logger as Logger) as Boolean {
    var bad = 0;
    var st = {};
    var c = ctxAt(600, 3000);
    Steps.check(st, c);
    c["session"] = true;                                    // a Walk session buzzes on its own
    c["min"] = 605;
    c["steps"] = 3600;
    bad += expect(isNone(Steps.check(st, c)), "session silent", logger);
    var st2 = {};
    var s = ctxAt(680, 1000);
    s["skip"] = true;
    Steps.check(st2, s);
    s["min"] = 692;
    s["steps"] = 1600;
    bad += expect(isNone(Steps.check(st2, s)), "skip today silent", logger);
    var st3 = { "d" => 1, "s" => 5000, "t" => 700, "q" => "old msg", "qt" => 700 };
    bad += expect(contains(Steps.check(st3, ctxAt(705, 5010)), "old msg"), "retry pending", logger);
    var st4 = { "d" => 1, "s" => 5000, "t" => 700, "q" => "old msg", "qt" => 650 };
    bad += expect(isNone(Steps.check(st4, ctxAt(705, 5010))), "drop stale pending", logger);
    var st5 = { "d" => 1, "s" => 14000, "t" => 1400, "p" => 104, "nf" => 31, "r" => true };
    var c5 = ctxAt(400, 300);
    c5["day"] = 2;
    bad += expect(isNone(Steps.check(st5, c5)), "new day silent", logger);
    bad += expect(st5["p"] == 104, "pace kept", logger);
    bad += expect(st5["nf"] == 0, "nudges reset", logger);
    bad += expect(st5["r"] == false, "recap reset", logger);
    return bad == 0;
}

(:test)
function stepPaceTargetAndClock(logger as Logger) as Boolean {
    var bad = 0;
    bad += expect(Steps.paceTarget(360) == 0, "target 6:00", logger);
    bad += expect(Steps.paceTarget(895) == 5000, "target 14:55 (halfway to 23:50)", logger);
    bad += expect(Steps.paceTarget(1435) == 10000, "target late", logger);
    bad += expect(Steps.fmtClock(840).equals("2:00 PM"), "2 PM", logger);
    bad += expect(Steps.fmtClock(690).equals("11:30 AM"), "11:30", logger);
    bad += expect(Steps.fmtClock(720).equals("12:00 PM"), "noon", logger);
    bad += expect(Steps.upper("b 15k").equals("B 15k"), "upper", logger);
    return bad == 0;
}

(:test)
function vestBoostGrades(logger as Logger) as Boolean {
    var bad = 0;
    bad += expect(Steps.gradeWith(7000, 60).equals("-"), "no grade under 7.5k", logger);
    bad += expect(Steps.gradeWith(9500, 60).equals("C"), "no boost under 10k", logger);
    bad += expect(Steps.gradeWith(10000, 19).equals("B"), "19 min no boost", logger);
    bad += expect(Steps.gradeWith(10000, 20).equals("A"), "20 min +1", logger);
    bad += expect(Steps.gradeWith(11000, 30).equals("A+"), "30 min +2", logger);
    bad += expect(Steps.gradeWith(10000, 45).equals("A++"), "45 min +3", logger);
    bad += expect(Steps.gradeWith(15000, 45).equals("A+++"), "15k + 45 = A+++", logger);
    bad += expect(Steps.gradeWith(25000, 45).equals("A+++"), "capped", logger);
    // a saved vest walk lifts the grade on the next check, and the recap shows it
    var st = {};
    var c = ctxAt(800, 11000);
    Steps.check(st, c);
    c["min"] = 805;
    c["steps"] = 11100;
    c["vest"] = 32;
    var lifted = Steps.check(st, c);
    bad += expect(contains(lifted, "Grade A+ (11,100 steps + vest 32 min)"), "vest lift msg", logger);
    c["min"] = 1432;
    var recap = Steps.check(st, c);
    bad += expect(contains(recap, "Day done: grade A+ (11,100 steps + vest 32 min)"), "vest recap", logger);
    // under 10k the vest minutes wait: next-tier text already shows the boosted grade
    bad += expect(Steps.nextText(8000, 100, 30).equals("A+ 10k in 20m"), "boosted next text", logger);
    return bad == 0;
}

(:test)
function recapTexts(logger as Logger) as Boolean {
    var bad = 0;
    var w = Program.recapWalk("Walk", 1805, 960, 89, 7641, "C 10k in 22m");
    bad += expect(w.equals("Walk saved: 1,805 steps in 16m (112 spm), HR 89. Today 7,641 steps, C 10k in 22m."), "walk recap: " + w, logger);
    var h = Program.recapSets("Home B", 1449, 92, 14, 112, 60, "sets");
    bad += expect(h.equals("Home B saved: 24m, 14 sets, 112 reps, top 60 lb, HR 92."), "home recap: " + h, logger);
    var y = Program.recapSets("Yoga", 4800, 0, 25, 0, 0, "poses");
    bad += expect(y.equals("Yoga saved: 1:20, 25 poses."), "yoga recap: " + y, logger);
    return bad == 0;
}

(:test)
function stepCheckIgnoresBadReadings(logger as Logger) as Boolean {
    var bad = 0;
    var st = {};
    var c = ctxAt(1070, 5000);
    Steps.check(st, c);
    // plugged into USB at 6 PM: the counter reads 0 -> no nudge, nudge not used up
    c["min"] = 1080;
    c["steps"] = 0;
    bad += expect(isNone(Steps.check(st, c)), "0 steps on USB ignored", logger);
    bad += expect((st["s"] as Number) == 5000, "kept last good steps", logger);
    // next good check in the window: real nudge with the real count
    c["min"] = 1085;
    c["steps"] = 5050;
    bad += expect(contains(Steps.check(st, c), "6:00 PM: 5,050 steps"), "real nudge after glitch", logger);
    // a fresh state with a 0 reading in the evening says nothing
    var st2 = {};
    bad += expect(isNone(Steps.check(st2, ctxAt(1080, 0))), "fresh 0 at 6 PM ignored", logger);
    return bad == 0;
}

(:test)
function auxAlternates(logger as Logger) as Boolean {
    var bad = 0;
    var first = Program.auxFor(1, 1);       // D2, first time through
    var second = Program.auxFor(1, 5);      // D2, next time
    bad += expect(((first[0] as Array)[0] as String).equals("SL Deadlift (slow)"), "D2 KB first", logger);
    bad += expect(((second[0] as Array)[0] as String).equals("SL Deadlift (bar)"), "D2 bar next", logger);
    bad += expect(((second[1] as Array)[0] as String).equals("Two-Arm Row"), "rest unchanged", logger);
    bad += expect(((Program.auxFor(2, 6)[0] as Array)[0] as String).equals("Box Squat (explode)"), "D3 box squat", logger);
    bad += expect(((Program.auxFor(3, 7)[0] as Array)[0] as String).equals("OH Reverse Lunge"), "D4 OH lunge", logger);
    bad += expect(((Program.auxFor(0, 4)[0] as Array)[0] as String).equals("KB Top Press"), "D1 no alt", logger);
    bad += expect(((Program.DAYS[1] as Dictionary)[:aux] as Array)[0] != second[0], "base list untouched", logger);
    return bad == 0;
}

(:test)
function maintenanceAndDrills(logger as Logger) as Boolean {
    var bad = 0;
    bad += expect(Program.HOME.size() == 7 && Program.HOME_NAMES.size() == 7 && Program.HOME_SUBS.size() == 7, "7 lists", logger);
    var a = Program.HOME[Program.BANDS_A] as Array;
    var d = Program.HOME[Program.DRILLS] as Array;
    var counts = [] as Array<Number>;
    for (var i = 0; i < a.size(); i++) { counts.add(Program.homeSetCount(a[i] as Array, (a[i] as Array)[3] as Number)); }
    var steps = Program.homeSteps(a, counts);
    // bands A: 5 moves x 2 rounds, circuit order
    bad += expect(steps.size() == 8 && steps[0][0] == 0 && steps[1][0] == 1 && steps[4][0] == 0 && steps[4][2] == 2, "bands circuit", logger);
    bad += expect(((d[0] as Array)[0] as String).equals("A-Skip") && ((d[0] as Array)[1] as Number) == Program.HT_HOLD, "drills holds", logger);
    return bad == 0;
}

(:test)
function pyramidReversesWorkingSets(logger as Logger) as Boolean {
    var bad = 0;
    var p = Program.pyramidSets(Program.KIND_BAR, [125, 135, 145], 5);   // -> 145, 135, 125
    bad += expect(p.size() == 3 && p[0][0] == 145 && p[1][0] == 135 && p[2][0] == 125 && p[2][1] == 5, "bar pyramid", logger);
    var flat = Program.pyramidSets(Program.KIND_BAR, [135, 135, 135], 5);
    bad += expect(flat.size() == 3 && flat[0][0] == 135 && flat[2][0] == 135, "flat pyramid", logger);
    bad += expect(Program.pyramidSets(Program.KIND_BW, [0, 0, 0], 10).size() == 0, "no BW pyramid", logger);
    var kb = Program.pyramidSets(Program.KIND_KB, [35, 35, 35], 5);
    bad += expect(kb.size() == 3 && kb[0][0] == 35, "kb pyramid", logger);
    return bad == 0;
}

(:test)
function auxGoesInPairs(logger as Logger) as Boolean {
    var bad = 0;
    var moves = [0, 1, 0, 1, 0, 1, 2, 3, 2, 3, 2, 3];
    var rounds = [1, 1, 2, 2, 3, 3, 1, 1, 2, 2, 3, 3];
    for (var i = 0; i < 12; i++) {
        var s = Program.auxSlot(i, 4, 3);
        bad += expect(s[0] == moves[i] && s[1] == rounds[i] && s[2] == i / 6, "slot " + i, logger);
    }
    var odd = Program.auxSlot(8, 3, 3);   // 3 moves: last move alone, round 3
    bad += expect(odd[0] == 2 && odd[1] == 3 && odd[2] == 1, "odd move alone", logger);
    return bad == 0;
}

(:test)
function yogaRecapWithoutPoses(logger as Logger) as Boolean {
    var y = Program.recapSets("Yoga", 1200, 80, 0, 0, 0, "poses");
    return expect(y.equals("Yoga saved: 20m, HR 80."), "yoga recap: " + y, logger) == 0;
}

(:test)
function maxTestLadder(logger as Logger) as Boolean {
    var bad = 0;
    var fs = Program.testWarmups(225);   // 45x5, 115x5, 160x3, 190x1
    bad += expect(fs.size() == 4 && fs[1][0] == 115 && fs[2][0] == 160 && fs[3][0] == 190 && fs[3][1] == 1, "fs ladder", logger);
    var pr = Program.testWarmups(135);   // 45x5, 70x5, 95x3, 115x1
    bad += expect(pr.size() == 4 && pr[1][0] == 70 && pr[3][0] == 115, "press ladder", logger);
    var dl = Program.testWarmups(315);   // 45, 160, 220, 270
    bad += expect(dl[1][0] == 160 && dl[2][0] == 220 && dl[3][0] == 270, "dl ladder", logger);
    return bad == 0;
}

(:test)
function maxTestAttempts(logger as Logger) as Boolean {
    var bad = 0;
    bad += expect(Program.nextAttempt(225, true, 225, 10, 0) == 235, "make adds jump", logger);
    bad += expect(Program.nextAttempt(245, false, 235, 10, 1) == 240, "miss -> halfway", logger);
    bad += expect(Program.nextAttempt(240, true, 240, 10, 1) == 0, "make after miss ends", logger);
    bad += expect(Program.nextAttempt(240, false, 235, 10, 2) == 0, "second miss ends", logger);
    bad += expect(Program.nextAttempt(230, false, 225, 5, 1) == 0, "no room between", logger);
    bad += expect(Program.nextAttempt(225, false, 0, 10, 1) == 215, "missed opener -> lighter", logger);
    bad += expect(Program.testDue(100, -1) && Program.testDue(128, 100) && !Program.testDue(127, 100), "due", logger);
    var r = Program.recapTest("Front Squat", 235, 225, 118);
    bad += expect(r.equals("Front Squat max test saved: 235 lb (was 225, +10). HR 118."), "recap: " + r, logger);
    return bad == 0;
}
