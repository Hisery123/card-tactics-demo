"""Pose tables for the forest_v1 characters (used by build_forest_characters.py).

A clip is (loop, [(frame, pose), ...]) at 24 fps. A pose maps bone names to a
list of (axis, degrees) rotations in character space, applied in order, plus
optional "<bone>_loc" offsets in metres for root / pelvis / q_hips.

Character space: X = the character's left, Y = backwards, Z = up. Every limb
hangs down at rest, so for any limb bone "x negative" swings it forwards and
"y negative (left) / positive (right)" lifts it sideways; rotations of a child
are expressed in the frame carried along by its parent.

Humanoid clips reuse the base poses of build_character_animations.py; bones a
rig does not have are skipped, which is how the dryad shares both tables.
"""

import importlib.util
import os

_spec = importlib.util.spec_from_file_location("base_rig", os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_character_animations.py"))
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)
sides, mirror = base.sides, base.mirror
N = {}


def merge(*poses):
    out = {}
    for pose in poses:
        out.update(pose)
    return out


# ------------------------------------------------------------------ humanoid
# Bow hand is the left hand; `weapon.L` counter-rotates so the bow stays upright.
STANCE = {"pelvis": [("z", -14)], "thigh.L": [("x", -14)], "shin.L": [("x", 8)], "thigh.R": [("x", 10), ("y", 8)], "shin.R": [("x", 6)]}
BOW_NOCK = merge(STANCE, {"chest": [("z", -18)], "head": [("z", 20)],
                          "upper_arm.L": [("x", -62), ("z", 24)], "forearm.L": [("x", -18)], "weapon.L": [("x", 74)],
                          "upper_arm.R": [("x", -58), ("z", -18)], "forearm.R": [("x", -62)]})
BOW_DRAW = merge(STANCE, {"chest": [("z", -30)], "spine": [("x", -4)], "head": [("z", 30)],
                          "upper_arm.L": [("x", -86), ("z", 36)], "forearm.L": [("x", -4)], "weapon.L": [("x", 88)],
                          "upper_arm.R": [("y", 72), ("z", 14)], "forearm.R": [("x", -128)]})
BOW_RELEASE = merge(STANCE, {"chest": [("z", -34)], "spine": [("x", -6)], "head": [("z", 32)],
                             "upper_arm.L": [("x", -88), ("z", 40)], "forearm.L": [("x", -2)], "weapon.L": [("x", 96)],
                             "upper_arm.R": [("y", 84), ("z", 38)], "forearm.R": [("x", -70)]})


def tilt(pose, degrees):
    """Aims a bow pose upwards by leaning the trunk back and lifting the bow arm."""
    out = dict(pose)
    out["spine"] = [("x", -degrees * 0.55)]
    out["upper_arm.L"] = [(axis, angle - degrees * 0.6 if axis == "x" else angle) for axis, angle in pose["upper_arm.L"]]
    return out


HUMAN_EXTRA = {
    "BowShot": (False, [(0, N), (5, BOW_NOCK), (10, BOW_DRAW), (12, BOW_DRAW), (14, BOW_RELEASE), (22, N)]),
    "PowerShot": (False, [(0, N), (6, BOW_NOCK), (13, BOW_DRAW), (19, merge(BOW_DRAW, {"spine": [("x", -8)]})), (21, BOW_RELEASE),
                          (24, BOW_RELEASE), (32, N)]),
    "Volley": (False, [(0, N), (6, tilt(BOW_NOCK, 30)), (11, tilt(BOW_DRAW, 34)), (13, tilt(BOW_RELEASE, 34)), (17, tilt(BOW_DRAW, 30)),
                       (19, tilt(BOW_RELEASE, 30)), (23, tilt(BOW_DRAW, 26)), (25, tilt(BOW_RELEASE, 26)), (34, N)]),
    "Charge": (False, [(0, N), (8, BOW_NOCK), (18, BOW_DRAW), (30, merge(BOW_DRAW, {"spine": [("x", -7)]})), (44, BOW_DRAW), (52, N)]),
    "Guard": (False, [(0, N),
                      (5, {"upper_arm.L": [("x", -62), ("z", -34)], "forearm.L": [("x", -96)], "upper_arm.R": [("x", -30)], "forearm.R": [("x", -70)],
                           "spine": [("x", 10)], "head": [("x", 8)], "thigh.L": [("x", -22)], "shin.L": [("x", 30)], "thigh.R": [("x", 8)],
                           "shin.R": [("x", 22)], "pelvis_loc": (0, 0.02, -0.07)}),
                      (15, {"upper_arm.L": [("x", -66), ("z", -36)], "forearm.L": [("x", -100)], "upper_arm.R": [("x", -30)], "forearm.R": [("x", -72)],
                            "spine": [("x", 12)], "head": [("x", 8)], "thigh.L": [("x", -22)], "shin.L": [("x", 30)], "thigh.R": [("x", 8)],
                            "shin.R": [("x", 22)], "pelvis_loc": (0, 0.02, -0.08)}),
                      (22, N)]),
    "Place": (False, [(0, N),
                      (8, {"pelvis_loc": (0, -0.04, -0.34), "thigh.L": [("x", -78)], "shin.L": [("x", 96)], "thigh.R": [("x", -34)], "shin.R": [("x", 104)],
                           "spine": [("x", 34)], "chest": [("x", 10)], "head": [("x", -14)],
                           "upper_arm.R": [("x", -66)], "forearm.R": [("x", -22)], "upper_arm.L": [("x", -20), ("y", -14)], "forearm.L": [("x", -40)]}),
                      (14, {"pelvis_loc": (0, -0.05, -0.36), "thigh.L": [("x", -80)], "shin.L": [("x", 98)], "thigh.R": [("x", -36)], "shin.R": [("x", 106)],
                            "spine": [("x", 38)], "chest": [("x", 12)], "head": [("x", -12)],
                            "upper_arm.R": [("x", -52)], "forearm.R": [("x", -8)], "upper_arm.L": [("x", -20), ("y", -14)], "forearm.L": [("x", -40)]}),
                      (24, N)]),
    "HandBolt": (False, [(0, N),
                         (5, {"chest": [("z", -24)], "upper_arm.R": [("x", 18), ("y", 22)], "forearm.R": [("x", -104)], "upper_arm.L": [("x", -24)],
                              "forearm.L": [("x", -40)], "thigh.R": [("x", 8)], "head": [("z", 12)]}),
                         (9, {"chest": [("z", 26)], "spine": [("x", 10)], "upper_arm.R": [("x", -92), ("z", -12)], "forearm.R": [("x", -6)],
                              "upper_arm.L": [("x", 16)], "forearm.L": [("x", -30)], "thigh.L": [("x", -16)], "shin.L": [("x", 12)],
                              "pelvis_loc": (0, -0.06, -0.03), "head": [("z", -8)]}),
                         (14, {"chest": [("z", 20)], "spine": [("x", 8)], "upper_arm.R": [("x", -84), ("z", -10)], "forearm.R": [("x", -14)],
                               "thigh.L": [("x", -12)], "pelvis_loc": (0, -0.04, -0.02)}),
                         (22, N)]),
    "Toll": (False, [(0, N),
                     (8, sides({"spine": [("x", -12)], "head": [("x", -14)], "upper_arm.R": [("x", -168)], "forearm.R": [("x", -18)],
                                "upper_arm.L": [("x", -36), ("y", -20)], "forearm.L": [("x", -60)], "pelvis_loc": (0, 0.02, 0.0)})),
                     (13, sides({"spine": [("x", -15)], "head": [("x", -16)], "upper_arm.R": [("x", -174)], "forearm.R": [("x", -10)],
                                 "upper_arm.L": [("x", -40), ("y", -22)], "forearm.L": [("x", -60)]})),
                     (17, {"spine": [("x", 24)], "chest": [("x", 8)], "head": [("x", 6)], "upper_arm.R": [("x", -48)], "forearm.R": [("x", -14)],
                           "upper_arm.L": [("x", -10), ("y", -24)], "forearm.L": [("x", -30)], "thigh.L": [("x", -20)], "shin.L": [("x", 24)],
                           "pelvis_loc": (0, -0.05, -0.07)}),
                     (22, {"spine": [("x", 20)], "upper_arm.R": [("x", -40)], "forearm.R": [("x", -18)], "thigh.L": [("x", -16)], "shin.L": [("x", 18)],
                           "pelvis_loc": (0, -0.04, -0.05)}),
                     (30, N)]),
    "Sweep": (False, [(0, N),
                      (6, {"chest": [("z", -42)], "pelvis": [("z", -14)], "upper_arm.R": [("y", 78), ("z", -34)], "forearm.R": [("x", -30)],
                           "upper_arm.L": [("x", -34)], "forearm.L": [("x", -70)], "thigh.R": [("x", 12)], "head": [("z", 30)], "pelvis_loc": (0, 0.03, -0.04)}),
                      (10, {"chest": [("z", 44)], "pelvis": [("z", 14)], "spine": [("x", 10)], "upper_arm.R": [("y", 80), ("z", 118)], "forearm.R": [("x", -8)],
                            "upper_arm.L": [("x", 14), ("y", -24)], "forearm.L": [("x", -50)], "thigh.L": [("x", -22)], "shin.L": [("x", 20)],
                            "head": [("z", -24)], "pelvis_loc": (0, -0.07, -0.06)}),
                      (14, {"chest": [("z", 50)], "pelvis": [("z", 16)], "spine": [("x", 8)], "upper_arm.R": [("y", 70), ("z", 136)], "forearm.R": [("x", -26)],
                            "thigh.L": [("x", -18)], "shin.L": [("x", 16)], "pelvis_loc": (0, -0.05, -0.05)}),
                      (24, N)]),
    "Chop": (False, [(0, N),
                     (7, {"spine": [("x", -16)], "chest": [("x", -8)], "head": [("x", -10)], "upper_arm.R": [("x", -176)], "forearm.R": [("x", -52)],
                          "upper_arm.L": [("x", -46), ("z", -20)], "forearm.L": [("x", -84)], "thigh.R": [("x", 10)], "pelvis_loc": (0, 0.04, 0.0)}),
                     (11, {"spine": [("x", 30)], "chest": [("x", 12)], "head": [("x", 4)], "upper_arm.R": [("x", -58)], "forearm.R": [("x", -6)],
                           "upper_arm.L": [("x", -54), ("z", -14)], "forearm.L": [("x", -16)], "thigh.L": [("x", -30)], "shin.L": [("x", 34)],
                           "thigh.R": [("x", 14)], "pelvis_loc": (0, -0.1, -0.12)}),
                     (16, {"spine": [("x", 26)], "chest": [("x", 10)], "upper_arm.R": [("x", -46)], "forearm.R": [("x", -10)],
                           "upper_arm.L": [("x", -44)], "forearm.L": [("x", -18)], "thigh.L": [("x", -26)], "shin.L": [("x", 30)], "pelvis_loc": (0, -0.08, -0.1)}),
                     (26, N)]),
    "Throw": (False, [(0, N),
                      (6, {"chest": [("z", -36)], "spine": [("x", -10)], "upper_arm.R": [("y", 74), ("z", -38)], "forearm.R": [("x", -112)],
                           "upper_arm.L": [("x", -56), ("z", 20)], "forearm.L": [("x", -24)], "thigh.R": [("x", 14)], "head": [("z", 26)], "pelvis_loc": (0, 0.05, -0.03)}),
                      (10, {"chest": [("z", 34)], "spine": [("x", 22)], "upper_arm.R": [("x", -104), ("z", -8)], "forearm.R": [("x", -8)],
                            "upper_arm.L": [("x", 22)], "forearm.L": [("x", -40)], "thigh.L": [("x", -26)], "shin.L": [("x", 22)],
                            "head": [("z", -14)], "pelvis_loc": (0, -0.1, -0.06)}),
                      (14, {"chest": [("z", 40)], "spine": [("x", 26)], "upper_arm.R": [("x", -50), ("z", -24)], "forearm.R": [("x", -22)],
                            "thigh.L": [("x", -22)], "shin.L": [("x", 20)], "pelvis_loc": (0, -0.08, -0.06)}),
                      (24, N)]),
}

# One-handed gesture for bow users: the bow arm stays low.
HUMAN_EXTRA["Gesture"] = (False, [
    (0, N),
    (6, {"chest": [("z", -14)], "spine": [("x", -6)], "upper_arm.R": [("x", -40), ("y", 34)], "forearm.R": [("x", -104)],
         "upper_arm.L": [("y", -10)], "forearm.L": [("x", -16)], "head": [("x", -6)], "pelvis_loc": (0, 0.02, -0.02)}),
    (11, {"chest": [("z", 18)], "spine": [("x", 10)], "upper_arm.R": [("x", -98), ("z", -10)], "forearm.R": [("x", -10)],
          "upper_arm.L": [("y", -12)], "forearm.L": [("x", -22)], "thigh.L": [("x", -12)], "shin.L": [("x", 8)], "pelvis_loc": (0, -0.04, -0.03)}),
    (17, {"chest": [("z", 14)], "spine": [("x", 8)], "upper_arm.R": [("x", -86), ("z", -14)], "forearm.R": [("x", -20)],
          "upper_arm.L": [("y", -12)], "forearm.L": [("x", -22)], "pelvis_loc": (0, -0.03, -0.02)}),
    (24, N)])

# Gentler gaits for long coats and the caster; the base run is kept for everyone else.
IDLE_READY = sides({"upper_arm.S": [("y", -5)], "forearm.S": [("x", -10)]})


def human_clips(style):
    clips = {name: base.POSES[name] for name in ("Walk", "Run", "Cast", "Hit", "Death")}
    clips["Idle"] = (True, [(0, IDLE_READY),
                            (24, merge(IDLE_READY, sides({"chest": [("x", 2.5)], "spine": [("x", 1.0)], "head": [("x", -2.5)],
                                                          "upper_arm.S": [("y", -8)], "forearm.S": [("x", -14)]}))),
                            (48, IDLE_READY)])
    if style == "melee":
        clips["Attack"] = base.POSES["Attack"]
        extras = ("Sweep", "Chop", "Throw", "Guard")
        for name in ("Attack", "Sweep", "Chop", "Throw"):
            # The weapon hangs along the forearm at rest; cock it forwards while swinging.
            loop, keys = clips.get(name) or HUMAN_EXTRA[name]
            cocked = [(frame, merge(pose, {"weapon.R": [("x", -58)]}) if 0 < index < len(keys) - 1 else pose)
                      for index, (frame, pose) in enumerate(keys)]
            clips[name] = (loop, cocked)
        clips["Guard"] = HUMAN_EXTRA["Guard"]
        return clips
    elif style == "caster":
        clips["Attack"] = HUMAN_EXTRA["HandBolt"]
        extras = ("Toll", "Guard", "Place")
    else:
        clips["Attack"] = HUMAN_EXTRA["BowShot"]
        clips["Cast"] = HUMAN_EXTRA["Gesture"]
        extras = ("PowerShot", "Volley", "Charge", "Guard", "Place")
    for name in extras:
        clips[name] = HUMAN_EXTRA[name]
    return clips


# ------------------------------------------------------------------ quadruped
TROT_A = {"front_upper.L": [("x", -24)], "front_lower.L": [("x", 8)], "hind_upper.R": [("x", -22)], "hind_lower.R": [("x", 10)],
          "front_upper.R": [("x", 20)], "front_lower.R": [("x", 12)], "hind_upper.L": [("x", 20)], "hind_lower.L": [("x", 6)],
          "q_neck": [("x", 3)], "tail": [("z", 6)], "q_hips_loc": (0, 0, -0.012)}
TROT_B = {"front_upper.L": [("x", -4)], "front_lower.L": [("x", 4)], "hind_upper.R": [("x", -4)], "hind_lower.R": [("x", 4)],
          "front_upper.R": [("x", -6)], "front_lower.R": [("x", 52)], "hind_upper.L": [("x", -8)], "hind_lower.L": [("x", 46)],
          "q_neck": [("x", -2)], "q_hips_loc": (0, 0, 0.012)}
GALLOP_GATHER = {"front_upper.L": [("x", 34)], "front_upper.R": [("x", 42)], "front_lower.L": [("x", 34)], "front_lower.R": [("x", 26)],
                 "hind_upper.L": [("x", -50)], "hind_upper.R": [("x", -42)], "hind_lower.L": [("x", 34)], "hind_lower.R": [("x", 40)],
                 "q_neck": [("x", 8)], "q_head": [("x", -6)], "tail": [("x", -24)], "q_hips_loc": (0, 0, 0.07)}
GALLOP_REACH = {"front_upper.L": [("x", -22)], "front_upper.R": [("x", -6)], "front_lower.L": [("x", 40)], "front_lower.R": [("x", 62)],
                "hind_upper.L": [("x", 6)], "hind_upper.R": [("x", 22)], "hind_lower.L": [("x", 12)], "hind_lower.R": [("x", 8)],
                "q_neck": [("x", 2)], "tail": [("x", -34)], "q_hips_loc": (0, 0, 0.03)}
GALLOP_EXTEND = {"front_upper.L": [("x", -56)], "front_upper.R": [("x", -46)], "front_lower.L": [("x", 6)], "front_lower.R": [("x", 12)],
                 "hind_upper.L": [("x", 40)], "hind_upper.R": [("x", 48)], "hind_lower.L": [("x", 12)], "hind_lower.R": [("x", 6)],
                 "q_neck": [("x", -8)], "q_head": [("x", 6)], "tail": [("x", -40)], "q_hips_loc": (0, 0, -0.03)}
GALLOP_PLANT = {"front_upper.L": [("x", -8)], "front_upper.R": [("x", 10)], "front_lower.L": [("x", 4)], "front_lower.R": [("x", 8)],
                "hind_upper.L": [("x", -6)], "hind_upper.R": [("x", -22)], "hind_lower.L": [("x", 52)], "hind_lower.R": [("x", 58)],
                "q_neck": [("x", 4)], "tail": [("x", -30)], "q_hips_loc": (0, 0, -0.01)}
CROUCH = sides({"front_upper.S": [("x", 16)], "front_lower.S": [("x", 30)], "hind_upper.S": [("x", -30)], "hind_lower.S": [("x", 52)],
                "q_neck": [("x", 14)], "q_head": [("x", -12)], "tail": [("x", -18)], "q_hips_loc": (0, 0.1, -0.1)})
ON_SIDE = sides({"root": [("y", 82)], "root_loc": (-0.2, 0, 0.1), "front_upper.S": [("x", -22)], "front_lower.S": [("x", 34)],
                 "hind_upper.S": [("x", 18)], "hind_lower.S": [("x", 30)], "q_neck": [("x", 22)], "q_head": [("x", 6)], "tail": [("x", -20)]})

QUAD_CLIPS = {
    "Idle": (True, [(0, {"tail": [("z", -7)], "tail_tip": [("z", -5)]}),
                    (24, {"q_neck": [("x", -5)], "q_head": [("x", 4)], "tail": [("z", 7)], "tail_tip": [("z", 6)], "q_chest": [("x", 1.2)]}),
                    (48, {"tail": [("z", -7)], "tail_tip": [("z", -5)]})]),
    "Walk": (True, [(0, TROT_A), (6, TROT_B), (12, mirror(TROT_A)), (18, mirror(TROT_B)), (24, TROT_A)]),
    "Run": (True, [(0, GALLOP_GATHER), (4, GALLOP_REACH), (7, GALLOP_EXTEND), (11, GALLOP_PLANT), (14, GALLOP_GATHER)]),
    "Attack": (False, [(0, N), (5, CROUCH),
                       (8, sides({"front_upper.S": [("x", -38)], "front_lower.S": [("x", 10)], "hind_upper.S": [("x", 30)], "hind_lower.S": [("x", 8)],
                                  "q_neck": [("x", -16)], "q_head": [("x", -22)], "q_hips_loc": (0, -0.26, 0.03)})),
                       (10, sides({"front_upper.S": [("x", -30)], "front_lower.S": [("x", 6)], "hind_upper.S": [("x", 26)],
                                   "q_neck": [("x", 8)], "q_head": [("x", 20)], "q_hips_loc": (0, -0.3, 0.0)})),
                       (13, sides({"front_upper.S": [("x", -18)], "hind_upper.S": [("x", 14)], "q_neck": [("x", 6)], "q_head": [("x", 10)],
                                   "q_hips_loc": (0, -0.2, 0.0)})),
                       (20, N)]),
    "Cast": (False, [(0, N),
                     (8, sides({"hind_upper.S": [("x", -24)], "hind_lower.S": [("x", 44)], "front_upper.S": [("x", 6)],
                                "q_neck": [("x", -34)], "q_head": [("x", -30)], "tail": [("x", 10)], "q_hips_loc": (0, 0.05, -0.07)})),
                     (16, sides({"hind_upper.S": [("x", -26)], "hind_lower.S": [("x", 48)], "front_upper.S": [("x", 6)],
                                 "q_neck": [("x", -42)], "q_head": [("x", -38)], "tail": [("x", 14)], "q_hips_loc": (0, 0.06, -0.08)})),
                     (24, sides({"hind_upper.S": [("x", -24)], "hind_lower.S": [("x", 44)], "front_upper.S": [("x", 6)],
                                 "q_neck": [("x", -36)], "q_head": [("x", -30)], "q_hips_loc": (0, 0.05, -0.07)})),
                     (32, N)]),
    "Hit": (False, [(0, N),
                    (3, sides({"q_neck": [("x", -16)], "q_head": [("x", 12)], "front_upper.S": [("x", -16)], "front_lower.S": [("x", 8)],
                               "hind_upper.S": [("x", -14)], "hind_lower.S": [("x", 30)], "tail": [("x", -26)], "q_hips_loc": (0, 0.1, -0.05)})),
                    (11, N)]),
    "Death": (False, [(0, N),
                      (6, sides({"front_upper.S": [("x", -26)], "front_lower.S": [("x", 62)], "hind_upper.S": [("x", -34)], "hind_lower.S": [("x", 66)],
                                 "q_neck": [("x", 20)], "q_hips_loc": (0, 0.02, -0.2)})),
                      (14, ON_SIDE), (26, ON_SIDE)]),
    "Pounce": (False, [(0, N), (5, CROUCH),
                       (9, sides({"front_upper.S": [("x", -62)], "front_lower.S": [("x", 22)], "hind_upper.S": [("x", 52)], "hind_lower.S": [("x", 10)],
                                  "q_neck": [("x", -10)], "q_head": [("x", -14)], "tail": [("x", -40)], "q_hips_loc": (0, -0.22, 0.3)})),
                       (13, sides({"front_upper.S": [("x", -34)], "front_lower.S": [("x", 6)], "hind_upper.S": [("x", 20)], "hind_lower.S": [("x", 30)],
                                   "q_neck": [("x", 10)], "q_head": [("x", 18)], "q_hips_loc": (0, -0.3, 0.08)})),
                       (22, N)]),
    "Rend": (False, [(0, N),
                     (6, {"q_chest": [("x", -20)], "front_upper.R": [("x", -78)], "front_lower.R": [("x", 46)], "front_upper.L": [("x", -6)],
                          "front_lower.L": [("x", 26)], "hind_upper.L": [("x", -14)], "hind_upper.R": [("x", -14)], "hind_lower.L": [("x", 24)],
                          "hind_lower.R": [("x", 24)], "q_neck": [("x", 12)], "q_hips_loc": (0, 0.04, -0.04)}),
                     (10, {"q_chest": [("x", 6), ("z", 14)], "front_upper.R": [("x", -16), ("z", 18)], "front_lower.R": [("x", -6)],
                           "front_upper.L": [("x", 8)], "q_neck": [("x", 20)], "q_head": [("x", 12)], "q_hips_loc": (0, -0.12, -0.05)}),
                     (14, {"q_chest": [("x", 4), ("z", 8)], "front_upper.R": [("x", -6)], "q_neck": [("x", 14)], "q_hips_loc": (0, -0.08, -0.03)}),
                     (22, N)]),
}

# ------------------------------------------------------------------ dryad
LEG_BONES = ("thigh", "shin", "foot", "pelvis", "root")


def upper_only(pose):
    """Keeps the arm / trunk part of a humanoid pose (the dryad's legs are the deer's)."""
    return {bone: value for bone, value in pose.items() if not bone.startswith(LEG_BONES)}


def combine(quad_clip, human_clip):
    """Same key frames expected; merges per key (quadruped legs + humanoid upper body)."""
    loop, quad_keys = quad_clip
    human_keys = dict(human_clip[1])
    last = {}
    out = []
    for frame, pose in quad_keys:
        last = upper_only(human_keys.get(frame, last))
        out.append((frame, merge(pose, last)))
    return (loop, out)


# The right hand carries the staff, so only the left arm swings.
ARM_SWAY_A = {"upper_arm.L": [("x", 12)], "forearm.L": [("x", -18)], "chest": [("z", -3)]}
ARM_SWAY_B = {"upper_arm.L": [("x", -6)], "forearm.L": [("x", -18)]}
REAR_UP = sides({"q_chest": [("x", -24)], "front_upper.S": [("x", -48)], "front_lower.S": [("x", 78)], "hind_upper.S": [("x", 8)],
                 "hind_lower.S": [("x", 14)], "spine": [("x", 14)], "upper_arm.S": [("x", -150), ("y", -16)], "forearm.S": [("x", -30)],
                 "head": [("x", -10)]})
STOMP = sides({"q_chest": [("x", 5)], "front_upper.S": [("x", -10)], "front_lower.S": [("x", 4)], "spine": [("x", 18)],
               "upper_arm.S": [("x", -58), ("y", -12)], "forearm.S": [("x", -12)], "q_hips_loc": (0, -0.05, -0.04)})


def retime(clip, frames):
    return (clip[0], [(frame, pose) for frame, (_, pose) in zip(frames, clip[1])])


def dryad_clips():
    human = human_clips("melee")
    walk = (True, [(0, merge(TROT_A, ARM_SWAY_A)), (6, merge(TROT_B, ARM_SWAY_B)), (12, merge(mirror(TROT_A), ARM_SWAY_B)),
                   (18, merge(mirror(TROT_B), ARM_SWAY_A)), (24, merge(TROT_A, ARM_SWAY_A))])
    lean = {"spine": [("x", 8)], "upper_arm.L": [("x", 14)], "forearm.L": [("x", -50)]}
    run = (True, [(frame, merge(pose, lean)) for frame, pose in QUAD_CLIPS["Run"][1]])
    brace = sides({"front_upper.S": [("x", -8)], "hind_upper.S": [("x", 6)]})
    throw = HUMAN_EXTRA["Throw"]
    throw_keys = [(frame, merge(brace if 0 < frame < 24 else N, upper_only(pose))) for frame, pose in throw[1]]
    hit_keys = [(0, N), (3, merge(QUAD_CLIPS["Hit"][1][1][1], upper_only(base.POSES["Hit"][1][1][1]))), (11, N)]
    slump = {"spine": [("x", 26)], "chest": [("x", 12)], "head": [("x", 22)], "upper_arm.L": [("y", -30)], "upper_arm.R": [("y", 30)]}
    death = (False, [(0, N), (6, merge(QUAD_CLIPS["Death"][1][1][1], {"spine": [("x", 14)], "head": [("x", 12)]})),
                     (14, merge(ON_SIDE, slump)), (26, merge(ON_SIDE, slump))])
    cast_keys = [(frame, upper_only(pose)) for frame, pose in base.POSES["Cast"][1]]
    return {
        "Idle": (True, [(0, IDLE_READY), (24, merge(IDLE_READY, {"chest": [("x", 2.5)], "head": [("x", -3)], "q_chest": [("x", 1.0)]})), (48, IDLE_READY)]),
        "Walk": walk, "Run": run,
        "Attack": (False, throw_keys), "Throw": (False, [(int(frame * 1.25), pose) for frame, pose in throw_keys]),
        "Cast": (False, cast_keys), "Hit": (False, hit_keys), "Death": death,
        "Root": (False, [(0, N), (8, REAR_UP), (12, REAR_UP), (15, STOMP), (19, STOMP), (28, N)]),
    }


def clips_for(kind, style, name):
    if kind == "human":
        return human_clips(style)
    if kind == "wolf":
        return dict(QUAD_CLIPS)
    return dryad_clips()
