import Toybox.Lang;

// The 4-day program from the "Pro Workout" sheet, the power block, and the IT band knee nights.
// Pure data and math only (no UI, no storage) so it can be unit tested.
// Media numbers index tools/moves_local.py / moves_example.py (-1 = no animation).
module Program {

    const VERSION = "12-23c";   // shown in the mode menu title: bump with each build you install

    const KIND_BAR = 0;   // barbell: warm-ups start at the empty bar
    const KIND_KB  = 1;   // kettlebell: weight is per bell
    const KIND_BW  = 2;   // bodyweight: reps only

    const WORK_SETS = 3;
    const REST_SECS = 120;   // rest after working sets only

    // Each day: name, gym lift, home lift, warm-up moves, aux pairs, finisher.
    // :alt (optional) = [aux index, name, target, media]: swapped in every other time the day comes up.
    // Lift = [name, kind, start weight, reps, step (+lb per completed session), note]
    // Aux  = [name, target, media]
    const DAYS = [
        {
            :name => "D1 Squat",
            :gym  => ["Front Squat", KIND_BAR, 135, 5, 10, "Power clean: bar to 95"],
            :home => ["Double-KB Front Squat", KIND_KB, 35, 5, 0, "Knees over toes"],
            :warm => ["Split stance Palloff press", "Knee + hip circles, pinch",
                      "Thoracic glides, back rolls", "Deep squat stretch",
                      "Spinal twist + open books", "Thread the needle"],
            :aux  => [["KB Top Press", "8 / arm", -1], ["2-Arm KB Swings", "15", -1],
                      ["SA Anti-Rotation", "10 / side", -1], ["Face Pulls", "15, band or cable", -1]],
            :fin  => "Bike 30 min or swim 15 min"
        },
        {
            :name => "D2 Bench",
            :gym  => ["Bench Press", KIND_BAR, 135, 5, 5, "Snatch balance 3x3"],
            :home => ["Ring Push-ups", KIND_BW, 0, 10, 0, "Then dips 2 x max"],
            :warm => ["Split stance Palloff press", "Spinal twist + open books",
                      "Band press primer", "Knee + hip circles, pinch",
                      "Prone IYTO", "Dowel scap lift + squeeze"],
            :aux  => [["SL Deadlift (slow)", "6 / leg", 25], ["Two-Arm Row", "10", -1],
                      ["Hip Thrusts", "10", -1], ["SL Stair Steps", "8 / leg", -1]],
            :alt  => [[0, "SL Deadlift (bar)", "6 / leg", 57]],
            :fin  => "Hip thrusts 10, KB windmill 8, hurricane press 8"
        },
        {
            :name => "D3 Deadlift",
            :gym  => ["Trap Bar Deadlift", KIND_BAR, 205, 5, 10, "RPE 7 max"],
            :home => ["Double-KB Deadlift", KIND_KB, 60, 5, 0, "Flat back, push floor"],
            :warm => ["Deep squat stretch", "Knee + hip circles, pinch",
                      "Split stance Palloff press", "Spinal twist + open books",
                      "Thoracic glides, back rolls", "Windmills"],
            // Reverse step-down lives in knee night C; pull-ups are on D1 + home (no repeats, 12-12)
            :aux  => [["Quarter Squat (fast)", "6, fast up", 76], ["Weighted Pull-up", "5", 55],
                      ["Suitcase Carry", "40 m / side", -1], ["Toes to Bar", "8", -1]],
            :alt  => [[0, "Box Squat (explode)", "5, fast up", 58]],
            :fin  => "Stairs 10 min or run 1-2 mi"
        },
        {
            :name => "D4 Press",
            :gym  => ["Overhead Press", KIND_BAR, 85, 5, 5, "Glutes tight, no lean"],
            :home => ["Double-KB Press", KIND_KB, 25, 5, 0, "Ribs down"],
            :warm => ["Thread the needle", "Spinal twist + open books",
                      "Band press primer", "Thoracic glides, back rolls",
                      "Prone IYTO", "Split stance Palloff press"],
            :aux  => [["Bulgarian Split Squat", "8 / leg", 26], ["Low Row", "10", -1],
                      ["Farmers Carry", "40 m", -1], ["KB Snatch", "6 / arm", -1]],
            :alt  => [[0, "OH Reverse Lunge", "8 / leg", 59]],
            :fin  => "Easy bike 15 min or mobility 5 min"
        }
    ];

    // Power block: after warm-up, before strength. Locked until Jan 1 2027 (knee first).
    // Broad + multi-direction jumps join from Jan 15 (after 2 weeks of easier jumps).
    // Power = [name, sets, target, media]
    const POWER_START_DAY = 20819;   // 2027-01-01
    const POWER_PHASE2_DAY = 20833;  // 2027-01-15
    const POWER_EASY = [
        ["Hang Power Clean", 3, "3 reps, bar to 95, fast elbows", 60],
        ["Lateral Pogos", 2, "30 s, quick feet", 21],
        ["Box Jumps", 3, "3 reps, step down", 22],
        ["Lateral Pogos", 2, "30 s, quick feet", 21]
    ];
    const POWER_FULL = [
        ["Hang Power Clean", 3, "3 reps, bar to 95, fast elbows", 60],
        ["Box Jumps", 3, "3 reps, step down", 22],
        ["Broad Jumps", 3, "3 reps, stick it", 23],
        ["Multi-dir Jumps", 3, "3 / direction", 24]
    ];

    // Knee nights rotate A, B, C starting Dec 10 2026 (matches Google Calendar).
    // Move = [name, sets, media, cue for moves without animation]
    const ROLL = ["Roll + Flex/Extend", "2 min, around the ITB", 7, ""];
    const KNEE_BASE = [
        [["RFE Split Squat", "2x8 / leg, slow down", 0, ""],
         ["Glute Med Band", "2x10 / leg", 8, ""],
         ["Copenhagen Short", "2x20 s / side", 9, ""],
         ROLL],
        [["Hip Ext to Abd", "2x8 / leg, band", 2, ""],
         ["Bridge + Squeeze", "2x10", 4, ""],
         ["Band TKE", "2x15 / leg", 10, ""],
         ["Slider Lunge", "2x8 / side", 5, ""],
         ["Hamstring Stretch", "30 s / leg", 11, ""],
         ROLL],
        [["Foot-Wall RDL", "2x8 / leg, KB", 3, ""],
         ["Reverse Step-down", "2x8 / leg, slow", 6, ""],
         ["Tib Raises", "2x12", 18, ""],
         ["Wall Calf Raise", "2x12 / leg", 19, ""],
         ["Banded Mini Squat", "2x10, knees out", 71, ""],
         ROLL]
    ];
    // Advanced: after 2 weeks with no knee pain.
    const KNEE_ADV = [
        [["RFE Split Squat", "3x8 / leg, slow down", 0, ""],
         ["Glute Med Band", "3x10 / leg", 8, ""],
         ["Copenhagen Bridge", "2x8 / side", 16, ""],
         ["Reverse Copenhagen", "2x8 / side", 17, ""],
         ROLL],
        [["Hip Ext to Abd", "3x8 / leg, band", 2, ""],
         ["SL Hamstring Bridge", "2x8 / leg", 12, ""],
         ["Spanish Squat", "2x10, slow down", 13, ""],
         ["Band TKE", "2x15 / leg", 10, ""],
         ["Slider Lunge", "2x8 / side", 5, ""],
         ["Hamstring Stretch", "30 s / leg", 11, ""],
         ROLL],
        [["Foot-Wall RDL", "3x8 / leg, KB", 3, ""],
         ["SL Box Lowers", "2x6 / leg", 14, ""],
         ["Nordic Curl", "2x4, slow", 15, ""],
         ["Tib Raises", "2x12", 18, ""],
         ["Wall Calf Raise", "2x12 / leg", 19, ""],
         ["Banded Mini Squat", "2x10, knees out", 71, ""],
         ROLL]
    ];
    const KNEE_EPOCH_DAY = 20797;   // 2026-12-10 = night A

    function round5(x as Float) as Number {
        return (((x / 5.0) + 0.5).toNumber()) * 5;
    }

    // Warm-up sets before the working sets: [[weight, reps], ...]. No rest timer on these.
    function warmupSets(kind as Number, work as Number) as Array<Array<Number> > {
        var out = [] as Array<Array<Number> >;
        if (kind == KIND_BW) {
            return out;
        }
        if (kind == KIND_KB) {
            if (work >= 20) {
                out.add([round5(work * 0.6), 5]);
            }
            return out;
        }
        out.add([45, 5]);
        var mid = round5(work * 0.6);
        if (mid >= 65 && mid < work) {
            out.add([mid, 5]);
        }
        var top = round5(work * 0.8);
        if (work >= 135 && top > mid && top < work) {
            out.add([top, 3]);
        }
        return out;
    }

    // Pyramid down (bonus, user 12-22b): the working sets you just did, in reverse, top weight
    // first (125, 135, 145 -> 145, 135, 125; 3 x 135 -> 3 more at 135). No warm-up weights.
    // [[weight, reps], ...]; bodyweight lifts get none. Never drives progression.
    function pyramidSets(kind as Number, done as Array<Number>, reps as Number) as Array<Array<Number> > {
        var out = [] as Array<Array<Number> >;
        if (kind == KIND_BW) { return out; }
        for (var i = done.size() - 1; i >= 0; i--) {
            out.add([done[i], reps]);
        }
        return out;
    }

    // Build week 1-3 from completed strength sessions (4 a week). The dead week has no main lift
    // since 12-23 (calendar: Forge, home strength, bands instead), so the app never counts a week 4;
    // plannedWeight's 60% week 4 stays for old data only.
    function weekOf(done as Number) as Number {
        return (done / 4) % 3 + 1;
    }

    // Rotation D1 > D2 > D3 > D4, starting where you left off (D3 Deadlift, Dec 2026).
    // Run it backwards or out of order any time with START on the day row.
    const START_DAY = 2;

    function suggestedDay(done as Number) as Number {
        return (done + START_DAY) % 4;
    }

    // Dead week: 60% of the working weight, no increase afterwards.
    function plannedWeight(kind as Number, base as Number, week as Number) as Number {
        if (week == 4 && kind != KIND_BW) {
            var w = round5(base * 0.6);
            return (kind == KIND_BAR && w < 45) ? 45 : w;
        }
        return base;
    }

    // Next base weight after a session. lowest = lightest working set actually done,
    // allHit = every working set done at full reps.
    function nextBase(base as Number, step as Number, week as Number,
            lowest as Number, allHit as Boolean) as Number {
        if (week == 4) {
            return base;
        }
        if (lowest < base) {
            return lowest;          // you dropped the weight: start there next time
        }
        return allHit ? base + step : base;
    }

    // ---- monthly max test (user 12-23): the gym lift of the day, one rep at a time ----
    // Starting maxes = the user's working maxes on 12-23 (front squat 225, bench 225, deadlift 315,
    // press 135). A test overwrites the lift's max. Attempt 1 = the current max, then +jump per make.
    const START_MAX = [225, 225, 315, 135];
    const TEST_JUMP = [10, 5, 10, 5];   // lb per made attempt: lower body 10, upper body 5
    const TEST_EVERY = 28;              // days: a lift is due once its last test is this old
    const TEST_REST = 180;              // rest before the first attempt and between attempts

    // Warm-up ladder: bar x5, 50% x5, 70% x3, 85% x1 of the current max (no repeats, all below it).
    function testWarmups(max as Number) as Array<Array<Number> > {
        var out = [[45, 5]] as Array<Array<Number> >;
        var pct = [0.5, 0.7, 0.85];
        var reps = [5, 3, 1];
        var last = 45;
        for (var i = 0; i < pct.size(); i++) {
            var w = round5(max * pct[i]);
            if (w > last && w < max) {
                out.add([w, reps[i]]);
                last = w;
            }
        }
        return out;
    }

    // Weight of the next attempt, 0 = test over. A make adds the jump (until the first miss).
    // The first miss gets one last try: halfway between the best make and the miss (down to 5 lb),
    // or one jump lighter when nothing was made yet. A make after a miss, or a second miss, ends it.
    function nextAttempt(last as Number, made as Boolean, best as Number, jump as Number,
            misses as Number) as Number {
        if (made) { return misses > 0 ? 0 : last + jump; }
        if (misses > 1) { return 0; }
        if (best == 0) { return last - jump > 45 ? last - jump : 0; }
        var mid = (best + last) / 10 * 5;
        return mid > best ? mid : 0;
    }

    function testDue(today as Number, lastDay as Number) as Boolean {
        return lastDay < 0 || today - lastDay >= TEST_EVERY;
    }

    // "Front Squat max test saved: 235 lb (was 225, +10). HR 118."
    function recapTest(lift as String, best as Number, old as Number, hr as Number) as String {
        var t = lift + " max test saved: ";
        if (best <= 0) {
            t += "no lift made (max stays " + old + ")";
        } else {
            var d = best - old;
            t += best + " lb (was " + old + ", " + (d >= 0 ? "+" : "") + d + ")";
        }
        return t + (hr > 0 ? ". HR " + hr + "." : ".");
    }

    function kneeNight(epochDay as Number) as Number {
        var d = (epochDay - KNEE_EPOCH_DAY) % 3;
        return d < 0 ? d + 3 : d;
    }

    function nightLetter(n as Number) as String {
        return ["A", "B", "C"][n] as String;
    }

    function kneeMoves(night as Number, advanced as Boolean) as Array {
        return (advanced ? KNEE_ADV : KNEE_BASE)[night] as Array;
    }

    // Power move for a day, or null while locked.
    function powerMove(day as Number, epochDay as Number) as Array? {
        if (epochDay < POWER_START_DAY) {
            return null;
        }
        return (epochDay < POWER_PHASE2_DAY ? POWER_EASY : POWER_FULL)[day] as Array;
    }

    // ---- session modes: row 0 on Today cycles D1-D4, Yoga, the home days, Walk, Vest Walk ----
    const MODE_LIFT = 0;
    const MODE_YOGA = 1;
    const MODE_HOME = 2;
    const MODE_WALK = 3;

    // Walking logic (tiers, pace, background checks) lives in Steps.mc.

    // Suggested session by weekday, Sunday first (draft, set when the week is planned).
    const WEEK_PLAN = [MODE_WALK, MODE_HOME, MODE_LIFT, MODE_LIFT, MODE_WALK, MODE_HOME, MODE_LIFT];   // yoga is an add-on row now

    function modeFor(weekday as Number) as Number {   // weekday: 1 = Sunday (Gregorian.Info.day_of_week)
        return WEEK_PLAN[(weekday + 6) % 7] as Number;
    }

    // ---- yoga: one pose per screen, START = next pose ----
    // No per-pose countdown or logging (user 12-22): the session's start/stop time is the record.
    // Pose = [name, cue, media]
    const YOGA_POSES = [
        ["Child's Pose", "Knees wide, melt the heart", 27],
        ["Side Child", "Walk hands to one side", 28],
        ["Cat-Cow", "Inhale drop, exhale round", 29],
        ["Knee Hover", "Toes under, knees lift", 30],
        ["Downward Dog", "Hips high and back", 31],
        ["Ragdoll Fold", "Knees bent, hold elbows", 32],
        ["Mountain Reach", "Feet together, palms up", 33],
        ["Fold + Half Lift", "Inhale long, exhale fold", 34],
        ["Plank", "Shoulders over wrists", 35],
        ["Cobra", "Elbows in, stay low", 36],
        ["3-Leg Dog Knee In", "Kick up, knee to nose", 37],
        ["Low Lunge", "Front knee over ankle", 38],
        ["High Lunge", "Arms up, squeeze thighs", 39],
        ["Knee to Elbow", "Same side, then cross", 40],
        ["Warrior II", "Front knee bent, arms wide", 41],
        ["Peaceful Warrior", "Front arm up and back", 42],
        ["Lunge Twist", "Hand down, arm to sky", 43],
        ["Side Angle", "Forearm on thigh, reach", 44],
        ["Side Plank", "Stack feet, hips up", 45],
        ["Wild Thing", "Step back, lift hips", 46],
        ["Seated Fold", "Flex feet, fold forward", 47],
        ["Seated Side Bend", "Reach over the long leg", 48],
        ["Seated Twist", "Hand to knee, look back", 49],
        ["Knees to Chest", "Rock side to side", 50],
        ["Rest", "Set an intention", 51]
    ];
    // Flow step = [pose, what to do]. Follows the 20-min morning flow, about 20 s a step.
    const YOGA_FLOW = [
        [0, "5 breaths"], [1, "Right, then left"], [2, "3 rounds"], [3, "5 breaths"],
        [4, "Pedal, then still"], [5, "Sway, then roll up"], [6, "Inhale, reach"],
        [7, "Exhale fold, inhale lift"], [8, "Tick-tock the heels"], [9, "Lower down, 1 breath"],
        // round 1: lunges
        [4, "Down dog"], [10, "Right leg"], [11, "Right foot up"], [12, "Big breath"], [9, "Plank, lower, cobra"],
        [4, "Down dog"], [10, "Left leg"], [11, "Left foot up"], [12, "Big breath"], [9, "King cobra"],
        // round 2: warriors
        [4, "Down dog"], [13, "Right knee"], [14, "Right foot front"], [15, "3 sweeps"], [16, "Right arm up"],
        [9, "Plank, lower, cobra"],
        [4, "Down dog"], [13, "Left knee"], [14, "Left foot front"], [15, "3 sweeps"], [16, "Left arm up"],
        [9, "Plank, lower, cobra"],
        // round 3: side angle + side plank
        [4, "Down dog"], [13, "Right knee"], [14, "Right foot front"], [15, "Inhale"], [17, "Exhale, your version"],
        [16, "Twist"], [18, "On the left hand"], [19, "Right foot back"], [9, "Plank, lower, cobra"],
        [4, "Down dog"], [13, "Left knee"], [14, "Left foot front"], [15, "Inhale"], [17, "Exhale, your version"],
        [16, "Twist"], [18, "On the right hand"], [19, "Left foot back"], [9, "Plank, lower, cobra"],
        // cool-down
        [4, "Walk to the top"], [5, "Roll up slowly"], [6, "Mountain, breathe"], [7, "Fold, step back, sit"],
        [20, "Flex feet, 5 breaths"], [21, "Right, then left"], [2, "3 rounds"], [22, "Left, then right"],
        [23, "Big stretch, then rock"], [24, "Hands on belly, breathe"]
    ];

    // ---- home strength: alternating A (push/pull) and B (legs/back) ----
    const HT_SETS = 0;      // sets x reps (weight 0 = bodyweight)
    const HT_BURN = 1;      // one max set: log the reps
    const HT_HOLD = 2;      // timed hold sets, target in seconds
    const HT_HOLDMAX = 3;   // hold to failure: log the seconds
    const HT_LADDER = 4;    // descending ladder: target = top rung, sets = rungs (0 = down to 1)
    // Item = [name, type, sets, target, weight lb, key, cue, paired with next, media (-1 = none)]
    // A burnout's key is its lift's key + "B" (it drives that lift's progression, if it has one).
    // Rotation: Home A vest > Home B (1 KB) > Home A bodyweight > Home B2 (2 KB) (homeRotation).
    // 0-2 + 6 = home strength (rotation), 3-4 = Maintenance bands (alternate), 5 = Run Drills.
    const HOME_NAMES = ["Home A Vest", "Home B", "Home A BW", "Bands A", "Bands B", "Run Drills", "Home B2"];
    const HOME_SUBS = ["Vest ladders", "Legs / back (1 KB)", "BW ladders", "Runner hips", "Runner legs", "Skips before a run", "Legs / back (2 KB)"];
    const HOME_B2 = 6;
    const BANDS_A = 3;
    const DRILLS = 5;
    const LADDER_MAX_TOP = 5;   // vest ladder grows 3-2-1 > 4-3-2-1 > 5-4-3-2-1
    const HOME = [
        [["Vest Pull-ups", HT_LADDER, 0, 3, 40, "pullV", "Vest on, ladder down to 1", true, 55],
         ["Vest Dips", HT_LADDER, 0, 3, 40, "dipV", "Vest on, same ladder", false, -1],
         ["Negative Pull-ups", HT_BURN, 1, 0, 0, "pullVB", "Vest off, 5 s down, to failure", false, 56],
         ["Weighted Knee Raise", HT_SETS, 3, 8, 15, "wkr", "DB between feet, tuck pelvis", false, 54],
         ["Plank", HT_HOLD, 2, 60, 0, "plank", "Squeeze glutes, ribs down", false, -1],
         ["Plank Burnout", HT_HOLDMAX, 1, 0, 0, "plankB", "Hold to failure", false, -1],
         ["Vest Push-ups", HT_SETS, 3, 8, 40, "pushV", "Vest on, chest to fist height", false, -1]],
        [["Back Extension", HT_SETS, 3, 10, 0, "bext", "Squeeze glutes at the top", false, -1],
         ["Lunge (1 KB)", HT_SETS, 3, 6, 60, "lunge", "One KB at the chest, 6 / leg", false, -1],
         ["SL Deadlift", HT_SETS, 3, 8, 25, "sldl", "KB 25-60, 8 / leg, slow", false, 57],
         ["Wall Sit", HT_HOLD, 2, 60, 0, "wall", "Thighs parallel", false, -1],
         ["Wall Sit Burnout", HT_HOLDMAX, 1, 0, 0, "wallB", "Hold to failure", false, -1],
         ["KB Gorilla Row", HT_SETS, 3, 10, 35, "grow", "Hinge, row one KB at a time, 10 / arm", false, -1],
         ["Single KB Swing", HT_SETS, 3, 10, 35, "swing1", "One hand, snap the hips, 8-10 max", false, -1]],
        [["Pull-ups", HT_LADDER, 5, 8, 0, "pullL", "8-7-6-5-4, dips between", true, 52],
         ["Dips", HT_LADDER, 5, 8, 0, "dipL", "8-7-6-5-4, full lockout", false, -1],
         ["OH Reverse Lunge", HT_SETS, 3, 8, 25, "ohl", "DB/KB overhead, 8 / leg", false, 59],
         ["Negative Pull-ups", HT_BURN, 1, 0, 0, "pullLB", "5 s down, to failure", false, 56],
         ["Hanging Leg Raise", HT_SETS, 3, 8, 0, "hlr", "No swing, toes up", false, 53],
         ["Plank", HT_HOLD, 2, 60, 0, "plank", "Squeeze glutes, ribs down", false, -1],
         ["Plank Burnout", HT_HOLDMAX, 1, 0, 0, "plankB", "Hold to failure", false, -1],
         ["Push-ups", HT_SETS, 3, 15, 0, "pushB", "Full range, body straight", false, -1]],
        // Maintenance (runner longevity, mini band). Jumping squats wait for the power block (Jan 1).
        [["Banded Knee Raise", HT_SETS, 2, 10, 0, "bkr", "Band at feet, stand tall, 10 / leg", false, 61],
         ["Band Side Shuffle", HT_SETS, 2, 10, 0, "bshuf", "Wide and low, 10 steps / way", false, 63],
         ["Banded Side Plank", HT_HOLD, 2, 30, 0, "bsp", "Top knee lifts, 30 s / side", false, 64],
         ["Banded Back Kick", HT_SETS, 2, 10, 0, "bbk", "Kick back and out, 10 / leg", false, 65]],
        [["Band Knee Drive", HT_SETS, 2, 10, 0, "bkd", "Drive the knee up, 10 / leg", false, 66],
         ["Band Side Steps", HT_SETS, 2, 8, 0, "bstep", "Toes forward, 8 / way", false, 67],
         ["Standing Hip Abduction", HT_SETS, 2, 10, 0, "bsha", "Leg out to the side, 10 / leg", false, 68],
         ["Lateral Squat Walk", HT_SETS, 2, 8, 0, "blsw", "Stay low, 8 / way", false, 69],
         ["Squat + Leg Abduction", HT_SETS, 2, 10, 0, "bsla", "Squat, lift a leg out, alternate", false, 70],
         ["Banded Mini Squat", HT_SETS, 2, 10, 0, "bms", "Push the knees out", false, 71]],
        // Run Drills: ~5 min before a run or walk
        [["A-Skip", HT_HOLD, 2, 20, 0, "askip", "Knee drive, active foot strike", false, 72],
         ["B-Skip", HT_HOLD, 2, 20, 0, "bskip", "Reach out, paw the ground back", false, 73],
         ["C-Skip", HT_HOLD, 2, 20, 0, "cskip", "Hip control, foot under you", false, 74],
         ["D-Skip", HT_HOLD, 2, 20, 0, "dskip", "Quick, stiff ankles", false, 75]],
        // Home B2 (HOME_B2): Home B with two KBs. Shared keys keep one progression per move.
        [["Back Extension", HT_SETS, 3, 10, 0, "bext", "Squeeze glutes at the top", false, -1],
         ["Lunge (2 KB)", HT_SETS, 3, 6, 25, "lunge2", "KB each hand (lb per hand), 6 / leg", false, -1],
         ["SL Deadlift", HT_SETS, 3, 8, 25, "sldl", "KB 25-60, 8 / leg, slow", false, 57],
         ["Wall Sit", HT_HOLD, 2, 60, 0, "wall", "Thighs parallel", false, -1],
         ["Wall Sit Burnout", HT_HOLDMAX, 1, 0, 0, "wallB", "Hold to failure", false, -1],
         ["KB Gorilla Row", HT_SETS, 3, 10, 35, "grow", "Hinge, row one KB at a time, 10 / arm", false, -1],
         ["Two-Hand KB Swing", HT_SETS, 3, 10, 60, "swing2", "Two hands, snap the hips, 8-10 max", false, -1]]
    ];

    // Which HOME list comes next, from completed home sessions: A vest, B, A bodyweight, B2.
    function homeRotation(done as Number) as Number {
        return [0, 1, 2, HOME_B2][done % 4] as Number;
    }

    // Sets an item has today. Ladders with sets = 0 run from the top rung down to 1.
    function homeSetCount(item as Array, top as Number) as Number {
        if ((item[1] as Number) == HT_LADDER && (item[2] as Number) == 0) { return top; }
        return item[2] as Number;
    }

    // Reps for set s (1-based): ladders step down one rep per set.
    function homeGoal(item as Array, top as Number, s as Number) as Number {
        return (item[1] as Number) == HT_LADDER ? top - (s - 1) : top;
    }

    // Vest ladder: add a rung on top once every rung was hit. Fixed ladders don't move.
    function nextLadderTop(item as Array, top as Number, allHit as Boolean) as Number {
        if ((item[2] as Number) != 0) { return top; }
        return (allHit && top < LADDER_MAX_TOP) ? top + 1 : top;
    }

    // Step list [item, set number, round]: a circuit (user 12-12). Each round does one set of every
    // item in list order, so muscle groups alternate. Rounds = the most sets any item has; an item
    // with fewer sets drops out of the later rounds. A hold-to-failure (HT_HOLDMAX) takes its slot in
    // the LAST round (Home B: round 3's wall sit is the burnout). Max-rep finishers (HT_BURN, the
    // negatives) come after the last round. No rest timer between moves or rounds.
    function homeSteps(items as Array, counts as Array<Number>) as Array<Array<Number> > {
        var rounds = homeRounds(items, counts);
        var out = [] as Array<Array<Number> >;
        for (var r = 1; r <= rounds; r++) {
            for (var i = 0; i < items.size(); i++) {
                var t = (items[i] as Array)[1] as Number;
                if (t == HT_BURN || counts[i] <= 0) { continue; }
                if (t == HT_HOLDMAX) {
                    if (r == rounds) { out.add([i, 1, r]); }
                } else if (r <= counts[i]) {
                    out.add([i, r, r]);
                }
            }
        }
        for (var i = 0; i < items.size(); i++) {
            if (((items[i] as Array)[1] as Number) != HT_BURN) { continue; }
            for (var s = 1; s <= counts[i]; s++) { out.add([i, s, rounds + 1]); }
        }
        return out;
    }

    function homeRounds(items as Array, counts as Array<Number>) as Number {
        var rounds = 1;
        for (var i = 0; i < items.size(); i++) {
            var t = (items[i] as Array)[1] as Number;
            if (t != HT_BURN && t != HT_HOLDMAX && counts[i] > rounds) { rounds = counts[i]; }
        }
        return rounds;
    }

    // 5x5 -> 5x6 -> 5x7 -> 5x8: +1 rep when every set was hit and the burnout reached 10.
    function nextSetReps(reps as Number, allHit as Boolean, burnout as Number) as Number {
        return (allHit && burnout >= 10 && reps < 8) ? reps + 1 : reps;
    }

    // Hold sets: +10 s once the burnout hold beats the target by 30 s.
    function nextHold(target as Number, burnout as Number) as Number {
        return burnout >= target + 30 ? target + 10 : target;
    }

    // ---- Discord recaps (sent when a session is saved) ----

    // 990 -> "16m", 4800 -> "1:20"
    function fmtDur(sec as Number) as String {
        var m = (sec + 30) / 60;
        return m < 60 ? m + "m" : (m / 60) + ":" + (m % 60).format("%02d");
    }

    // "Walk saved: 1,805 steps in 16m (113 spm), HR 89. Today 7,641 steps, B 10k in 22m."
    function recapWalk(name as String, steps as Number, sec as Number, hr as Number,
            daySteps as Number, next as String) as String {
        var t = name + " saved: " + Steps.fmtSteps(steps) + " steps in " + fmtDur(sec);
        if (sec >= 60) { t += " (" + (steps * 60 / sec) + " spm)"; }
        if (hr > 0) { t += ", HR " + hr; }
        return t + ". Today " + Steps.fmtSteps(daySteps) + " steps, " + next + ".";
    }

    // "Home B saved: 24m, 14 sets, 112 reps, top 60 lb, HR 92."  (yoga: unit "poses", no reps)
    function recapSets(name as String, sec as Number, hr as Number, sets as Number,
            reps as Number, topLb as Number, unit as String) as String {
        var t = name + " saved: " + fmtDur(sec);
        if (sets > 0) { t += ", " + sets + " " + unit; }
        if (reps > 0) { t += ", " + reps + " reps"; }
        if (topLb > 0) { t += ", top " + topLb + " lb"; }
        if (hr > 0) { t += ", HR " + hr; }
        return t + ".";
    }

    // Aux in pairs (user 12-22): moves 1+2 back and forth for `rounds` rounds, then 3+4 (an odd
    // last move goes alone). Returns [move index, round (1-based), pair (0-based)] for a step.
    function auxSlot(step as Number, n as Number, rounds as Number) as Array<Number> {
        var start = 0;
        while (start < n) {
            var size = n - start >= 2 ? 2 : 1;
            if (step < size * rounds) {
                return [start + step % size, step / size + 1, start / 2];
            }
            step -= size * rounds;
            start += size;
        }
        return [n - 1, rounds, (n - 1) / 2];
    }

    // Aux for lift day d. A day's :alt moves replace theirs every other time the day comes up
    // (done = completed strength sessions; days rotate D1-D4, so done / 4 = times through).
    function auxFor(d as Number, done as Number) as Array {
        var day = DAYS[d] as Dictionary;
        var aux = day[:aux] as Array;
        var alt = day[:alt];
        if (alt == null || (done / 4) % 2 == 0) { return aux; }
        var out = [] as Array;
        for (var i = 0; i < aux.size(); i++) { out.add(aux[i]); }
        var alts = alt as Array;
        for (var i = 0; i < alts.size(); i++) {
            var a = alts[i] as Array;
            out[a[0] as Number] = [a[1], a[2], a[3]];
        }
        return out;
    }
}
