class_name HeroMoves
extends RefCounted
## The casting moves of your body, one for each kind of magic. Each is a few key
## poses: where the hands, feet and hips are and how the chest turns. `build`
## works out the joints and makes real animations for the hero's skeleton.
##
## Positions are in metres from the feet: x away from the middle on that hand's
## own side, y up, z forward. A pose keeps what the one before it had.
##   l r: wrists    lf rf: where the fingers point    lp rp: where the palm faces
##   lg rg: 0 open hand .. 1 fist    fl fr: steps of the feet from standing
##   hip: shift of the hips    yaw: hips turn left    twist: chest on top of that
##   bend: chest forward    snap: gets there fast and stops hard
## The hit comes at `hit` seconds. The power itself doesn't wait for it.

const FPS := 30.0
const STAND := {"t": 0.0, "l": Vector3(0.3, 0.95, 0.08), "r": Vector3(0.3, 0.95, 0.08), "lf": Vector3(0.1, -1, 0.2), "rf": Vector3(0.1, -1, 0.2),
	"lp": Vector3(-1, 0, 0), "rp": Vector3(-1, 0, 0), "lg": 0.3, "rg": 0.3, "fl": Vector3.ZERO, "fr": Vector3.ZERO,
	"hip": Vector3.ZERO, "yaw": 0.0, "twist": 0.0, "bend": 0.0}
const UP := Vector3(0, 1, 0.25)  # fingers up, for an open palm
const AHEAD := Vector3(0, 0, 1)
const DOWN := Vector3(0, -1, 0)
## sides: thrown with one hand, so the next one comes from the other.
const MOVES := {
	# One straight punch after another.
	"jab": {"long": 0.45, "hit": 0.09, "sides": true, "keys": [
		{"r": Vector3(0.2, 1.22, 0.08), "rf": AHEAD, "rp": Vector3(0, 1, 0), "rg": 1.0, "l": Vector3(0.1, 1.38, 0.42), "lf": AHEAD, "lp": DOWN, "lg": 1.0,
			"twist": -0.3, "hip": Vector3(0, -0.1, 0), "fl": Vector3(0.04, 0, 0.26), "fr": Vector3(0.08, 0, -0.2)},
		{"t": 0.09, "snap": true, "r": Vector3(0.03, 1.43, 0.74), "rp": DOWN, "l": Vector3(0.22, 1.08, 0.0), "lp": Vector3(0, 1, 0), "yaw": 0.2, "twist": 0.45, "hip": Vector3(0, -0.12, 0.08)}]},
	# An open palm thrust out.
	"palm": {"long": 0.5, "hit": 0.09, "sides": true, "keys": [
		{"r": Vector3(0.2, 1.25, 0.12), "rf": UP, "rp": AHEAD, "rg": 0.05, "l": Vector3(0.24, 1.08, 0.12), "lg": 0.8, "lf": AHEAD, "lp": Vector3(0, 1, 0), "twist": -0.25},
		{"t": 0.09, "snap": true, "r": Vector3(0.1, 1.42, 0.64), "yaw": 0.12, "twist": 0.35, "hip": Vector3(0, -0.06, 0.04), "fl": Vector3(0.03, 0, 0.18), "fr": Vector3(0.05, 0, -0.14)}]},
	# A line from the wrist: palm up, two fingers in.
	"flick": {"long": 0.45, "hit": 0.08, "sides": true, "keys": [
		{"r": Vector3(0.22, 1.2, 0.2), "rf": AHEAD, "rp": Vector3(0, 1, 0), "rg": 0.2},
		{"t": 0.08, "snap": true, "r": Vector3(0.12, 1.44, 0.55), "rf": Vector3(0, -0.2, 1), "rg": 0.45, "twist": 0.3, "l": Vector3(0.34, 1.05, -0.1), "hip": Vector3(0, -0.04, 0)}]},
	# Both palms push.
	"push": {"long": 0.55, "hit": 0.1, "keys": [
		{"l": Vector3(0.17, 1.26, 0.14), "r": Vector3(0.17, 1.26, 0.14), "lf": UP, "rf": UP, "lp": AHEAD, "rp": AHEAD, "lg": 0.05, "rg": 0.05, "bend": -0.12, "hip": Vector3(0, -0.05, -0.06)},
		{"t": 0.1, "snap": true, "l": Vector3(0.12, 1.36, 0.66), "r": Vector3(0.12, 1.36, 0.66), "bend": 0.16, "hip": Vector3(0, -0.14, 0.1), "fl": Vector3(0.04, 0, 0.34), "fr": Vector3(0.08, 0, -0.2)}]},
	# Overarm, like a spear.
	"hurl": {"long": 0.6, "hit": 0.12, "sides": true, "keys": [
		{"r": Vector3(0.34, 1.68, -0.18), "rf": Vector3(0, 0.3, 1), "rp": Vector3(-1, 0.4, 0), "rg": 0.7, "l": Vector3(0.1, 1.5, 0.5), "lf": AHEAD, "lp": DOWN, "lg": 0.1,
			"yaw": -0.25, "twist": -0.45, "bend": -0.12, "hip": Vector3(0, -0.06, -0.08), "fl": Vector3(0.02, 0, 0.25), "fr": Vector3(0.06, 0, -0.2)},
		{"t": 0.06, "r": Vector3(0.26, 1.78, 0.2)},
		{"t": 0.12, "snap": true, "r": Vector3(0.02, 1.36, 0.6), "rf": Vector3(0, -0.4, 1), "rp": DOWN, "rg": 0.1, "l": Vector3(0.28, 1.05, -0.08), "yaw": 0.25, "twist": 0.5, "bend": 0.22, "hip": Vector3(0, -0.12, 0.1)}]},
	# A flat hand sweeps right across.
	"cut": {"long": 0.55, "hit": 0.12, "sides": true, "keys": [
		{"r": Vector3(-0.2, 1.42, 0.3), "rf": Vector3(-1, 0, 0.5), "rp": DOWN, "rg": 0.0, "l": Vector3(0.24, 1.1, 0.02), "lg": 1.0, "lf": AHEAD, "lp": Vector3(0, 1, 0), "yaw": 0.2, "twist": 0.45, "hip": Vector3(0, -0.1, 0)},
		{"t": 0.06, "r": Vector3(0.12, 1.42, 0.58), "rf": AHEAD},
		{"t": 0.12, "snap": true, "r": Vector3(0.62, 1.4, 0.2), "rf": Vector3(1, 0, 0.35), "yaw": -0.15, "twist": -0.45, "hip": Vector3(0, -0.14, 0.04), "fl": Vector3(0.05, 0, 0.22), "fr": Vector3(0.12, 0, -0.12)}]},
	# A sword, always in the right hand: across, back again, and down from overhead.
	"slash": {"long": 0.55, "hit": 0.1, "keys": [
		{"r": Vector3(0.42, 1.5, 0.0), "rf": Vector3(0.8, -0.08, 0.59), "rp": Vector3(-0.31, 0.79, 0.53), "rg": 1.0, "l": Vector3(0.2, 1.2, 0.3), "lg": 0.4, "lf": AHEAD, "lp": DOWN, "yaw": -0.2, "twist": -0.4, "hip": Vector3(0, -0.08, -0.03), "fl": Vector3(0.03, 0, 0.24), "fr": Vector3(0.08, 0, -0.18)},
		{"t": 0.1, "snap": true, "r": Vector3(0.02, 1.32, 0.58), "rf": Vector3(-0.98, 0, -0.2), "rp": Vector3(0, 1, 0), "l": Vector3(0.32, 1.1, 0.0), "yaw": 0.15, "twist": 0.2, "hip": Vector3(0, -0.13, 0.06)},
		{"t": 0.17, "r": Vector3(-0.2, 1.15, 0.36), "rf": Vector3(-0.27, 0.19, -0.94), "rp": Vector3(-0.13, 0.96, 0.23), "yaw": 0.25, "twist": 0.4}]},
	"slash_back": {"long": 0.55, "hit": 0.1, "keys": [
		{"r": Vector3(-0.18, 1.2, 0.36), "rf": Vector3(-0.2, 0, 0.98), "rp": Vector3(-0.19, -0.98, -0.04), "rg": 1.0, "l": Vector3(0.32, 1.1, 0.0), "lg": 0.4, "yaw": 0.25, "twist": 0.4, "hip": Vector3(0, -0.12, 0.05), "fl": Vector3(0.05, 0, 0.24), "fr": Vector3(0.08, 0, -0.18)},
		{"t": 0.1, "snap": true, "r": Vector3(0.14, 1.34, 0.58), "rf": Vector3(1, 0, 0), "rp": DOWN, "yaw": 0.0, "twist": 0.0},
		{"t": 0.17, "r": Vector3(0.55, 1.4, 0.2), "rf": Vector3(0.1, 0, -1), "rp": Vector3(0.28, -0.96, 0.03), "yaw": -0.2, "twist": -0.4}]},
	"slash_down": {"long": 0.65, "hit": 0.1, "keys": [
		{"r": Vector3(0.12, 1.82, 0.08), "rf": Vector3(0, 0.86, 0.51), "rp": Vector3(-1, 0, 0), "rg": 1.0, "l": Vector3(0.12, 1.68, 0.14), "lf": UP, "lp": Vector3(-1, 0, 0), "lg": 1.0, "bend": -0.18, "hip": Vector3(0, -0.02, -0.05), "fl": Vector3(0.05, 0, 0.1), "fr": Vector3(0.08, 0, -0.18)},
		{"t": 0.1, "snap": true, "r": Vector3(0.08, 1.3, 0.6), "rf": Vector3(0, -1, 0.1), "l": Vector3(0.05, 1.2, 0.5), "lf": AHEAD, "bend": 0.2, "hip": Vector3(0, -0.18, 0.1), "fl": Vector3(0.05, 0, 0.36)},
		{"t": 0.17, "r": Vector3(0.06, 0.95, 0.5), "rf": Vector3(0, -0.8, -0.6), "l": Vector3(0.04, 0.9, 0.42), "bend": 0.4, "hip": Vector3(0, -0.24, 0.1)}]},
	# Curled up, then flung open.
	"burst": {"long": 0.65, "hit": 0.12, "keys": [
		{"l": Vector3(-0.08, 1.32, 0.3), "r": Vector3(-0.08, 1.24, 0.36), "lf": Vector3(-0.6, 1, 0), "rf": Vector3(-0.6, 1, 0), "lp": Vector3(0, 0, -1), "rp": Vector3(0, 0, -1), "lg": 1.0, "rg": 1.0, "bend": 0.35, "hip": Vector3(0, -0.16, 0)},
		{"t": 0.12, "snap": true, "l": Vector3(0.66, 1.42, 0.16), "r": Vector3(0.66, 1.42, 0.16), "lf": Vector3(1, 0.5, 0.2), "rf": Vector3(1, 0.5, 0.2), "lp": Vector3(-0.2, 0, 1), "rp": Vector3(-0.2, 0, 1),
			"lg": 0.0, "rg": 0.0, "bend": -0.22, "hip": Vector3(0, -0.1, 0.02), "fl": Vector3(0.16, 0, 0.05), "fr": Vector3(0.16, 0, 0)}]},
	# Forearms crossed in front of the face.
	"guard": {"long": 0.8, "hit": 0.1, "keys": [
		{"l": Vector3(0.2, 1.15, 0.2), "r": Vector3(0.2, 1.15, 0.2), "lg": 1.0, "rg": 1.0},
		{"t": 0.1, "snap": true, "l": Vector3(-0.1, 1.55, 0.3), "r": Vector3(-0.1, 1.5, 0.39), "lf": Vector3(-0.4, 1, 0), "rf": Vector3(-0.4, 1, 0), "lp": Vector3(0, 0, -1), "rp": Vector3(0, 0, -1),
			"bend": 0.1, "hip": Vector3(0, -0.14, 0), "fl": Vector3(0.12, 0, 0.12), "fr": Vector3(0.12, 0, -0.1)}]},
	# Both hands bring something up and hold it over your head.
	"raise": {"long": 0.8, "hit": 0.16, "keys": [
		{"l": Vector3(0.24, 0.98, 0.32), "r": Vector3(0.24, 0.98, 0.32), "lf": Vector3(0, -0.2, 1), "rf": Vector3(0, -0.2, 1), "lp": Vector3(0, 1, 0), "rp": Vector3(0, 1, 0), "lg": 0.15, "rg": 0.15, "bend": 0.25, "hip": Vector3(0, -0.16, 0)},
		{"t": 0.16, "snap": true, "l": Vector3(0.32, 1.86, 0.14), "r": Vector3(0.32, 1.86, 0.14), "lf": Vector3(0.25, 1, 0), "rf": Vector3(0.25, 1, 0), "lp": Vector3(-0.3, 0, 1), "rp": Vector3(-0.3, 0, 1),
			"bend": -0.16, "hip": Vector3(0, -0.03, 0), "fl": Vector3(0.1, 0, 0.06), "fr": Vector3(0.1, 0, -0.04)}]},
	# Both fists into the ground.
	"slam": {"long": 0.85, "hit": 0.15, "keys": [
		{"l": Vector3(0.08, 1.9, 0.06), "r": Vector3(0.08, 1.9, 0.06), "lf": Vector3(0, 1, 0.2), "rf": Vector3(0, 1, 0.2), "lg": 1.0, "rg": 1.0, "bend": -0.15},
		{"t": 0.08, "l": Vector3(0.1, 1.45, 0.6), "r": Vector3(0.1, 1.45, 0.6), "lf": AHEAD, "rf": AHEAD, "bend": 0.3, "hip": Vector3(0, -0.15, 0)},
		{"t": 0.15, "snap": true, "l": Vector3(0.13, 0.42, 0.52), "r": Vector3(0.13, 0.42, 0.52), "lf": DOWN, "rf": DOWN, "lp": Vector3(-1, 0, 0), "rp": Vector3(-1, 0, 0),
			"bend": 0.85, "hip": Vector3(0, -0.38, -0.08), "fl": Vector3(0.16, 0, 0.16), "fr": Vector3(0.16, 0, -0.16)}]},
	# Knees bent, dragging something heavy out of the ground.
	"heave": {"long": 0.8, "hit": 0.16, "keys": [
		{"l": Vector3(0.24, 0.62, 0.42), "r": Vector3(0.24, 0.62, 0.42), "lf": Vector3(0, -0.4, 1), "rf": Vector3(0, -0.4, 1), "lp": Vector3(0, 1, 0), "rp": Vector3(0, 1, 0), "lg": 0.4, "rg": 0.4,
			"bend": 0.55, "hip": Vector3(0, -0.3, -0.04), "fl": Vector3(0.16, 0, 0.12), "fr": Vector3(0.16, 0, -0.08)},
		{"t": 0.16, "snap": true, "l": Vector3(0.24, 1.4, 0.44), "r": Vector3(0.24, 1.4, 0.44), "lf": Vector3(-0.2, 0.9, 0.5), "rf": Vector3(-0.2, 0.9, 0.5), "lp": Vector3(0, 0.3, -1), "rp": Vector3(0, 0.3, -1),
			"lg": 1.0, "rg": 1.0, "bend": -0.1, "hip": Vector3(0, -0.16, 0)}]},
	# Reach out, close your hands, bring it in.
	"pull": {"long": 0.6, "hit": 0.15, "keys": [
		{"l": Vector3(0.18, 1.42, 0.58), "r": Vector3(0.18, 1.42, 0.58), "lf": AHEAD, "rf": AHEAD, "lp": DOWN, "rp": DOWN, "lg": 0.1, "rg": 0.1, "bend": 0.16, "hip": Vector3(0, -0.06, 0.06), "fl": Vector3(0.04, 0, 0.24), "fr": Vector3(0.08, 0, -0.16)},
		{"t": 0.15, "snap": true, "l": Vector3(0.24, 1.14, 0.12), "r": Vector3(0.24, 1.14, 0.12), "lp": Vector3(0, 1, 0), "rp": Vector3(0, 1, 0), "lg": 1.0, "rg": 1.0, "bend": -0.12, "hip": Vector3(0, -0.14, -0.1)}]},
	# A hand to the heart.
	"mend": {"long": 0.9, "hit": 0.18, "keys": [
		{"r": Vector3(0.3, 1.1, 0.25), "l": Vector3(0.3, 1.1, 0.25), "lg": 0.1, "rg": 0.1},
		{"t": 0.18, "r": Vector3(-0.02, 1.3, 0.24), "rf": Vector3(-1, 0.4, 0), "rp": Vector3(0, 0, -1), "l": Vector3(0.36, 1.22, 0.36), "lf": Vector3(0.4, 0.1, 1), "lp": Vector3(0, 1, 0), "bend": 0.06}]},
	# Draw a circle, split the charge, point.
	"split": {"long": 0.95, "hit": 0.47, "keys": [
		{"l": Vector3(0.05, 1.3, 0.38), "r": Vector3(0.05, 1.3, 0.38), "lf": AHEAD, "rf": AHEAD, "lp": Vector3(-1, 0, 0), "rp": Vector3(-1, 0, 0), "lg": 0.35, "rg": 0.35, "hip": Vector3(0, -0.08, 0), "fl": Vector3(0.05, 0, 0.24), "fr": Vector3(0.1, 0, -0.18)},
		{"t": 0.28, "l": Vector3(0.42, 1.7, 0.2), "r": Vector3(0.42, 0.95, 0.24), "lf": Vector3(0.5, 1, 0.4), "rf": Vector3(0.5, -0.6, 0.6), "twist": -0.35},
		{"t": 0.4, "l": Vector3(0.12, 1.4, 0.45), "lf": AHEAD, "r": Vector3(0.2, 1.24, 0.08), "rf": AHEAD, "twist": -0.45},
		{"t": 0.47, "snap": true, "r": Vector3(0.03, 1.43, 0.74), "l": Vector3(0.24, 1.08, -0.02), "yaw": 0.2, "twist": 0.45, "hip": Vector3(0, -0.13, 0.08)}]},
	# The long one: gather it, lift it, let it go as the chant ends.
	"chant": {"long": 1.75, "hit": 1.2, "keys": [
		{"l": Vector3(0.03, 1.3, 0.3), "r": Vector3(0.03, 1.3, 0.3), "lf": UP, "rf": UP, "lp": Vector3(-1, 0, 0), "rp": Vector3(-1, 0, 0), "lg": 0.0, "rg": 0.0, "bend": 0.1},
		{"t": 0.45, "l": Vector3(0.42, 1.25, 0.34), "r": Vector3(0.42, 1.25, 0.34), "lf": Vector3(0.3, 0.2, 1), "rf": Vector3(0.3, 0.2, 1), "lp": Vector3(0, 1, 0), "rp": Vector3(0, 1, 0), "bend": -0.05},
		{"t": 0.95, "l": Vector3(0.26, 1.86, 0.08), "r": Vector3(0.26, 1.86, 0.08), "lf": Vector3(0, 1, -0.2), "rf": Vector3(0, 1, -0.2), "lp": Vector3(-0.6, 0.4, 0.6), "rp": Vector3(-0.6, 0.4, 0.6), "bend": -0.2},
		{"t": 1.2, "snap": true, "l": Vector3(0.12, 1.36, 0.6), "r": Vector3(0.12, 1.36, 0.6), "lf": UP, "rf": UP, "lp": AHEAD, "rp": AHEAD, "bend": 0.2, "hip": Vector3(0, -0.16, 0.12), "fl": Vector3(0.04, 0, 0.34), "fr": Vector3(0.08, 0, -0.2)}]},
	# One hand to the sky, then it comes down with what it called.
	"star": {"long": 1.45, "hit": 0.9, "keys": [
		{"r": Vector3(0.05, 1.3, 0.3), "rf": UP, "rp": Vector3(-1, 0, 0), "rg": 0.1, "l": Vector3(0.05, 1.3, 0.3), "lf": UP, "lp": Vector3(-1, 0, 0), "lg": 0.1},
		{"t": 0.4, "r": Vector3(0.14, 1.94, 0.04), "rf": Vector3(0, 1, 0), "rp": AHEAD, "l": Vector3(0.36, 1.05, 0.12), "lf": Vector3(0.4, -1, 0.3), "bend": -0.14},
		{"t": 0.74, "r": Vector3(0.16, 1.95, 0.0)},
		{"t": 0.9, "snap": true, "r": Vector3(0.08, 1.0, 0.56), "rf": Vector3(0, -0.5, 1), "rp": DOWN, "bend": 0.3, "twist": 0.3, "hip": Vector3(0, -0.18, 0.04), "fl": Vector3(0.05, 0, 0.26), "fr": Vector3(0.1, 0, -0.16)}]},
	# Held as long as the button is: a jet or a beam from both hands,
	"aim": {"long": 0.5, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.1, 1.36, 0.56), "r": Vector3(0.1, 1.36, 0.56), "lf": UP, "rf": UP, "lp": AHEAD, "rp": AHEAD, "lg": 0.05, "rg": 0.05, "bend": 0.12, "hip": Vector3(0, -0.12, 0.04), "fl": Vector3(0.05, 0, 0.28), "fr": Vector3(0.1, 0, -0.2)},
		{"t": 0.25, "l": Vector3(0.11, 1.38, 0.54), "r": Vector3(0.11, 1.34, 0.54), "bend": 0.09},
		{"t": 0.5, "l": Vector3(0.1, 1.36, 0.56), "r": Vector3(0.1, 1.36, 0.56), "bend": 0.12}]},
	# Sitting with a tablet, and waving from the bench (Synvy).
	"read": {"long": 2.4, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.14, 1.15, 0.33), "r": Vector3(0.14, 1.15, 0.33), "lf": Vector3(-0.35, 0.35, 1), "rf": Vector3(-0.35, 0.35, 1), "lp": Vector3(-0.8, 0.6, 0), "rp": Vector3(-0.8, 0.6, 0), "lg": 0.35, "rg": 0.35, "bend": 0.06},
		{"t": 1.2, "bend": 0.08},
		{"t": 2.4, "bend": 0.06}]},
	"wave": {"long": 0.8, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.16, 1.12, 0.31), "lf": Vector3(-0.4, 0.3, 1), "lp": Vector3(-0.5, 1, 0), "lg": 0.3, "r": Vector3(0.36, 1.66, 0.2), "rf": Vector3(-0.35, 1, 0.1), "rp": AHEAD, "rg": 0.0},
		{"t": 0.4, "r": Vector3(0.5, 1.62, 0.2), "rf": Vector3(0.45, 1, 0.1)},
		{"t": 0.8, "r": Vector3(0.36, 1.66, 0.2), "rf": Vector3(-0.35, 1, 0.1)}]},
	# Astride a pet, hands on its neck (you), or round who's in front (Synvy).
	"ride": {"long": 1.6, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.13, 0.72, 0.40), "r": Vector3(0.13, 0.72, 0.40), "lf": Vector3(-0.2, -0.3, 1), "rf": Vector3(-0.2, -0.3, 1), "lp": DOWN, "rp": DOWN, "lg": 0.8, "rg": 0.8,
			"hip": Vector3(0, -0.46, 0), "bend": 0.12, "fl": Vector3(0.30, 0.0, 0.10), "fr": Vector3(0.30, 0.0, 0.10)},
		{"t": 0.8, "bend": 0.16},
		{"t": 1.6, "bend": 0.12}]},
	"ride_behind": {"long": 1.6, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.05, 0.74, 0.44), "r": Vector3(0.05, 0.78, 0.42), "lf": Vector3(-1, 0, 0.25), "rf": Vector3(-1, 0, 0.25), "lp": Vector3(0, 0, -1), "rp": Vector3(0, 0, -1), "lg": 0.2, "rg": 0.2,
			"hip": Vector3(0, -0.46, 0), "bend": 0.16, "fl": Vector3(0.28, 0.0, 0.12), "fr": Vector3(0.28, 0.0, 0.12)},
		{"t": 0.8, "bend": 0.19},
		{"t": 1.6, "bend": 0.16}]},
	# Piggyback: she holds on round your shoulders, you've got her legs.
	"piggyback": {"long": 2.0, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.02, 1.28, 0.36), "r": Vector3(0.04, 1.23, 0.38), "lf": Vector3(-1, -0.4, 0.2), "rf": Vector3(-1, -0.4, 0.2), "lp": Vector3(0, 0, -1), "rp": Vector3(0, 0, -1), "lg": 0.3, "rg": 0.3,
			"bend": 0.10, "fl": Vector3(0.16, 0.46, 0.34), "fr": Vector3(0.16, 0.46, 0.34)},
		{"t": 1.0, "bend": 0.13},
		{"t": 2.0, "bend": 0.10}]},
	"carry": {"long": 2.0, "hit": 0.0, "loop": true, "keys": [
		{"l": Vector3(0.27, 0.98, 0.10), "r": Vector3(0.27, 0.98, 0.10), "lf": Vector3(-0.1, 0.1, 1), "rf": Vector3(-0.1, 0.1, 1), "lp": Vector3(-0.3, 1, 0), "rp": Vector3(-0.3, 1, 0), "lg": 0.6, "rg": 0.6, "bend": 0.14},
		{"t": 1.0, "bend": 0.17},
		{"t": 2.0, "bend": 0.14}]},
	# Waving on her feet.
	"wave_up": {"long": 0.8, "hit": 0.0, "loop": true, "keys": [
		{"r": Vector3(0.36, 1.70, 0.16), "rf": Vector3(-0.35, 1, 0.1), "rp": AHEAD, "rg": 0.0},
		{"t": 0.4, "r": Vector3(0.5, 1.66, 0.16), "rf": Vector3(0.45, 1, 0.1)},
		{"t": 0.8, "r": Vector3(0.36, 1.70, 0.16), "rf": Vector3(-0.35, 1, 0.1)}]},
	# something gripped from afar,
	"grasp": {"long": 1.2, "hit": 0.0, "loop": true, "keys": [
		{"r": Vector3(0.14, 1.46, 0.54), "rf": Vector3(0, 0.8, 0.6), "rp": Vector3(0, -0.4, 1), "rg": 0.45, "l": Vector3(0.34, 1.02, -0.02), "twist": 0.3, "hip": Vector3(0, -0.05, 0), "fr": Vector3(0.05, 0, -0.14)},
		{"t": 0.6, "r": Vector3(0.18, 1.5, 0.52), "rg": 0.6},
		{"t": 1.2, "r": Vector3(0.14, 1.46, 0.54), "rg": 0.45}]},
	# and hanging from a line.
	"hang": {"long": 1.2, "hit": 0.0, "loop": true, "keys": [
		{"r": Vector3(0.06, 1.95, 0.16), "rf": Vector3(0, 1, 0.3), "rp": AHEAD, "rg": 1.0, "l": Vector3(0.42, 1.2, -0.05), "lf": Vector3(0.6, -0.6, 0.2), "lg": 0.2, "twist": 0.2},
		{"t": 0.6, "l": Vector3(0.45, 1.26, 0.05), "twist": 0.1},
		{"t": 1.2, "l": Vector3(0.42, 1.2, -0.05), "twist": 0.2}]},
}
const FINGERS := ["index", "middle", "ring", "pinky"]

var _bones := {}  # name -> index
var _rest := {}  # name -> Basis, standing still
var _at := {}  # name -> Vector3, where the joint is standing still
var _root := Transform3D()


## name -> Animation. A move thrown with one hand also has `name_other`.
## Empty if the skeleton isn't the one these were made for.
static func build(skeleton: Skeleton3D, path: String) -> Dictionary:
	var maker := HeroMoves.new()
	if not maker._read(skeleton):
		return {}
	var out := {}
	for id: String in MOVES:
		out[id] = maker._animate(MOVES[id], path, false)
		if MOVES[id].get("sides", false):
			out[id + "_other"] = maker._animate(MOVES[id], path, true)
	return out


func _read(skeleton: Skeleton3D) -> bool:
	for k in skeleton.get_bone_count():
		var id := skeleton.get_bone_name(k)
		_bones[id] = k
		var rest := skeleton.get_bone_global_rest(k)
		_rest[id] = rest.basis.orthonormalized()
		_at[id] = rest.origin
	for id: String in ["Root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"]:
		if not _bones.has(id):
			return false
	for part: String in ["clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball", "index_03", "middle_03", "ring_03", "pinky_03", "thumb_03"]:
		if not _bones.has(part + "_l") or not _bones.has(part + "_r"):
			return false
	_root = skeleton.get_bone_global_rest(_bones["Root"])
	return true


func _animate(move: Dictionary, path: String, other: bool) -> Animation:
	var out := Animation.new()
	out.length = move["long"]
	out.loop_mode = Animation.LOOP_LINEAR if move.get("loop", false) else Animation.LOOP_NONE
	var keys: Array[Dictionary] = []
	var last := STAND
	for key: Dictionary in move["keys"]:
		var full := last.duplicate()
		full.erase("snap")
		full.merge(key, true)
		keys.append(full)
		last = full
	var times: Array[float] = []
	var end: float = keys[-1]["t"]
	for k in ceili(end * FPS):
		times.append(k / FPS)
	times.append(end)
	var tracks := {}
	for time in times:
		var pose := _between(keys, time)
		if other:
			pose = _mirrored(pose)
		var turns := _solve(pose)
		for bone: String in turns:
			if not tracks.has(bone):
				var is_place := bone == "at"
				tracks[bone] = out.add_track(Animation.TYPE_POSITION_3D if is_place else Animation.TYPE_ROTATION_3D)
				out.track_set_path(tracks[bone], NodePath("%s:%s" % [path, "pelvis" if is_place else bone]))
			if bone == "at":
				out.position_track_insert_key(tracks[bone], time, turns[bone])
			else:
				out.rotation_track_insert_key(tracks[bone], time, turns[bone])
	return out


static func _between(keys: Array[Dictionary], time: float) -> Dictionary:
	var k := 0
	while k < keys.size() - 1 and time >= float(keys[k + 1]["t"]):
		k += 1
	if k == keys.size() - 1:
		return keys[k]
	var a := keys[k]
	var b := keys[k + 1]
	var share := inverse_lerp(float(a["t"]), float(b["t"]), time)
	share = 1.0 - pow(1.0 - share, 2.5) if b.has("snap") else smoothstep(0.0, 1.0, share)
	var out := {}
	for id: String in STAND:
		out[id] = lerp(a[id], b[id], share)
	return out


static func _mirrored(pose: Dictionary) -> Dictionary:
	var out := {"hip": Vector3(-1, 1, 1) * (pose["hip"] as Vector3), "bend": pose["bend"], "yaw": -float(pose["yaw"]), "twist": -float(pose["twist"])}
	for pair: Array in [["l", "r"], ["lf", "rf"], ["lp", "rp"], ["lg", "rg"], ["fl", "fr"]]:
		out[pair[0]] = pose[pair[1]]
		out[pair[1]] = pose[pair[0]]
	return out


## Every joint for one pose: name -> its turn, and "at" for the pelvis.
func _solve(pose: Dictionary) -> Dictionary:
	var turn := {}  # how far each bone is from standing still
	var at := {}
	var yaw: float = pose["yaw"]
	var twist: float = pose["twist"]
	var bend: float = pose["bend"]
	at["pelvis"] = (_at["pelvis"] as Vector3) + (pose["hip"] as Vector3)
	turn["pelvis"] = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, bend * 0.25)
	var below := "pelvis"
	for k in range(1, 4):
		var bone := "spine_0%d" % k
		at[bone] = _on(below, bone, turn, at)
		turn[bone] = Basis(Vector3.UP, yaw + twist * k / 3.0) * Basis(Vector3.RIGHT, bend * (0.25 + 0.25 * k))
		below = bone
	turn["neck_01"] = Basis(Vector3.UP, (yaw + twist) * 0.5) * Basis(Vector3.RIGHT, bend * 0.5)
	turn["head"] = Basis(Vector3.UP, (yaw + twist) * 0.15) * Basis(Vector3.RIGHT, bend * 0.2)
	for side: String in ["l", "r"]:
		var out_way := 1.0 if side == "l" else -1.0
		var own := Vector3(out_way, 1, 1)
		var tail := "_" + side
		# The shoulder goes up with the hand.
		var hand: Vector3 = (pose[side] as Vector3) * own
		at["clavicle" + tail] = _on("spine_03", "clavicle" + tail, turn, at)
		turn["clavicle" + tail] = Basis(Vector3.BACK, out_way * clampf((hand.y - 1.45) * 0.9, 0.0, 0.42)) * (turn["spine_03"] as Basis)
		at["upperarm" + tail] = _on("clavicle" + tail, "upperarm" + tail, turn, at)
		_limb(["upperarm" + tail, "lowerarm" + tail, "hand" + tail], hand, Vector3(out_way * 0.6, -1.0, -0.35), turn, at)
		_hand(side, (pose[side + "f"] as Vector3) * own, (pose[side + "p"] as Vector3) * own, float(pose[side + "g"]), turn)
		at["thigh" + tail] = _on("pelvis", "thigh" + tail, turn, at)
		var foot: Vector3 = (_at["foot" + tail] as Vector3) + (pose["f" + side] as Vector3) * own
		_limb(["thigh" + tail, "calf" + tail, "foot" + tail], foot, Vector3(out_way * 0.25, 0, 1), turn, at)
		turn["foot" + tail] = Basis(Vector3.UP, yaw * 0.5 + out_way * 0.12)
		turn["ball" + tail] = turn["foot" + tail]
	var out := {"at": _root.affine_inverse() * (at["pelvis"] as Vector3)}
	for bone: String in turn:
		var parent := _above(bone)
		var up: Basis = _root.basis.orthonormalized() if parent == "Root" else (turn[parent] as Basis) * (_rest[parent] as Basis)
		out[bone] = (up.inverse() * (turn[bone] as Basis) * (_rest[bone] as Basis)).get_rotation_quaternion()
	return out


static func _above(bone: String) -> String:
	const PARENTS := {"pelvis": "Root", "spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_01": "spine_03", "head": "neck_01",
		"clavicle": "spine_03", "upperarm": "clavicle", "lowerarm": "upperarm", "hand": "lowerarm", "thigh": "pelvis", "calf": "thigh", "foot": "calf", "ball": "foot"}
	if PARENTS.has(bone):
		return PARENTS[bone]
	var side := bone.right(2)
	var part := bone.left(-2)
	if PARENTS.has(part):
		return PARENTS[part] if part == "clavicle" or part == "thigh" else str(PARENTS[part]) + side
	var joint := part.right(1).to_int()  # a finger
	return "hand" + side if joint == 1 else "%s%d%s" % [part.left(-1), joint - 1, side]


func _on(parent: String, bone: String, turn: Dictionary, at: Dictionary) -> Vector3:
	return (at[parent] as Vector3) + (turn[parent] as Basis) * ((_at[bone] as Vector3) - (_at[parent] as Vector3))


## Bends an arm or a leg so its end gets to `goal`, the elbow or knee towards `out`.
func _limb(bones: Array[String], goal: Vector3, out: Vector3, turn: Dictionary, at: Dictionary) -> void:
	var top: Vector3 = at[bones[0]]
	var one: Vector3 = (_at[bones[1]] as Vector3) - (_at[bones[0]] as Vector3)
	var two: Vector3 = (_at[bones[2]] as Vector3) - (_at[bones[1]] as Vector3)
	var a := one.length()
	var b := two.length()
	var way := goal - top
	var far := clampf(way.length(), absf(a - b) + 0.02, (a + b) * 0.985)
	way = way.normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var side := (out - way * out.dot(way)).normalized()
	var joint := top + way * along + side * sqrt(maxf(0.0, a * a - along * along))
	var end := top + way * far
	turn[bones[0]] = _frame(joint - top, (joint - top).cross(end - joint)) * _frame(one, one.cross(two)).inverse()
	turn[bones[1]] = _frame(end - joint, (joint - top).cross(end - joint)) * _frame(two, one.cross(two)).inverse()
	at[bones[1]] = joint
	at[bones[2]] = end


func _hand(side: String, fingers: Vector3, palm: Vector3, grip: float, turn: Dictionary) -> void:
	var tail := "_" + side
	var wrist: Vector3 = _at["hand" + tail]
	var along: Vector3 = (_at["middle_01" + tail] as Vector3) - wrist
	var across: Vector3 = (_at["pinky_01" + tail] as Vector3) - (_at["index_01" + tail] as Vector3)
	var inside := across.cross(along) if side == "l" else along.cross(across)
	var held := _frame(fingers, palm) * _frame(along, inside).inverse()
	turn["hand" + tail] = held
	# The forearm takes half of the wrist's twist, like a real one.
	var fore: Basis = turn["lowerarm" + tail]
	var bone: Vector3 = (fore * (wrist - (_at["lowerarm" + tail] as Vector3))).normalized()
	var spin := (held * fore.inverse()).get_rotation_quaternion()
	var angle := 2.0 * atan2(Vector3(spin.x, spin.y, spin.z).dot(bone), spin.w)
	turn["lowerarm" + tail] = Basis(bone, wrapf(angle, -PI, PI) * 0.5) * fore
	var hinge := along.cross(inside).normalized()
	for finger: String in FINGERS:
		for joint in range(1, 4):
			turn["%s_0%d%s" % [finger, joint, tail]] = held * Basis(hinge, grip * [1.4, 2.8, 3.6][joint - 1])
	# The thumb folds over the fingers.
	var on := along.normalized()
	var thumb_goals: Array[Vector3] = [on * 0.7 + inside.normalized() * 0.7, on * 0.45 + inside.normalized() * 0.5 + across.normalized() * 0.6, across.normalized() + inside.normalized() * 0.1]
	var thumb := ((_at["thumb_03" + tail] as Vector3) - (_at["thumb_02" + tail] as Vector3)).normalized()
	for joint in range(1, 4):
		var fold := Quaternion(thumb, thumb_goals[joint - 1].normalized())
		turn["thumb_0%d%s" % [joint, tail]] = held * Basis(Quaternion.IDENTITY.slerp(fold, grip))


## Axes along `way`, with `up` as near as it can be.
static func _frame(way: Vector3, up: Vector3) -> Basis:
	var x := way.normalized()
	var z := x.cross(up)
	if z.length_squared() < 1e-8:
		z = x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT)
	z = z.normalized()
	return Basis(x, z.cross(x), z)
