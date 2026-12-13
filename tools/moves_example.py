"""Animated moves: which video and which seconds to cut (EXAMPLE, no real sources).

Copy this file to tools/moves_local.py (git-ignored) and fill in your own videos:
video_id is any text that appears in the video's file name under --dir (an Instagram or
YouTube ID works well). None = draw a placeholder card. Keep the order: the index is the
media number used in source/Program.mc, so add new moves at the end.

(name, video_id, start_s, end_s, frac)
frac: where to place the 3:4 crop (tall video: 0 = top, 1 = bottom; wide video: 0 = left, 1 = right).
"""

MOVES = [
    ("Split squat", None, 0, 0, 0.5),           # 0
    ("Thomas stretch", None, 0, 0, 0.5),        # 1
    ("Hip ext + abd", None, 0, 0, 0.5),         # 2
    ("Foot-wall RDL", None, 0, 0, 0.5),         # 3
    ("Bridge squeeze", None, 0, 0, 0.5),        # 4
    ("Slider lunge", None, 0, 0, 0.5),          # 5
    ("Step-down", None, 0, 0, 0.5),             # 6
    ("Roll + flex/extend", None, 0, 0, 0.5),    # 7
    ("Glute med band", None, 0, 0, 0.5),        # 8
    ("Copenhagen short", None, 0, 0, 0.5),      # 9
    ("Band TKE", None, 0, 0, 0.5),              # 10
    ("Hamstring stretch", None, 0, 0, 0.5),     # 11
    ("SL ham bridge", None, 0, 0, 0.5),         # 12
    ("Spanish squat", None, 0, 0, 0.5),         # 13
    ("SL box lowers", None, 0, 0, 0.5),         # 14
    ("Nordic curl", None, 0, 0, 0.5),           # 15
    ("Copenhagen bridge", None, 0, 0, 0.5),     # 16
    ("Reverse Copenhagen", None, 0, 0, 0.5),    # 17
    ("Tib raises", None, 0, 0, 0.5),            # 18
    ("Wall calf raise", None, 0, 0, 0.5),       # 19
    ("Bent-knee calf", None, 0, 0, 0.5),        # 20
    ("Lateral pogos", None, 0, 0, 0.5),         # 21
    ("Box jumps", None, 0, 0, 0.5),             # 22
    ("Broad jumps", None, 0, 0, 0.5),           # 23
    ("Multi-dir jumps", None, 0, 0, 0.5),       # 24
    ("Eccentric SL RDL", None, 0, 0, 0.5),      # 25
    ("Dynamic Bulgarian", None, 0, 0, 0.5),     # 26
    # Yoga poses: 6th value = (x, y, w, h) crop box as fractions of a wide video -> 240x180, 4 frames
    ("Child's pose", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),        # 27
    ("Side child stretch", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),  # 28
    ("Cat-cow", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),             # 29
    ("Knee hover", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 30
    ("Downward dog", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),        # 31
    ("Ragdoll fold", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),        # 32
    ("Mountain reach", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),      # 33
    ("Fold + half lift", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),    # 34
    ("Plank", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),               # 35
    ("Cobra", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),               # 36
    ("3-leg dog knee in", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),   # 37
    ("Low lunge", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),           # 38
    ("High lunge", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 39
    ("Knee to elbow", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),       # 40
    ("Warrior II", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 41
    ("Peaceful warrior", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),    # 42
    ("Lunge twist", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),         # 43
    ("Side angle", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 44
    ("Side plank", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 45
    ("Wild thing", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),          # 46
    ("Seated fold", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),         # 47
    ("Seated side bend", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),    # 48
    ("Seated twist", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),        # 49
    ("Knees to chest", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),      # 50
    ("Rest", None, 0, 0, 0.5, (0.21, 0.12, 0.64, 0.853)),                # 51
    ("Pull-ups", None, 0, 0, 0.5),                       # 52
    ("Leg raise", None, 0, 0, 0.5),                         # 53
    ("Weighted knee raise", None, 0, 0, 0.5),               # 54
    ("Weighted pull-up", None, 0, 0, 0.5),                  # 55
    ("Negative pull-up", None, 0, 0, 0.5),                  # 56
    ("SL deadlift bar", None, 0, 0, 0.5),                   # 57
    ("Box squat explode", None, 0, 0, 0.5),                 # 58
    ("OH reverse lunge", None, 0, 0, 0.5),                  # 59
    ("Hang power clean", None, 0, 0, 0.5),                  # 60
    ("Banded knee raise", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),          # 61
    ("Single-leg band reach", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),      # 62
    ("Band side shuffle", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),          # 63
    ("Banded side plank", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),          # 64
    ("Banded back kick", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),           # 65
    ("Band knee drive", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),            # 66
    ("Band side steps", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),            # 67
    ("Standing hip abduction", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),     # 68
    ("Lateral squat walk", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),         # 69
    ("Squat + leg abduction", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),      # 70
    ("Banded mini squat", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),          # 71
    ("A-skip", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),                     # 72
    ("B-skip", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),                     # 73
    ("C-skip", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),                     # 74
    ("D-skip", None, 0, 0, 0.5, (0.0, 0.0, 0.5625, 1.0)),                     # 75
    ("Quarter squat", None, 0, 0, 0.5),                     # 76
]
