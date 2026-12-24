# Iron Coach

A Connect IQ watch app for triathlon-style training: a 4-day strength program (3 build weeks, then a dead week with no main lift that lives on the calendar), IT band knee rehab nights, a yoga flow, home strength days, and step-tier walks. (Formerly Lift Coach.) Made for the Garmin Instinct 3 AMOLED.

![Today, warm-up, strength set, rest timer](docs/screens.png)

## What it does

- **Today screen:** day (D1 Squat, D2 Bench, D3 Deadlift, D4 Press), week of the cycle, gym or home, and a check for each part: warm-up, strength, aux pairs, bonus sets, knee night.
- **Warm-up checklist:** 6 mobility moves for the day. START ticks one.
- **Strength block:** one set per screen with weight and reps filled in. START = done as shown, UP/DOWN = ±5 lb, hold UP = one rep less. Warm-up sets go straight to the next set; a **2:00 rest timer runs only between working sets** and buzzes when it ends.
- **Pyramid down (bonus):** after the 3 working sets, your working sets again in reverse, top weight first (125, 135, 145 -> 145, 135, 125; 3 x 135 -> 3 more at 135). START per set, UP/DOWN weight, hold UP one rep less, BACK ends the pyramid. Logged as bonus: never changes progression.
- **Max test (monthly):** a **Max test** row on a gym lift day (orange "Max test due" once the lift's last test is 28+ days old). It replaces that day's 3x5: warm-up ladder (bar x5, 50% x5, 70% x3, 85% x1 of your max), then singles starting at your current max, +10 lb (squat, deadlift) or +5 lb (bench, press) per make, 3:00 rest before each attempt. START = made, hold UP = missed, UP/DOWN = 5 lb. The first miss gets one last try halfway back; a make after a miss or a second miss ends it. Save stores the best make as the new max (starting maxes: front squat 225, bench 225, deadlift 315, press 135) and moves the rotation on; working weights don't change. Logged as `set_kind` 22 (reps 1 made / 0 missed); the nightly posts it and the dashboard uses it as the tested max.
- **Aux pairs:** moves 1+2 back and forth for 3 rounds, then 3+4 for 3 rounds (2 stations at a time), no timer.
- **Bonus sets (any screen):** a Bonus row on every Today screen. Pick a move (last used on top): gym machines on a lift day at the gym (hip thrust, leg extension, leg curl, hip abductor, hip adductor), home moves any time (dips, rope dips, pull-ups, weighted pull-ups, ab slider, back extension, weighted back extension, side leg raise, single-leg deadlift, pistol squat, BOSU pistol squat; these show at the gym too). Log as many sets as you want: UP/DOWN reps, hold UP weight, START logs, BACK done. Each move opens with the reps and weight you did last time.
- **Power block:** one jump move per day (box jumps, lateral pogos, then broad and multi-direction jumps), sets with no timer. Locked until Jan 1, 2027; broad and multi-direction jumps join on Jan 15.
- **Session types:** row 0 on Today cycles D1-D4, **Yoga**, **Home A Vest**, **Home B**, **Home A BW**, **Walk** and **Vest Walk**. The app suggests one by weekday (`Program.WEEK_PLAN`); home days rotate A Vest > B > A BW > B.
- **Yoga:** a 60-step flow, one pose per screen with a looping clip, the side or breath count, and a form cue, as a guide only. The recording starts when the screen opens and the top line shows the session clock; nothing is logged per pose. START or DOWN = next pose, UP = back. Saves a **Yoga** activity.
- **Home A Vest:** weighted-vest pull-up / dip ladder 3-2-1, alternating rung by rung. Hit every rung and it grows to 4-3-2-1, then 5-4-3-2-1. Negative pull-ups to failure, weighted knee raises 3x8 (DB, starts 15 lb), plank 2 x 1:00 plus a burnout hold. Logged at the 40 lb vest weight.
- **Home A BW:** bodyweight pull-up / dip ladder 8-7-6-5-4 (fixed), negative pull-ups to failure, hanging leg raises 3x8, plank 2 x 1:00 plus a burnout hold.
- **Home B (legs/back):** back extensions, weighted lunges, single-leg deadlift, wall sit 2 x 1:00 plus a burnout hold, KB swings. UP/DOWN logs the reps you actually got; hold UP changes the weight in 5 lb steps.
- **Walk / Vest Walk:** records a GPS walk. The big number is today's total steps with a grade: C 10k (minimum), B 15k, A 20k, A+ 25k, A+++ 30k. Walk steps come from the live cadence every second. After the first 100 steps the walk's own pace drives the estimates, e.g. "B 15k in 48m". Buzz every 1,000 steps with the time to the next tier; a longer buzz and tone at each tier. START pauses/resumes, BACK saves. The vest walk logs 40 lb. Your pace is saved for the next walk.
- **Vest boost:** once the day has 10k steps, Vest Walk minutes raise the grade: 20 min = +1, 30 = +2, 45+ = +3 (max A+++). Shown as e.g. "grade A (11,200 steps + vest 32 min)".
- **All-day step alerts (no start/stop):** a background check every 5 minutes reads today's steps and posts to a Discord webhook; your phone's Discord notification is mirrored to the watch with a buzz (Connect IQ background apps can't buzz the watch directly). It sends: walk detected (with time to the next tier), each 1,000 steps while you're walking, each tier, behind-pace nudges at 11:30, 2, 4 and 6 (plus 9 AM on weekends) only when you're behind the pace for 10k by midnight, and a recap at about 11:50 PM (the day ends with the 11:59 PM nightly report). It learns your walking pace from fully-walking 5-minute stretches. Quiet before 6 AM, and while a Walk session is recording (that buzzes on its own). On Today in Walk mode: **Nudges: on/off today** and **Send test alert**. Open the app once after installing to start the checks.
- **Home progression:** 5x5 becomes 5x6 (up to 5x8) once every set is hit and the burnout reaches 10. Hold sets add 10 s once the burnout hold beats the target by 30 s. Burnout bests show on screen.
- **Knee night A/B/C:** tonight's IT band moves with a looping animation. The nights rotate every day (A = Dec 10, 2026). Hold UP to pick a night or switch Base/Advanced (advanced = after 2 weeks without knee pain). Moves without a video show a cue card.
- **Aux moves with a video** (single-leg RDL, reverse step-down, Bulgarian split squat) show the animation too.
- **Saves a Strength Training activity** with heart rate. Sets are stored in per-second record fields (`set_count` goes up by one per set, with `set_weight`, `set_reps`, `set_kind`: 0 warm-up, 1 working, 2 aux, 3 knee, 4 warm-up done, 5 power, 6 home set, 7 burnout reps, 8 hold, 9 yoga pose (old builds), 10-12 add-on sets, 13 pyramid set, 14 bonus set, 22 max test attempt, plus `exercise` and `hold_s`). No laps, so Garmin Connect doesn't read "Lap 1..." aloud on your phone. The session gets `lift_day`, `lift_week`, `done_flags`, `at_home`, `session_mode` (0 lift, 1 yoga, 2-4 home A Vest/B/A BW, 5 walk, 6 vest walk), and for walks `walk_steps` and `vest_lb`.
- **Progression:** all working sets at full reps adds 10 lb (squat, deadlift) or 5 lb (bench, press) next time. Lower the weight and it starts there next time. Week 1-2-3 repeats; the dead week has no main lift (Forge, home strength, bands), so the app has no light week.

Buttons: UP/DOWN move, START selects, BACK opens Save / Keep going / Discard.

## Animations (kept out of git)

The move animations are cut from exercise videos that belong to their creators, so neither the videos, the frames nor the list of sources are in this repo. `tools/moves_example.py` shows the format with every move set to a placeholder. Copy it to `tools/moves_local.py` (git-ignored), fill in your own videos (an ID from the file name plus the seconds to cut), then:

```
python tools/make_media.py --dir "C:/path/to/videos" --dir "C:/more/videos"   # finds each video by ID, 6 frames per move
python tools/make_media.py                             # placeholders, no videos needed
```


This writes `resources-media/` and `source-media/Media.mc` (both git-ignored). Run it once before the first build. Needs Python with Pillow, plus ffmpeg for `--dir`.

## Build and test

```
monkeyc -f monkey.jungle -d instinct3amoled45mm -o bin/LiftCoach-instinct3amoled45mm.prg -y developer_key.der
monkeyc -f monkey.jungle -d instinct3amoled45mm -o bin/test.prg -y developer_key.der -t
monkeydo bin/test.prg instinct3amoled45mm /t
```

In Git Bash, set `MSYS_NO_PATHCONV=1` for the `/t` flag.

## Install

**Step alerts webhook (kept out of git):** put your Discord webhook in `tools/secrets_local.json` as `{"webhook": "https://discord.com/api/webhooks/..."}` (gitignored), then run `python tools/make_secrets.py` before building. It writes `source-secrets/Secrets.mc` (gitignored). Without a webhook, run the script anyway: the app builds and simply sends nothing. Turn on the commit guard once per clone with `git config core.hooksPath .githooks`; it blocks any commit containing a webhook URL or those files. If the compiler runs out of memory, set `_JAVA_OPTIONS=-Xmx3g`.

Copy `bin/LiftCoach-instinct3amoled45mm.prg` to the watch's `GARMIN\Apps` folder and unplug. It shows up in the apps list as **Iron Coach**.

## Program

Weights, exercises and knee nights live in `source/Program.mc`. Starting weights are for a comeback after time off: front squat 135, bench 135, trap bar deadlift 205, press 85. Home days swap in kettlebell and bodyweight lifts.
