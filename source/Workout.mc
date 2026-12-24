import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Today's session: which day, what's done, the set list, and the FIT recording.
class Workout {

    var day as Number;
    var home as Boolean = false;
    var week as Number;
    var night as Number;

    var warmDone as Boolean = false;
    var strengthDone as Boolean = false;
    var auxDone as Boolean = false;
    var finDone as Boolean = false;
    var kneeDone as Boolean = false;

    var warmTicks as Array<Boolean> = [] as Array<Boolean>;
    var kneeTicks as Array<Boolean> = [] as Array<Boolean>;

    // Strength block: [weight, reps, type], built when the block starts.
    // type: 0 warm-up, 1 working, 2 pyramid (bonus drop sets after the working sets, user 12-22).
    var sets as Array<Array<Number> > = [] as Array<Array<Number> >;
    var setIdx as Number = 0;
    var strengthStarted as Boolean = false;
    var lowestWork as Number = 9999;
    var workDone as Array<Number> = [] as Array<Number>;   // weights of the working sets done, in order
    var allHit as Boolean = true;

    // Max test (Program.START_MAX): the strength block runs as a test instead of 3x5.
    // Set type 3 = attempt (1 rep); warm-ups stay type 0.
    var testMode as Boolean = false;
    var testOld as Number = 0;      // the lift's max before today's test
    var testBest as Number = 0;     // heaviest made attempt today
    var testMisses as Number = 0;

    var auxStep as Number = 0;   // round * moves + move
    const AUX_ROUNDS = 3;

    var today as Number;
    var kneeAdv as Boolean = false;
    var powerDone as Boolean = false;
    var powerStep as Number = 0;

    // Yoga / home sessions (mode picked on the Today screen)
    var mode as Number = Program.MODE_LIFT;
    var homeIdx as Number = 0;          // index into Program.HOME: 0 A vest, 1 B, 2 A bodyweight
    var yogaStep as Number = 0;
    var yogaDone as Boolean = false;
    var homeStep as Number = 0;
    var homeDone as Boolean = false;
    var homeSteps as Array<Array<Number> > = [] as Array<Array<Number> >;
    var homeRoundCount as Number = 1;
    private var _miss as Dictionary = {};   // lift key -> true when a set came up short
    private var _burn as Dictionary = {};   // burnout key -> reps or seconds logged today
    private var _done as Dictionary = {};   // item key -> sets logged today

    private var _session as ActivityRecording.Session? = null;
    private var _fWeight as FitContributor.Field? = null;
    private var _fReps as FitContributor.Field? = null;
    private var _fKind as FitContributor.Field? = null;
    private var _fDay as FitContributor.Field? = null;
    private var _fWeek as FitContributor.Field? = null;
    private var _fFlags as FitContributor.Field? = null;
    private var _fHome as FitContributor.Field? = null;
    private var _fCount as FitContributor.Field? = null;
    private var _fEx as FitContributor.Field? = null;
    private var _fHold as FitContributor.Field? = null;
    private var _fMode as FitContributor.Field? = null;
    private var _fWalk as FitContributor.Field? = null;
    private var _fVest as FitContributor.Field? = null;

    // walk: steps come from the live cadence (every second) on top of the day's count at the start
    var walkVest as Boolean = false;
    var walkSteps as Float = 0.0;
    var walkSec as Number = 0;              // moving time (activity timer), seconds
    private var _amStart as Number = 0;     // daily steps when the walk started
    private var _lastTimer as Number = 0;
    private var _setCount as Number = 0;
    private var _repTotal as Number = 0;    // for the Discord recap
    private var _topLb as Number = 0;

    function initialize() {
        var done = doneCount();
        day = Program.suggestedDay(done);
        week = Program.weekOf(done);
        today = epochDay();
        night = Program.kneeNight(today);
        var adv = Application.Storage.getValue("kneeAdv");
        kneeAdv = (adv instanceof Boolean) ? adv : false;
        resetTicks();
        homeIdx = Program.homeRotation(count("homeDone"));
        mode = Program.modeFor(Gregorian.info(Time.now(), Time.FORMAT_SHORT).day_of_week as Number);
        resetHome();
    }

    // ---- program lookups ----

    function dayInfo() as Dictionary {
        return Program.DAYS[day] as Dictionary;
    }

    function lift() as Array {
        return dayInfo()[home ? :home : :gym] as Array;
    }

    function liftName() as String { return lift()[0] as String; }
    function liftKind() as Number { return lift()[1] as Number; }
    function liftReps() as Number { return lift()[3] as Number; }
    function liftNote() as String { return lift()[5] as String; }

    function warmMoves() as Array<String> {
        return dayInfo()[:warm] as Array<String>;
    }

    function auxPairs() as Array {
        return Program.auxFor(day, doneCount());
    }

    function kneeMoves() as Array {
        return Program.kneeMoves(night, kneeAdv);
    }

    function setNight(n as Number) as Void {
        night = n;
        resetKnee();
    }

    function toggleKneeLevel() as Void {
        kneeAdv = !kneeAdv;
        Application.Storage.setValue("kneeAdv", kneeAdv);
        resetKnee();
    }

    function resetKnee() as Void {
        kneeTicks = [] as Array<Boolean>;
        for (var i = 0; i < kneeMoves().size(); i++) { kneeTicks.add(false); }
        kneeDone = false;
    }

    // ---- power block: sets of one jump move, no timer ----

    function powerMove() as Array? {
        return Program.powerMove(day, today);
    }

    function powerSets() as Number {
        var p = powerMove();
        return p == null ? 0 : p[1] as Number;
    }

    function powerNext() as Void {
        ensureRecording();
        lap(0, 0, 5);
        powerStep += 1;
        if (powerStep >= powerSets()) {
            powerDone = true;
        }
    }

    function resetTicks() as Void {
        warmTicks = [] as Array<Boolean>;
        for (var i = 0; i < warmMoves().size(); i++) { warmTicks.add(false); }
        kneeTicks = [] as Array<Boolean>;
        for (var i = 0; i < kneeMoves().size(); i++) { kneeTicks.add(false); }
    }

    // Row 0 on Today: D1 > D2 > D3 > D4 > Yoga > Home A > Home B > D1.
    // Locked once recording starts outside a lift day (one sport per activity).
    // Today row 0 (user 12-12): D1 > D2 > D3 > D4 > Home A Vest > Home B > Home A BW > Home B2 > Walk > Vest Walk > D1.
    // Run Drills, Maintenance and Yoga are add-on rows on every screen, not modes.
    function cycleMode() as Void {
        if (mode == Program.MODE_LIFT) {
            if (strengthStarted || (isRecording() && day == 3)) { return; }
            if (day < 3) { cycleDay(); return; }
            if (isRecording()) { return; }
            setHome(0);
        } else if (isRecording()) {
            return;
        } else if (mode == Program.MODE_HOME && homeIdx < Program.BANDS_A - 1) {
            setHome(homeIdx + 1);
        } else if (mode == Program.MODE_HOME && homeIdx == Program.BANDS_A - 1) {
            setHome(Program.HOME_B2);
        } else if (mode == Program.MODE_HOME) {
            mode = Program.MODE_WALK;
            walkVest = false;
        } else if (mode == Program.MODE_WALK && !walkVest) {
            walkVest = true;
        } else {
            mode = Program.MODE_LIFT;
            cycleDay();
        }
    }

    // ---- add-ons: Run Drills / Maintenance bands, run with the home screen on top of today's session ----

    var addon as Number = -1;           // HOME list index while an add-on runs, else -1
    var drillsDone as Boolean = false;
    var bandsDone as Boolean = false;
    private var _stash as Array = [];   // the main home session's state while an add-on runs

    // Maintenance: bands A / B alternate
    function nextBands() as Number {
        return Program.BANDS_A + count("bandDone") % 2;
    }

    function openAddon(idx as Number) as Void {
        if (addon >= 0) { return; }
        _stash = [homeIdx, homeSteps, homeStep, homeDone, _miss, _burn, _done, homeRoundCount];
        homeIdx = idx;
        resetHome();
        addon = idx;
    }

    function closeAddon() as Void {
        if (addon < 0) { return; }
        if (homeDone) {
            if (addon == Program.DRILLS) { drillsDone = true; } else { bandsDone = true; }
        }
        homeIdx = _stash[0] as Number;
        homeSteps = _stash[1] as Array<Array<Number> >;
        homeStep = _stash[2] as Number;
        homeDone = _stash[3] as Boolean;
        _miss = _stash[4] as Dictionary;
        _burn = _stash[5] as Dictionary;
        _done = _stash[6] as Dictionary;
        homeRoundCount = _stash[7] as Number;
        addon = -1;
    }

    function setHome(idx as Number) as Void {
        mode = Program.MODE_HOME;
        homeIdx = idx;
        resetHome();
    }

    function modeName() as String {
        if (addon >= 0) { return Program.HOME_NAMES[addon] as String; }
        if (mode == Program.MODE_YOGA) { return "Yoga"; }
        if (mode == Program.MODE_HOME) { return Program.HOME_NAMES[homeIdx] as String; }
        if (mode == Program.MODE_WALK) { return walkVest ? "Vest Walk" : "Walk"; }
        return dayInfo()[:name] as String;
    }

    // ---- yoga ----

    function yogaPose() as Array {
        var st = Program.YOGA_FLOW[yogaStep] as Array;
        return Program.YOGA_POSES[st[0] as Number] as Array;
    }

    // Poses are a guide only (user 12-22): nothing is logged per pose, the activity's
    // start/stop time is the record. The recording starts when the yoga screen opens.
    function yogaNext() as Void {
        ensureRecording();
        if (yogaStep + 1 >= Program.YOGA_FLOW.size()) {
            yogaDone = true;
        } else {
            yogaStep += 1;
        }
    }

    function yogaBack() as Void {
        if (yogaStep > 0) { yogaStep -= 1; }
    }

    // ---- home strength ----

    function homeItems() as Array {
        return Program.HOME[homeIdx] as Array;
    }

    function resetHome() as Void {
        var items = homeItems();
        var counts = [] as Array<Number>;
        for (var i = 0; i < items.size(); i++) {
            var it = items[i] as Array;
            counts.add(Program.homeSetCount(it, homeTarget(it)));
        }
        homeSteps = Program.homeSteps(items, counts);
        homeRoundCount = Program.homeRounds(items, counts);
        homeStep = 0;
        homeDone = false;
        _miss = {};
        _burn = {};
        _done = {};
    }

    // Reps for the current set (ladders step down each set).
    function homeGoal() as Number {
        var item = homeItem();
        return Program.homeGoal(item, homeTarget(item), homeSetNo());
    }

    function homeItem() as Array {
        return homeItems()[homeSteps[homeStep][0]] as Array;
    }

    function homeSetNo() as Number {
        return homeSteps[homeStep][1];
    }

    // Circuit round of the current step (rounds + 1 = the finisher).
    function homeRound() as Number {
        return homeSteps[homeStep][2];
    }

    // Reps (sets) or seconds (holds) for an item, after progression.
    function homeTarget(item as Array) as Number {
        var v = Application.Storage.getValue("hr_" + item[5]);
        return (v instanceof Number) ? v : item[3] as Number;
    }

    function homeWeight(item as Array) as Number {
        var v = Application.Storage.getValue("hw_" + item[5]);
        return (v instanceof Number) ? v : item[4] as Number;
    }

    function adjustHomeWeight(delta as Number) as Void {
        var item = homeItem();
        var w = homeWeight(item) + delta;
        Application.Storage.setValue("hw_" + item[5], w < 5 ? 5 : w);
    }

    function homeBest(item as Array) as Number {
        var v = Application.Storage.getValue("hb_" + item[5]);
        return (v instanceof Number) ? v : 0;
    }

    function homeLast(item as Array) as Number {
        var v = Application.Storage.getValue("hl_" + item[5]);
        return (v instanceof Number) ? v : 0;
    }

    // value = reps done (sets, burnout) or seconds held (holds).
    function homeNext(value as Number) as Void {
        ensureRecording();
        var item = homeItem();
        var t = item[1] as Number;
        var ex = homeSteps[homeStep][0];
        var kOff = 0;
        if (addon >= 0) {   // add-ons log their own kinds so the report can name them on any day
            kOff = 4;
            ex = (addon - Program.BANDS_A) * 20 + ex;
        }
        var key = item[5] as String;
        _done[key] = (_done.hasKey(key) ? _done[key] as Number : 0) + 1;
        if (t == Program.HT_SETS || t == Program.HT_LADDER) {
            log(homeWeight(item), value, 6 + kOff, ex, 0);
            if (value < homeGoal()) { _miss[key] = true; }
        } else if (t == Program.HT_BURN) {
            log(0, value, 7 + kOff, ex, 0);
            _burn[key] = value;
        } else {
            log(0, 0, 8 + kOff, ex, value);
            if (t == Program.HT_HOLDMAX) {
                _burn[key] = value;
            } else if (value < homeTarget(item)) {
                _miss[key] = true;
            }
        }
        if (homeStep + 1 >= homeSteps.size()) {
            homeDone = true;
        } else {
            homeStep += 1;
        }
    }

    // After saving: burnout records, and next session's reps / hold targets.
    function applyHomeProgress() as Void {
        var items = homeItems();
        for (var i = 0; i < items.size(); i++) {
            var it = items[i] as Array;
            var key = it[5] as String;
            if (_burn.hasKey(key)) {
                var b = _burn[key] as Number;
                Application.Storage.setValue("hl_" + key, b);
                if (b > homeBest(it)) { Application.Storage.setValue("hb_" + key, b); }
            }
            var cur0 = homeTarget(it);
            if ((it[1] as Number) == Program.HT_LADDER) {
                // every rung logged and hit: the vest ladder grows a rung
                var full = _done.hasKey(key) && (_done[key] as Number) >= Program.homeSetCount(it, cur0);
                Application.Storage.setValue("hr_" + key,
                    Program.nextLadderTop(it, cur0, full && !_miss.hasKey(key)));
                continue;
            }
            var bk = key + "B";
            if (!_burn.hasKey(bk)) { continue; }
            var t = it[1] as Number;
            var cur = homeTarget(it);
            var hit = !_miss.hasKey(key);
            var next = cur;
            if (t == Program.HT_SETS) {
                next = Program.nextSetReps(cur, hit, _burn[bk] as Number);
            } else if (t == Program.HT_HOLD && hit) {
                next = Program.nextHold(cur, _burn[bk] as Number);
            }
            Application.Storage.setValue("hr_" + key, next);
        }
    }

    // Day and gym/home can change until the strength block starts.
    function cycleDay() as Void {
        if (strengthStarted) { return; }
        day = (day + 1) % 4;
        var keepWarm = warmDone;
        resetTicks();
        if (keepWarm) { warmDone = false; }
        auxDone = false;
        auxStep = 0;
        powerDone = false;
        powerStep = 0;
    }

    function toggleHome() as Void {
        if (!strengthStarted) { home = !home; }
    }

    // ---- weights ----

    function weightKey() as String {
        return "w" + day + (home ? "h" : "g");
    }

    function baseWeight() as Number {
        var v = Application.Storage.getValue(weightKey());
        return (v instanceof Number) ? v : (lift()[2] as Number);
    }

    function plannedWork() as Number {
        return Program.plannedWeight(liftKind(), baseWeight(), week);
    }

    // ---- monthly max test ----

    function liftMax() as Number {
        var v = Application.Storage.getValue("max" + day);
        return (v instanceof Number) ? v : Program.START_MAX[day] as Number;
    }

    // Day of the last watch test for today's lift, -1 = never.
    function lastTestDay() as Number {
        var v = Application.Storage.getValue("maxd" + day);
        return (v instanceof Number) ? v : -1;
    }

    function testDue() as Boolean {
        return Program.testDue(today, lastTestDay());
    }

    // Gym barbell lifts only, and only before the 3x5 starts.
    function canTest() as Boolean {
        return mode == Program.MODE_LIFT && !home && liftKind() == Program.KIND_BAR
            && (testMode || !strengthStarted);
    }

    function startTest() as Void {
        if (strengthStarted) { return; }
        strengthStarted = true;
        testMode = true;
        testOld = liftMax();
        testBest = 0;
        testMisses = 0;
        sets = [] as Array<Array<Number> >;
        var warm = Program.testWarmups(testOld);
        for (var i = 0; i < warm.size(); i++) { sets.add([warm[i][0], warm[i][1], 0]); }
        sets.add([testOld, 1, 3]);
        setIdx = 0;
    }

    function attemptNumber() as Number { return typeCount(3, true); }

    // Hold UP on an attempt: missed. Logs reps 0, then one last try (or the end).
    // Returns true when a rest comes before the next attempt.
    function missSet() as Boolean {
        var s = currentSet();
        if (s == null || s[2] != 3) { return false; }
        ensureRecording();
        log(s[0], 0, 22, 0, 0);
        testMisses += 1;
        return testAfter(s[0], false);
    }

    private function testAfter(w as Number, made as Boolean) as Boolean {
        setIdx += 1;
        var next = Program.nextAttempt(w, made, testBest, Program.TEST_JUMP[day] as Number, testMisses);
        if (next > 0) { sets.add([next, 1, 3]); }
        return setIdx < sets.size();
    }

    // ---- strength block ----

    function startStrength() as Void {
        if (strengthStarted) { return; }
        strengthStarted = true;
        var work = plannedWork();
        var reps = liftReps();
        sets = [] as Array<Array<Number> >;
        var warm = Program.warmupSets(liftKind(), work);
        for (var i = 0; i < warm.size(); i++) {
            sets.add([warm[i][0], warm[i][1], 0]);
        }
        for (var i = 0; i < Program.WORK_SETS; i++) {
            sets.add([work, reps, 1]);
        }
        setIdx = 0;
        workDone = [] as Array<Number>;
    }

    function currentSet() as Array<Number>? {
        return setIdx < sets.size() ? sets[setIdx] : null;
    }

    // UP/DOWN on a working set changes it and the working sets after it.
    function adjustWeight(delta as Number) as Void {
        var s = currentSet();
        if (s == null || liftKind() == Program.KIND_BW) { return; }
        var w = s[0] + delta;
        if (w < 0) { w = 0; }
        if (s[2] != 1) {
            s[0] = w;
            return;
        }
        for (var i = setIdx; i < sets.size(); i++) {
            if (sets[i][2] == 1) { sets[i][0] = w; }
        }
    }

    function adjustReps(delta as Number) as Void {
        var s = currentSet();
        if (s == null) { return; }
        var r = s[1] + delta;
        s[1] = r < 1 ? 1 : r;
    }

    // Returns true when the next set is a working set (rest time). The strength block counts as
    // done (progression set) after the last working set; the pyramid that follows is bonus.
    function completeSet() as Boolean {
        var s = currentSet();
        if (s == null) { return false; }
        ensureRecording();
        if (testMode) {
            if (s[2] != 3) {   // warm-up: rest only before the first attempt
                lap(s[0], s[1], 0);
                setIdx += 1;
                return setIdx < sets.size() && sets[setIdx][2] == 3;
            }
            log(s[0], 1, 22, 0, 0);
            if (s[0] > testBest) { testBest = s[0]; }
            strengthDone = true;
            return testAfter(s[0], true);
        }
        lap(s[0], s[1], s[2] == 1 ? 1 : (s[2] == 2 ? 13 : 0));
        if (s[2] == 1) {
            if (s[0] < lowestWork) { lowestWork = s[0]; }
            if (s[1] < liftReps()) { allHit = false; }
            workDone.add(s[0]);
        }
        setIdx += 1;
        if (s[2] == 1 && setIdx >= sets.size()) {   // last working set: the pyramid follows
            var pyr = Program.pyramidSets(liftKind(), workDone, liftReps());
            for (var i = 0; i < pyr.size(); i++) { sets.add([pyr[i][0], pyr[i][1], 2]); }
        }
        if (setIdx >= sets.size() || sets[setIdx][2] == 2) {
            strengthDone = true;
        }
        return setIdx < sets.size() && sets[setIdx][2] == 1 && s[2] == 1;
    }

    // BACK on a pyramid set: skip the rest of the pyramid.
    function endPyramid() as Void {
        if (strengthDone && !testMode) { setIdx = sets.size(); }
    }

    function inPyramid() as Boolean {
        var s = currentSet();
        return s != null && s[2] == 2;
    }

    // Sets of a type up to and including the current one (upTo) or in the whole block.
    function typeCount(type as Number, upTo as Boolean) as Number {
        var n = 0;
        var end = upTo ? setIdx + 1 : sets.size();
        for (var i = 0; i < end && i < sets.size(); i++) {
            if (sets[i][2] == type) { n += 1; }
        }
        return n;
    }

    function workSetNumber() as Number { return typeCount(1, true); }
    function warmSetNumber() as Number { return typeCount(0, true); }
    function warmSetCount() as Number { return typeCount(0, false); }

    // ---- aux in pairs: moves 1+2 for 3 rounds, then 3+4 (user 12-22), no rest timer ----

    function auxTotal() as Number {
        return auxPairs().size() * AUX_ROUNDS;
    }

    function auxSlot(step as Number) as Array<Number> {
        return Program.auxSlot(step, auxPairs().size(), AUX_ROUNDS);
    }

    function auxCurrent() as Array {
        return auxPairs()[auxSlot(auxStep)[0]] as Array;
    }

    function auxNextMove() as Array {
        return auxPairs()[auxSlot(auxStep + 1)[0]] as Array;
    }

    function auxRound() as Number { return auxSlot(auxStep)[1]; }
    function auxPair() as Number { return auxSlot(auxStep)[2]; }

    // Step within the current pair (for the progress dots) and the pair's length.
    function auxPairStep() as Number {
        var p = auxPair();
        var i = auxStep;
        while (i > 0 && auxSlot(i - 1)[2] == p) { i -= 1; }
        return auxStep - i;
    }

    function auxPairLen() as Number {
        var n = auxPairs().size();
        return (n - auxPair() * 2 >= 2 ? 2 : 1) * AUX_ROUNDS;
    }

    // exercise field: 1 + slot, +10 when that slot holds the day's alternate move (0 = older builds).
    function auxNext() as Void {
        ensureRecording();
        var slot = auxSlot(auxStep)[0];
        var base = (dayInfo()[:aux] as Array)[slot] as Array;
        var alt = !((auxPairs()[slot] as Array)[0] as String).equals(base[0] as String);
        log(0, 0, 2, 1 + slot + (alt ? 10 : 0), 0);
        auxStep += 1;
        if (auxStep >= auxTotal()) {
            auxDone = true;
        }
    }

    // ---- recording ----

    function isRecording() as Boolean {
        return _session != null;
    }

    function ensureRecording() as Void {
        if (_session != null) { return; }
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        var yoga = mode == Program.MODE_YOGA;
        var walk = mode == Program.MODE_WALK;
        var s = ActivityRecording.createSession({
            :name => yoga ? "Yoga" : (mode == Program.MODE_HOME || walk ? modeName() : "Iron Coach"),
            :sport => walk ? Activity.SPORT_WALKING : Activity.SPORT_TRAINING,
            :subSport => yoga ? Activity.SUB_SPORT_YOGA
                : (walk ? Activity.SUB_SPORT_GENERIC : Activity.SUB_SPORT_STRENGTH_TRAINING)
        });
        // Sets go in per-second record fields, not laps: laps make Garmin Connect
        // read "Lap 1..." aloud on the phone. A new set = set_count goes up by one.
        var recOpt = { :mesgType => FitContributor.MESG_TYPE_RECORD };
        var sesOpt = { :mesgType => FitContributor.MESG_TYPE_SESSION };
        _fWeight = s.createField("set_weight", 0, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "lb" });
        _fReps = s.createField("set_reps", 1, FitContributor.DATA_TYPE_UINT8, recOpt);
        _fKind = s.createField("set_kind", 2, FitContributor.DATA_TYPE_UINT8, recOpt);
        _fCount = s.createField("set_count", 7, FitContributor.DATA_TYPE_UINT16, recOpt);
        _fDay = s.createField("lift_day", 3, FitContributor.DATA_TYPE_UINT8, sesOpt);
        _fWeek = s.createField("lift_week", 4, FitContributor.DATA_TYPE_UINT8, sesOpt);
        _fFlags = s.createField("done_flags", 5, FitContributor.DATA_TYPE_UINT8, sesOpt);
        _fHome = s.createField("at_home", 6, FitContributor.DATA_TYPE_UINT8, sesOpt);
        _fEx = s.createField("exercise", 8, FitContributor.DATA_TYPE_UINT8, recOpt);
        _fHold = s.createField("hold_s", 9, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "s" });
        _fMode = s.createField("session_mode", 10, FitContributor.DATA_TYPE_UINT8, sesOpt);
        _fWalk = s.createField("walk_steps", 11, FitContributor.DATA_TYPE_UINT32,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "steps" });
        _fVest = s.createField("vest_lb", 12, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "lb" });
        s.start();
        _session = s;
    }

    // kind: 0 warm-up set, 1 working set, 2 aux round, 3 knee move, 4 warm-up done, 5 power set,
    //       6 home set, 7 burnout reps, 8 hold (hold_s), 9 yoga pose (until 12-13a), 10-12 add-on sets,
    //       13 pyramid set, 22 max test attempt (reps 1 made / 0 missed),
    //       14 bonus set (until 12-23a; bonus moves now live in the separate Bonus app). exercise = item / pose index.
    function lap(weight as Number, reps as Number, kind as Number) as Void {
        log(weight, reps, kind, 0, 0);
    }

    function log(weight as Number, reps as Number, kind as Number, ex as Number, hold as Number) as Void {
        if (_session == null) { return; }
        (_fEx as FitContributor.Field).setData(ex);
        (_fHold as FitContributor.Field).setData(hold);
        (_fWeight as FitContributor.Field).setData(weight);
        (_fReps as FitContributor.Field).setData(reps);
        (_fKind as FitContributor.Field).setData(kind);
        _setCount += 1;
        (_fCount as FitContributor.Field).setData(_setCount);
        _repTotal += reps;
        if (weight > _topLb) { _topLb = weight; }
    }

    function flags() as Number {
        return (warmDone ? 1 : 0) + (strengthDone ? 2 : 0) + (auxDone ? 4 : 0)
            + (finDone ? 8 : 0) + (kneeDone ? 16 : 0) + (powerDone ? 32 : 0)
            + (yogaDone ? 64 : 0) + (homeDone ? 128 : 0);
    }

    // Save the activity and set next session's weight + rotation.
    function save() as Void {
        closeAddon();
        var recap = _session != null ? recapText() : null;
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            (_fDay as FitContributor.Field).setData(day + 1);
            (_fWeek as FitContributor.Field).setData(week);
            (_fFlags as FitContributor.Field).setData(flags());
            (_fHome as FitContributor.Field).setData(home ? 1 : 0);
            // session_mode: 0 lift, 1 yoga, 2-4 home, 5 walk, 6 vest walk, 7-9 bands A / bands B / run drills, 10 home B2
            (_fMode as FitContributor.Field).setData(mode == Program.MODE_HOME
                ? (homeIdx < Program.BANDS_A ? 2 + homeIdx : 4 + homeIdx)
                : (mode == Program.MODE_WALK ? (walkVest ? 6 : 5) : mode));
            (_fWalk as FitContributor.Field).setData(walkSteps.toNumber());
            (_fVest as FitContributor.Field).setData(mode == Program.MODE_WALK && walkVest ? Steps.VEST_LB : 0);
            s.stop();
            s.save();
            _session = null;
        }
        if (mode == Program.MODE_HOME) {
            applyHomeProgress();
            if (homeDone) { Application.Storage.setValue("homeDone", count("homeDone") + 1); }
        }
        if (yogaDone) { Application.Storage.setValue("yogaDone", count("yogaDone") + 1); }
        if (bandsDone) { Application.Storage.setValue("bandDone", count("bandDone") + 1); }   // bands A / B alternate
        if (mode == Program.MODE_WALK) {
            gpsOff();
            Application.Storage.deleteValue("walkRec");
            if (walkVest && walkSec >= 60) { StepStore.addVest(walkSec / 60); }   // grade boost
            // keep this walk's pace for the next calibration / step glance
            var n = walkSteps.toNumber();
            if (n >= Steps.CALIB_STEPS && walkSec >= 60) {
                Application.Storage.setValue(paceKey(), n * 60 / walkSec);
            }
        }
        if (testMode && testBest > 0) {   // the test replaces the day's 3x5: new max, rotation moves on
            Application.Storage.setValue("max" + day, testBest);
            Application.Storage.setValue("maxd" + day, today);
            Application.Storage.setValue("done", doneCount() + 1);
        } else if (strengthDone) {
            var step = lift()[4] as Number;
            var lowest = lowestWork == 9999 ? plannedWork() : lowestWork;
            if (week == 4) { lowest = baseWeight(); }
            Application.Storage.setValue(weightKey(),
                Program.nextBase(baseWeight(), step, week, lowest, allHit));
            Application.Storage.setValue("done", doneCount() + 1);
        }
        if (recap != null) { sendRecap(recap); }
    }

    // ---- Discord recap on save ----

    // A lift day with no main lift is named by what was done ("Knee night C", "Aux + Bands").
    function recapName() as String {
        if (testMode) { return liftName() + " max test"; }
        if (mode != Program.MODE_LIFT || strengthStarted) { return modeName(); }
        var parts = [] as Array<String>;
        if (auxStep > 0 || auxDone) { parts.add("Aux"); }
        if (drillsDone) { parts.add("Run Drills"); }
        if (bandsDone) { parts.add("Bands"); }
        var knee = kneeDone;
        for (var i = 0; i < kneeTicks.size(); i++) { if (kneeTicks[i]) { knee = true; } }
        if (knee) { parts.add("Knee night " + Program.nightLetter(night)); }
        if (parts.size() == 0) { return modeName(); }
        var out = parts[0];
        for (var i = 1; i < parts.size(); i++) { out += " + " + parts[i]; }
        return out;
    }

    // Built before the session stops (the activity info is still live).
    function recapText() as String {
        var info = Activity.getActivityInfo();
        var hr = (info != null && info.averageHeartRate != null) ? info.averageHeartRate as Number : 0;
        var sec = (info != null && info.timerTime != null) ? (info.timerTime as Number) / 1000 : 0;
        if (mode == Program.MODE_WALK) {
            var day = dailySteps();
            return Program.recapWalk(modeName(), walkSteps.toNumber(), walkSec, hr, day,
                Steps.nextText(day, walkSpm(), vestMinutesNow()));
        }
        if (testMode) { return Program.recapTest(liftName(), testBest, testOld, hr); }
        return Program.recapSets(recapName(), sec, hr, _setCount, _repTotal, _topLb,
            mode == Program.MODE_YOGA ? "poses" : "sets");
    }

    // Queue only: the background check (every 5 min) is the one sender, and it retries for 20 min
    // if the phone is out of reach. Sending here too posted every recap twice (12-12): the app
    // closed before the send confirmed, so the queued copy went out again.
    function sendRecap(msg as String) as Void {
        if (!StepSender.configured()) { return; }
        var st = StepStore.load();
        st["q"] = st["q"] instanceof String ? (st["q"] as String) + "
" + msg : msg;
        st["qt"] = StepStore.context()["min"];
        StepStore.save(st);
    }

    function discard() as Void {
        gpsOff();
        Application.Storage.deleteValue("walkRec");
        if (_session != null) {
            var s = _session as ActivityRecording.Session;
            s.stop();
            s.discard();
            _session = null;
        }
    }

    // ---- walk ----

    function paceKey() as String { return walkVest ? "vestSpm" : "walkSpm"; }

    function savedSpm() as Number { return count(paceKey()); }

    function gpsOn() as Void {
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    function gpsOff() as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function onPosition(info as Position.Info) as Void {}

    static function amSteps() as Number {
        return StepStore.steps();
    }

    function startWalk() as Void {
        Application.Storage.setValue("walkRec", Time.now().value());   // background check stays quiet
        _amStart = amSteps();
        walkSteps = 0.0;
        walkSec = 0;
        _lastTimer = 0;
        ensureRecording();
    }

    // Once a second while walking: add cadence x moving time (pauses don't count).
    function walkTick() as Void {
        var info = Activity.getActivityInfo();
        if (info == null || info.timerTime == null) { return; }
        var t = info.timerTime as Number;
        var dt = t - _lastTimer;
        _lastTimer = t;
        if (dt <= 0 || dt > 10000) { return; }
        walkSec = t / 1000;
        var cad = info.currentCadence;
        if (cad != null) { walkSteps += (cad as Number) * dt / 60000.0; }
    }

    // Steps today: the watch's counter, or the start count + this walk if that's ahead.
    function dailySteps() as Number {
        var am = amSteps();
        if (!isRecording() || mode != Program.MODE_WALK) { return am; }
        var est = _amStart + walkSteps.toNumber();
        return est > am ? est : am;
    }

    // Nudges + walk-detected messages off for today (tier alerts and the recap still come).
    function toggleSkipToday() as Void {
        if (StepStore.skipToday()) {
            Application.Storage.deleteValue("skipDay");
        } else {
            Application.Storage.setValue("skipDay", StepStore.today());
        }
    }

    function togglePause() as Void {
        if (_session == null) { return; }
        var s = _session as ActivityRecording.Session;
        if (s.isRecording()) { s.stop(); } else { s.start(); }
    }

    function walkPaused() as Boolean {
        return _session != null && !(_session as ActivityRecording.Session).isRecording();
    }

    // Vest minutes counted for today's grade, including the vest walk in progress.
    function vestMinutesNow() as Number {
        var m = StepStore.vestToday();
        if (mode == Program.MODE_WALK && walkVest && isRecording()) { m += walkSec / 60; }
        return m;
    }

    function walkSpm() as Number {
        return Steps.paceSpm(walkSteps.toNumber(), walkSec, savedSpm());
    }

    // ---- helpers ----

    static function count(key as String) as Number {
        var v = Application.Storage.getValue(key);
        return (v instanceof Number) ? v : 0;
    }

    static function doneCount() as Number {
        var v = Application.Storage.getValue("done");
        return (v instanceof Number) ? v : 0;
    }

    static function epochDay() as Number {
        var off = System.getClockTime().timeZoneOffset;
        return (Time.now().value() + off) / 86400;
    }
}
