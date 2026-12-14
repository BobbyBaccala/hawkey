extends Node3D
## CC0 skinned human foundation, original kit and procedural two-bone hockey posing.
const Human = preload("res://assets/player-base-v1.glb")
const Uniform = preload("res://assets/uniform.gdshader")
const Arena = preload("res://scripts/arena.gd")
const StickModel = preload("res://scripts/stick_model.gd")
const Gear = preload("res://scripts/gear_builder.gd")
const Mocap = preload("res://scripts/mocap.gd")
const StrokeAnim = preload("res://scripts/stroke_anim.gd")
const Kit = preload("res://scripts/kit_materials.gd")
## Sculpted sweater and breezers modelled in Blender (tools/blender/kit_v2.py),
## skinned to the same base skeleton. Goalies and officials keep the
## procedural kit.
# Kit v6 (tools/blender/kit_v6.py): v5 plus a strong breezer leg taper. v2/v5 GLBs stay in assets/kit for rollback.
const KitMeshes = preload("res://assets/kit/skater-kit-v12.glb")
const MESH_KIT := true
## Local incoming-pad candidate; false retains the original procedural pad.
const MESH_GOALIE_PAD := true
const PadMeshes = preload("res://assets/gear/goalie-pads-v2.glb")
## Goalie stick from the owner's downloaded stick model with every logo
## blanked before baking (tools/blender/goalie_stick_v1.py). Origin at the heel,
## +Y up the shaft, toe toward +X; GOALIE_STICK_SCALE gives a 1.45 m stick with
## a 66 cm (26 in) paddle.
const MESH_GOALIE_STICK := true
const GoalieStickMesh = preload("res://assets/gear/goalie-stick-v1.glb")
const GoalieStickShader = preload("res://assets/goalie_stick.gdshader")
const GOALIE_STICK_SCALE := 12.0
static var pad_parts := {}
const MESH_GOALIE_MASK := true
const GoalieMaskMeshes = preload("res://assets/gear/goalie-mask-v1.glb")
static var goalie_mask_parts := {}
## Skater skates from Blender (night shift item 2: HKY skate, CC-BY 4.0, see
## assets/CREDITS.md): boot_L/R rigid on the foot, cuff_L/R on the ankle pivot.
## false = procedural Gear.skate()/skate_cuff() (goalies always use those).
const MESH_SKATE := true
const SkateMeshes = preload("res://assets/gear/skate-v1.glb")
static var skate_parts := {}
## Skater helmet from Blender (night shift item 3: Novichkov helmet, CC-BY 4.0,
## all logos/markings removed, see assets/CREDITS.md): helmet_shell (team
## colour), helmet_fittings (liner, ear clips, chin strap), helmet_visor.
## false = procedural Gear.skater_helmet()/helmet_fittings()/visor().
const MESH_HELMET := true
## Skater head from the MetaHuman-derived scan (assets/CREDITS.md): decimated
## to ~8.5k tris, skinned to the base rig's head/neck binds, with the base
## mesh's head surface hidden (uniform.gdshader hide_head). Eyes carry baked
## vertex colours. false = the base MakeHuman head (goalies/referees always).
const MESH_HEAD := true
const HeadMeshes = preload("res://assets/gear/head-v1.glb")
static var _head_cache := {}
const HelmetMeshes = preload("res://assets/gear/helmet-v2.glb")
## Puts the GLB's crown on the procedural crown (centre + HELMET_H) and its
## length centre on the procedural shell's (back is 4% deeper).
const HELMET_MESH_OFFSET := Vector3(0, -0.086, -0.0025)
## 4% wider than modelled so the inner wall of the side vents clears the
## base head's temples.
const HELMET_MESH_SCALE := Vector3(1.04, 1.0, 1.0)
static var helmet_parts := {}
## Skater gloves from Blender (night shift item 4: our own design, built by
## tools/blender/glove_v1.py): closed fist with three padded segments per
## finger, backhand rolls, thumb lock and a banded cuff. Vertex colours are
## masks recoloured per team (glove_part). false = procedural Gear.skater_glove().
const MESH_GLOVE := true
const GloveMeshes = preload("res://assets/gear/glove-v2.glb")
static var glove_parts := {}
const KIT_HEM := 0.9
const KIT_COLLAR := 1.535
const BREEZER_SHELL := Color("#151c24")
static var _kit_cache := {}
const MOCAP_HIP_HEIGHT := 0.958
# Captured clip blended over the procedural pose (celebrations, save reactions).
var mocap := {}
var mocap_time := 0.0
var mocap_weight := 0.0
var mocap_fade := 0.0
var mocap_loop := false
var mocap_mask: Array = []
var mocap_rate := 1.0
var mocap_end := 0.0
var mocap_strength := 1.0
# Goalie layers: captured idle breathing/weight shift and lateral shuffles.
var idle_data := {}
var idle_time := 0.0
var shuffle_data: Array = [{},{}]
var shuffle_time := 0.0
var shuffle_weight := 0.0
var lateral := 0.0
var last_world := Vector3.INF
var raised_stick := 0.0
var posed_wrists: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var posed_elbows: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var kit := Color("#116c9e")
## Secondary team colour for pad, glove and mask graphics; derived from kit when unset.
var accent := Color(0,0,0,0)
var number := "17"
var goalie := false
var referee := false
var nameplate: Label3D
## Surname sewn on the back (twill in the jersey shader).
var nameplate_text := ""
var phase := 0.0
## Commanded butterfly drop (0 standing .. 1 knees down), written by the match
## (a constant-rate ramp) and read back unchanged. Poses use butterfly_posed,
## the same drop eased by position (smoothstep): the knees leave the stance
## and land on the ice with zero speed instead of starting and stopping dead,
## the middle of the drop is quicker, and the half-way point is unchanged.
var butterfly := 0.0
var butterfly_posed := 0.0
var shot_follow := 0.0
var shot_charge := 0.0
## Stick strokes (stroke_anim.gd): shots, passes, dekes, tips, poke checks.
## stroke_kind "" = none. stroke_hold >= 0 parks the stroke at that time (a
## held shot charge, a loaded one-timer). A new stroke (or the end of one)
## cross-fades from the pose it interrupts over STROKE_FADE.
const STROKE_FADE := 0.09
var stroke_kind := ""
var stroke_t := 0.0
var stroke_hold := -1.0
var stroke_charging := false
## Shot the user is winding up while the shoot button is held (set by the match).
var charge_kind := ""
var stroke_from := {}
var stroke_fade := 1.0
var stroke_spot := Vector3.ZERO
var stroke_out := {}
var desired_stick := Vector2.ZERO
## Puck carrier (set by the match each tick). A carrier who isn't steering
## the stick himself (CPU, or the user with the right stick centred)
## stickhandles: the blade dribbles the puck side to side (DRIBBLE_*),
## narrower and slower at full speed with the puck pushed out in front.
var carrying := false
## Pass on its way to him (set by the match): the blade reaches out toward
## the puck's line (reach_point, rig space) before it arrives.
var reach_point := Vector3.INF
var reach_w := 0.0
var dribble_t := 0.0
const DRIBBLE_HZ := 1.5
const DRIBBLE_X := 0.42
var stick_intent := Vector2.ZERO
var goalie_save_height := 0.0
## Goalie save selection. Each save type has its own blend weight so a new
## save can interrupt the recovery from the last one. save_target is the
## puck's predicted crossing point in rig space: x across (+x = catching
## side), y height above the ice.
## Besides the saves: "body" (a shot into the chest: both arms clamp in to
## trap it), "rvh_left"/"rvh_right" (reverse VH post seal on the glove /
## blocker post: that pad flat on the ice along the goal line, the other
## skate planted, knee up, to push across), "poke" (poke check: the stick
## shoots out along the ice at the carrier, chest over it) and "cover" (the
## puck frozen under the catcher in front of the pads for a whistle).
const SAVE_KINDS := ["glove","blocker","pad_left","pad_right","splits_left","splits_right","stack_left","stack_right","body","rvh_left","rvh_right","poke","cover"]
var save_speeds := {"glove":0.0,"blocker":0.0,"pad_left":0.0,"pad_right":0.0,"splits_left":0.0,"splits_right":0.0,"stack_left":0.0,"stack_right":0.0,"body":0.0,"rvh_left":0.0,"rvh_right":0.0,"poke":0.0,"cover":0.0}
const SAVE_SNAP := 24.0
const SAVE_RECOVER := 10.0
var save_weights := {"glove":0.0,"blocker":0.0,"pad_left":0.0,"pad_right":0.0,"splits_left":0.0,"splits_right":0.0,"stack_left":0.0,"stack_right":0.0,"body":0.0,"rvh_left":0.0,"rvh_right":0.0,"poke":0.0,"cover":0.0}
## Poke check: how far out the stick goes along the ice (rig z of the blade)
## and where the stick hand drives to; cover: where the catcher pins the puck.
const POKE_BLADE := Vector3(-0.12,0.042,1.62)
const POKE_GRIP := Vector3(-0.22,0.42,0.92)
const COVER_GLOVE := Vector3(0.10,0.30,0.66)
const COVER_BEND := 0.42
## Reverse VH: the off-post skate planted out to its side and a little
## forward, knee up; hips shift toward the post.
const RVH_ANKLE := Vector3(0.52,0.115,0.20)
const RVH_HIP_SHIFT := 0.10
## Pad stack (desperation save when already sliding toward a low, wide shot):
## the goalie goes down on his side with both legs straight and together, so
## the two pads stack into a wall facing the shooter, feet to the post, the
## lead-side hand up over the stack. Posed upright in rig space (legs
## together, body straight) and then the whole rig rolls STACK_ROLL about its
## forward axis, slides STACK_SHIFT toward the post and lifts STACK_LIFT so
## the lower side rests on the ice. Chosen when the goalie's lateral speed
## toward the shot is above STACK_SLIDE (m/s), and kept once started.
const STACK_ROLL := 1.48
const STACK_SHIFT := 0.95
const STACK_LIFT := 0.31
## Pad-stack dive shape (see the rig placement at the end of pose()).
const DIVE_ARC := 0.16        # m off the ice at mid-dive (going in only)
const DIVE_ROLL_LAG := 1.6    # roll = weight^lag: the body turns after the hips move
## 1 while diving into a stack, easing to 0 otherwise (no jump in the arc).
var dive_air := 0.0
## Butterfly knee width: the rigid pads (thigh rise in line with the shin)
## meet edge to edge at the five-hole without crossing. The ankles move out
## by the same amount so the shins keep their length and angle.
const BFLY_KNEE_X := 0.34
const STACK_SLIDE := 1.6
const STACK_LEG := 0.83
## Rig roll applied for the pad stack this frame (removed again when the
## goalie's own lateral speed is measured).
var stack_roll := 0.0
## Splits (desperation save for low shots past the pad-extension reach): hips
## drop to SPLITS_HIP over the ice and slide SPLITS_SHIFT toward the puck, both
## legs straighten out along the ice (SPLITS_LEG hip-to-ankle), pad faces to
## the shooter, the lead leg to the post.
const SPLITS_X := 1.0
const SPLITS_HIP := 0.32
const SPLITS_SHIFT := 0.22
const SPLITS_LEG := 0.86
var save_kind := ""
var save_target := Vector2(0,0.8)
const ARM_REACH := 0.55
## Save body language: torso lean toward a glove/blocker reach (rad per metre
## of reach past 0.2 m, capped), and on a pad extension the sideways lean,
## forward bend and turn of the chest out over the lead pad.
const SAVE_LEAN_GAIN := 0.75
const SAVE_LEAN_MAX := 0.42
const PAD_SAVE_LEAN := 0.40
const PAD_SAVE_BEND := 0.30
const PAD_SAVE_TURN := 0.18
## Grip-to-heel length of a goalie stick in the ready stance (metres).
const GOALIE_STICK_REACH := 0.62
var blade_position := Vector3(-0.20,0.035,0.95)
var stick_shaft: MeshInstance3D
var stick_blade: MeshInstance3D
var grip_tape: MeshInstance3D
var goalie_paddle: MeshInstance3D
var goalie_stick_mesh: MeshInstance3D
var knees: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var pad_size := Vector3(0.28,0.73,0.14)
## Pad centre in front of the shin axis: the pad back sits on the shin.
const PAD_STANDOFF := 0.09
## Goalie ankle in the butterfly: foot pointed 15 degrees past square.
const ANKLE_PLANTAR := 0.26
var pad_visuals: Array[Node3D] = []
var pad_rears: Array[MeshInstance3D] = []
## Visible pad thickness multiplier over the 10 cm source mesh (pro pads are
## about 15 cm deep at the shin) and how far it may extend down over the boot.
const PAD_THICKEN := 1.35
## The source pad is 73 cm long; a senior pad with thigh rise is about 91 cm
## (34 in + 2 in), so the drawn pad is a constant 1.25x longer, 1.016x wider
## (27.94 cm = 11 in) and PAD_THICKEN deeper. Its knee landing is pinned to the
## knee every frame instead of being stretched or squashed with the pose.
const PAD_VIS_SCALE := Vector3(1.016,1.25,1.35)
## Drawn pad sits this far in front of the collision pad: the pad back clears
## the shin and the boot sits in the channel, not in the padding.
const PAD_VIS_Z := 0.042
## Goalie sweater hem above the skater hem: it ends at the hips, over the top
## of the wide pants, instead of hanging through the crouched thighs.
const GOALIE_HEM_RISE := 0.075
const PAD_DROP_MAX := 0.19
const RISE_SIGN := 1.0
## Thigh rises are narrower than the pad face (constant).
const RISE_WIDTH := 0.86
var stick_blade_length := 0.28
var torso_pose := Transform3D.IDENTITY
var number_label: Label3D
var goalie_gloves: Array[Node3D] = []
var skater_gloves: Array[Node3D] = []
var cloth_sleeves: Array[MeshInstance3D] = []
var rig: Node3D
var skeleton: Skeleton3D
var rest: Dictionary = {}
var feet: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var skates: Array[Node3D] = []
## Player skate ankle cuffs (children of skates[i]), aligned to the shin.
var skate_cuffs: Array[MeshInstance3D] = []
var helmet: Node3D
var shirt: Node3D
## Cut-resistant neck guard (skaters): fills the collar up to the jaw.
var neck_guard: MeshInstance3D
var sticks: Node3D
var pads: Array[Node3D] = []
var thigh_rises: Array[Node3D] = []
var pant_legs: Array[MeshInstance3D] = []
var socks: Array[MeshInstance3D] = []
## Sock above the knee (Gear.sock_thigh), up the thigh under the breezer hem.
var sock_thighs: Array[MeshInstance3D] = []   # unused since 2026-12-14 (one skinned sock per leg)
var push_blend := 0.0
var push_rate := 0.0
var posed_head := Vector3.ZERO
var bend := Basis.IDENTITY
## Per-leg stride state from stride_foot(): ankle (rig space), skate yaw/edge
## roll, and push extension 0..1. Filled each pose() for skaters.
var stride: Array = [{},{}]
## Jersey cross-sections (half-width, height, half-depth) in shirt space: the
## torso volume arms and hands are kept outside of.
var jersey_sections: Array = []
## Hip offset applied this pose (stance drop, weight shift).
var posed_drop := Vector3.ZERO
## Skating stride (one leg at a time): each leg spends STANCE of its cycle on
## the ice (glide, then a push out to the side and back) and the rest lifting
## and swinging back under the body. Legs are half a cycle apart.
const STANCE := 0.62
const PLANT := Vector3(0.10, 0.115, 0.14)     # touch-down: under the hip, ahead
const TOE_OFF := Vector3(0.56, 0.115, -0.24)  # full extension: out and back
const GLIDE_FEET := [Vector3(0.15, 0.115, 0.10), Vector3(-0.15, 0.115, -0.12)]
const LEG_REACH := 0.86
const SKATE_DROP := 0.0525                    # ankle to skate origin
const RUNNER_TOE := 0.225                     # runner tip ahead of skate origin
const RUNNER_HEEL := 0.085                    # runner heel behind skate origin
const MAX_EDGE := 0.75                        # deepest edge roll (radians)                       # max hip-to-ankle (thigh 0.44 + shin 0.45)
## Hockey stop (skaters only). A hard deceleration from speed - the brake
## button, or the AI reversing - turns the hips ~80 degrees across the line of
## travel; both blades scrape sideways (lead foot on its inside edge, trail foot
## on its outside edge), knees bend, the hips drop and sit back away from the
## travel, the stick reaches out front, and snow sprays off the blades. Detected
## here from the speed passed to animate(), so lab.gd and match.gd need no
## extra calls.
const SnowSpray = preload("res://scripts/snow_spray.gd")
const BoardHop = preload("res://scripts/board_hop.gd")
## Board hop (line change, board_hop.gd): progress 0..1 (-1 = not hopping),
## path in the parent's space, and the current tuck / crouch / lean weights.
var hop_u := -1.0
var hop_a := Vector3.ZERO
var hop_b := Vector3.ZERO
var hop_board_x := 0.0
var hop_state := {}
## Visual yaw when the hop started: the skater turns from it toward the hop
## facing over the first BoardHop.TURN_IN of the hop instead of snapping.
var hop_yaw0 := 0.0
## Stick lift (0..1) that keeps the blade out of the boards during a hop
## (board_clearance_carry(), rate-limited; -1 = take the first need as is).
var hop_guard := -1.0
## How firmly the top hand is planted on the board cap (0..1) this frame.
var hand_plant := 0.0
## Board hop stick carry (0..1, board_hop.gd "carry"): the stick is lifted off
## the ice with the blade up so it clears the boards; see carry_knob().
var stick_carry := 0.0
## Carried stick (rig space): the knob a little below the normal top-hand grip,
## in front of the top-hand hip, and the shaft angled up, forward and out to
## the blade side so the blade rides high over the boards.
const CARRY_KNOB := Vector3(-0.12,-0.30,0.02)
const CARRY_DIR := Vector3(-0.40,0.88,0.25)
const CARRY_LENGTH := 1.40
const PLANT_REACH_FADE := 0.10
## A planted arm may straighten fully (upper 0.28 + forearm 0.29 m).
const PLANT_REACH := 0.565
## Seated on the bench (arena_benches.gd drives these through pose_seated()):
## seat 0 = normal stance, 1 = sitting on the bench edge, thighs forward,
## skates on the floor. seat_lean leans the upper body over the knees,
## seat_yaw turns body and head toward the play (+ = rig +x), seat_slump drops
## the shoulders and head (conceded a goal), cheer stands him up with the
## arms (and the stick) raised. seat_stick: holds his stick leaning back
## against him, blade on the floor in front; otherwise the gloves rest on
## the knees.
var seat := 0.0
var seat_lean := 0.3
var seat_yaw := 0.0
var seat_slump := 0.0
var seat_stick := true
var seat_spread := 0.15
var cheer := 0.0
var cheer_pump := 0.0
## Up off the bench to go out on a line change: standing tall (less crouch
## than the skating stance), leaning a little forward, hands on the stick.
var stand_tall := 0.0
## Walking on the bench floor in skates (arena_benches.gd seat walk, needs
## stand_tall): walk_amount 0..1 blends the step in, walk_phase (radians,
## advanced by distance walked: one cycle = WALK_CYCLE metres, two steps)
## drives it, walk_dir is the direction of travel in rig space (x, z).
var walk_amount := 0.0
var walk_phase := 0.0
var walk_dir := Vector2(0,1)
const WALK_CYCLE := 0.72
## Share of the cycle each skate is planted (both down at the hand-overs).
const WALK_STANCE := 0.62
const WALK_LIFT := 0.075
const WALK_WIDTH := 0.13
## World spot each planted skate is pinned to (null in the swing), and where
## (world) it lifted off from, so a skate never glides over the floor -
## even while he turns and curves.
var walk_plants: Array = [null,null]
var walk_lift_from: Array = [Vector3.ZERO,Vector3.ZERO]
## World spot each swinging skate lands on (picked at lift-off, null while
## planted), and the body turn while walking (rig yaw per radian of
## walk_phase, smoothed) the landing is aimed ahead by (at most
## WALK_TURN_LEAD_MAX rad).
var walk_land: Array = [null,null]
var _walk_land_w: Array = [0.0,0.0]
## Turn rate (rad of yaw per rad of walk_phase) at which a swing fully lands
## on its world spot instead of the rig-space target.
const WALK_TURN_WORLD := 0.15
var _walk_turn_rate := 0.0
var _walk_last_yaw := 0.0
var _walk_last_phase := -1.0
const WALK_TURN_LEAD_MAX := 1.2
## Closing steps (0..1) once the walk has stopped (walk_phase frozen, body
## still, walk_amount still 1): each skate that is not already where it stands
## lifts and sets down in its standing spot, one after the other (a skate left
## in the air goes first), so the walk ends on two planted skates in the
## standing stance instead of sliding them there.
var walk_close := 0.0
var _close_from: Array = [Vector3.ZERO,Vector3.ZERO]
var _close_first := 0
var _closing := false
var _walk_ankle: Array = [Vector3.ZERO,Vector3.ZERO]
var _walk_fresh: Array = [true,true]

func walk_reset() -> void:
	walk_phase = 0.0
	walk_plants = [null,null]
	walk_land = [null,null]
	_walk_turn_rate = 0.0
	_walk_last_phase = -1.0
	walk_close = 0.0
	_closing = false
	_walk_fresh = [true,true]

## Closing step for skate `i`: 0..1 progress at walk_close `c` (first skate
## over the first half, the other over the second).
static func close_step(c: float, first: bool) -> float:
	return clampf(c*2.0 if first else c*2.0-1.0,0.0,1.0)
## Hip joint drop from the standing rest pose to sitting on a 0.48 m seat
## (hip ~0.58 m up, 0.17 m behind the figure origin at the seat's front edge).
const SEAT_DROP := Vector3(0,-0.38,-0.17)
const SEAT_ANKLE := Vector3(0.15,0.145,0.33)
## Seated stick, held as players do on the bench: the top hand round the
## shaft in front of the chin, the stick nearly upright (blade on the floor a
## little ahead of the skates, SEAT_BLADE_AHEAD past the hand) and the shaft
## running on past the hand so the knob stands above the helmet and shows over
## the boards. SEAT_KNOB is the hand's grip point on the shaft.
const SEAT_KNOB := Vector3(-0.17,0.06,0.30)
const SEAT_STICK_LENGTH := 1.45
const SEAT_BLADE_AHEAD := 0.36
const STOP_MIN_SPEED := 4.0      # m/s needed to start a stop
const STOP_DECEL := 7.0          # m/s^2 (smoothed) that counts as a hard stop
const STOP_ANGLE := 1.38         # hips turned this far from the travel (~79 deg)
var stopping := false
## 0..1 blend of the skid pose (eased in pose()).
var stop_weight := 0.0
## +1: travel runs toward the skater's right (rig -x); -1: toward the left.
var stop_side := 1.0
## Rig yaw (relative to this node) the stop turns the hips to.
var stop_yaw := 0.0
var stop_timer := 0.0
## Smoothed deceleration (m/s^2, + = slowing) and the speed it came from.
var decel := 0.0
var last_speed := -1.0
## World-space velocity of this node, smoothed (while in the tree).
var travel := Vector3.ZERO
## Smoothed low-speed brake turn of both skates (the old Ctrl brake look).
var brake_turn := 0.0
var sprays: Array = []
## Faceoff stance (match.gd sets it when players line up at a dot): 0..1 blend,
## the target it eases toward, and the role - 0 centre (deep crouch, blade on
## the ice by the dot), 1 winger, 2 defenceman (taller, stick on the ice).
var faceoff := 0.0
var faceoff_target := 0.0
var faceoff_role := 0
const FACEOFF_DROP := [Vector3(0,-0.30,-0.07),Vector3(0,-0.24,-0.05),Vector3(0,-0.17,-0.03)]
const FACEOFF_BEND := [1.02,0.80,0.66]
const FACEOFF_FEET := [0.33,0.28,0.24]
## Centre's blade: square on the ice just right of his line, ahead of the skates.
const FACEOFF_BLADE := [Vector3(-0.16,0.029,0.80),Vector3(-0.30,0.029,0.88),Vector3(-0.34,0.029,0.92)]
## Faceoff draw (centres; match.gd drives it): seconds since the linesman let
## go of the puck (-1: no draw), and the result once the puck hits the ice -
## +1 won (blade sweeps the puck back to the forehand side), -1 lost (blade
## jabs across to tie up the winner's stick), 0 still falling (blade poised).
var draw_time := -1.0
var draw_result := 0
var draw_result_time := 0.0
## How long the winning sweep / losing jab takes once the puck lands.
const DRAW_SWEEP := 0.22
## Rig-space blade travel: poised over the drop, winning pull, losing jab.
const DRAW_POISED := Vector3(0.0,0.035,-0.07)
const DRAW_WIN := Vector3(-0.30,0.0,-0.46)
const DRAW_LOSE := Vector3(0.24,0.0,0.12)
## Tie-up after the draw: the loser drives his hip and shoulder into the winner
## (rig slides forward and rolls toward his stick side) while the winner gives
## a little ground. tie_up_weight() envelope, seconds after the puck lands.
const TIE_UP_IN := 0.12
const TIE_UP_HOLD := 0.42
const TIE_UP_OUT := 0.72
const TIE_UP_LOSER_SHIFT := Vector3(0.05,-0.02,0.15)
const TIE_UP_LOSER_ROLL := -0.14
const TIE_UP_WINNER_SHIFT := Vector3(0.0,0.0,-0.06)
const TIE_UP_WINNER_ROLL := 0.06
## Linesman: 0..1 weight of the right arm held out over the dot with the puck,
## and the target it eases toward (match.gd sets it while lining up).
var drop_hand := 0.0
var drop_hand_target := 0.0
## Rig-space wrist when holding the puck out over the dot, bent at the waist.
const DROP_HAND := Vector3(-0.06,0.80,0.95)
## Linesman waving a centre out of the circle (faceoff violation): 0..1 weight
## of the free (left) arm thrown out to the side, swinging with wave_phase.
var wave_out := 0.0
var wave_phase := 0.0
## Linesman's lean over the dot while holding the puck (radians).
const DROP_LEAN := 0.72
## Backward skating (C-cuts): back_skate eases toward back_skate_target; while
## it is up each skate in turn pushes a C on the ice (out to the side with the
## heel turned out, curling round in front and back in under the hip) while
## the other glides under the body; hips sit low and back over the glide foot.
## back_phase advances with speed (one full two-foot cycle per BACK_CYCLE m).
var back_skate := 0.0
var back_skate_target := 0.0
var back_phase := 0.0
const BACK_CYCLE := 2.4
const BACK_BASE := Vector3(0.13,0.115,0.0)    # glide foot under the hip
const BACK_C := Vector3(0.22,0.0,0.11)        # C half-axes: out, forward
const BACK_TOE_IN := 0.34                     # heel-out turn at the start of a cut
const BACK_DROP := Vector3(0,-0.23,-0.07)     # sat down, weight back

## Rig-space blade offset of the faceoff draw (zero when not drawing).
func draw_blade_offset() -> Vector3:
	if draw_time < 0.0 or faceoff_role != 0 or goalie or referee: return Vector3.ZERO
	# Poised: the blade lifts a touch and cocks back as the puck falls.
	var poised := DRAW_POISED*smoothstep(0.0,0.10,draw_time)
	if draw_result == 0: return poised
	var t := clampf((draw_time-draw_result_time)/DRAW_SWEEP,0.0,1.0)
	var e := 1.0-pow(1.0-t,3.0)
	return poised*(1.0-e)+(DRAW_WIN if draw_result > 0 else DRAW_LOSE)*e

## 0..1 weight of the post-draw tie-up body contact (0 when not drawing).
func tie_up_weight() -> float:
	if draw_time < 0.0 or draw_result == 0 or faceoff_role != 0 or goalie or referee: return 0.0
	var t := draw_time-draw_result_time
	if t <= 0.0 or t >= TIE_UP_OUT: return 0.0
	if t < TIE_UP_IN: return smoothstep(0.0,TIE_UP_IN,t)
	if t < TIE_UP_HOLD: return 1.0
	return 1.0-smoothstep(TIE_UP_HOLD,TIE_UP_OUT,t)

## Rig offset (rig-space shift, roll) of the tie-up for this centre.
func tie_up_offset() -> Array:
	var w := tie_up_weight()
	if w <= 0.0: return [Vector3.ZERO,0.0]
	if draw_result < 0: return [TIE_UP_LOSER_SHIFT*w,TIE_UP_LOSER_ROLL*w]
	return [TIE_UP_WINNER_SHIFT*w,TIE_UP_WINNER_ROLL*w]

## Rig-space wrist the linesman holds the puck in (for match.gd to place it).
func drop_hand_world() -> Vector3:
	return rig.to_global(posed_wrists[1]+Vector3(0,-0.05,0.03))

## Eased 0..1 weight of the faceoff stance.
func faceoff_blend() -> float:
	if goalie or referee: return 0.0
	var x := clampf(faceoff,0.0,1.0)
	return x*x*(3.0-2.0*x)

func material(color: Color, roughness: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func ellipsoid(parent: Node3D, size: Vector3, position_: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1
	sphere.radial_segments = 24
	sphere.rings = 12
	instance.mesh = sphere
	instance.material_override = material(color)
	instance.scale = size
	instance.position = position_
	parent.add_child(instance)
	return instance

func block(parent: Node3D, size: Vector3, position_: Vector3, color: Color) -> MeshInstance3D:
	var helper := Arena.new()
	var result := helper.block(parent,size,position_,color)
	helper.free()
	return result

func segment(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var helper := Arena.new()
	helper.tube(parent,a,b,radius,color)
	helper.free()

func _ready() -> void:
	add_to_group("skater_visuals")
	if accent.a == 0: accent = kit.darkened(0.45)
	rig = Node3D.new()
	rig.rotation.y = PI # Imported human faces +Z; game-facing direction is -Z.
	add_child(rig)
	var human := Human.instantiate()
	rig.add_child(human)
	skeleton = human.find_child("Skeleton3D",true,false)
	for i in range(skeleton.get_bone_count()):
		rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)
	var uniform := ShaderMaterial.new()
	uniform.shader = Uniform
	body_material = uniform
	uniform.set_shader_parameter("team_color",kit)
	uniform.set_shader_parameter("hide_pants",not referee)
	uniform.set_shader_parameter("hide_socks",not referee and not goalie)
	mesh_head = MESH_HEAD
	uniform.set_shader_parameter("hide_neck",mesh_head or (not referee and not goalie))
	uniform.set_shader_parameter("hide_head",mesh_head)
	uniform.set_shader_parameter("skin_detail",Kit.skin_texture())
	uniform.set_shader_parameter("has_skin_detail",true)
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			child.material_override = uniform
	if mesh_head: build_mesh_head()
	helmet = Node3D.new()
	rig.add_child(helmet)
	build_helmet()
	shirt = Node3D.new()
	rig.add_child(shirt)
	mesh_kit = MESH_KIT and not goalie and not referee
	build_jersey()
	if mesh_head or (not goalie and not referee):
		neck_guard = MeshInstance3D.new()
		neck_guard.name = "NeckGuard"
		neck_guard.mesh = ArrayMesh.new()
		var guard_mat := StandardMaterial3D.new()
		guard_mat.albedo_color = Color("#10151b")
		guard_mat.roughness = 0.95
		guard_mat.metallic_specular = 0.12
		guard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		neck_guard.material_override = guard_mat
		rig.add_child(neck_guard)
	sticks = Node3D.new()
	rig.add_child(sticks)
	stick_shaft=MeshInstance3D.new()
	if goalie:
		var shaft_mesh:=BoxMesh.new()
		shaft_mesh.size=Vector3(0.018,1,0.012)
		stick_shaft.mesh=shaft_mesh
		stick_shaft.material_override=material(Color("#171f28"),0.35)
	else:
		stick_shaft.mesh=StickModel.shaft_mesh()
		stick_shaft.material_override=StickModel.material()
	sticks.add_child(stick_shaft)
	stick_blade_length=0.39 if goalie else 0.28
	if goalie:
		stick_blade=build_blade()
	else:
		stick_blade=MeshInstance3D.new()
		stick_blade.mesh=StickModel.blade_mesh(stick_blade_length,StickModel.tape_for(number))
		stick_blade.material_override=StickModel.material()
	sticks.add_child(stick_blade)
	if goalie:
		goalie_paddle=block(sticks,Vector3(0.088,1,0.026),Vector3.ZERO,Color("#e3e7e9"))
		if MESH_GOALIE_STICK:
			var src: MeshInstance3D = GoalieStickMesh.instantiate().find_child("goalie_stick",true,false)
			goalie_stick_mesh=MeshInstance3D.new()
			goalie_stick_mesh.name="GoalieStick"
			goalie_stick_mesh.mesh=src.mesh
			# The bake lost the red graphic: team colours are painted on the
			# paddle by the stick shader over the baked texture.
			var baked: StandardMaterial3D = src.mesh.surface_get_material(0)
			var stick_mat := ShaderMaterial.new()
			stick_mat.shader = GoalieStickShader
			stick_mat.set_shader_parameter("albedo_tex",baked.albedo_texture)
			stick_mat.set_shader_parameter("kit",kit)
			stick_mat.set_shader_parameter("accent",accent)
			goalie_stick_mesh.material_override = stick_mat
			src.get_parent().free()
			sticks.add_child(goalie_stick_mesh)
			# The box shaft, paddle and blade stay as the save collision/clipping
			# proxies; only the scanned stick is drawn.
			for proxy in [stick_shaft,goalie_paddle,stick_blade]:
				proxy.visible=false
	grip_tape=block(sticks,Vector3(0.035,0.11,0.035),Vector3.ZERO,Color("#cad2d7"))
	if mesh_kit:
		build_mesh_kit_lower()
	for side in [1.0,-1.0]:
		if not mesh_kit:
			var sleeve:=MeshInstance3D.new()
			sleeve.mesh=ArrayMesh.new()
			# Goalie sleeves carry the shoulder yoke over the cap (see the sweater).
			sleeve.material_override=Kit.sleeve(kit,accent,referee,GOALIE_SLEEVE_YOKE if goalie else 0.0)
			rig.add_child(sleeve)
			cloth_sleeves.append(sleeve)
		if not referee and not mesh_kit:
			# Goalie pants are in the bright team colour with an accent stripe and
			# white piping down the outside (pro goalie pants); skater breezers
			# are dark with a kit stripe.
			var pants := add_mesh(rig,Gear.pants_leg(side,accent,kit,0.0,true) if goalie else Gear.pants_leg(side,kit,Color("#151c24"),1.0))
			pants.material_override=Kit.breezers()
			pant_legs.append(pants)
		if not referee:
			if not goalie:
				# One skinned sock per leg, from under the breezer hem over the
				# knee into the skate cuff (build_skinned_sock): the skeleton bends
				# it at the knee, so there is no seam between a thigh piece and a
				# shin piece (two rigid pieces showed a crease at a bent knee).
				var sock := skinned_garment("Sock"+("L" if side>0.0 else "R"),build_skinned_sock(".L" if side>0.0 else ".R",kit))
				sock.material_override=Kit.socks(kit,Color("#e4e8ea"))
				socks.append(sock)
		var skate := Node3D.new()
		rig.add_child(skate)
		build_skate(skate)
		skates.append(skate)
		if goalie:
			var pad := Node3D.new()
			rig.add_child(pad)
			build_pad(pad,side)
			pads.append(pad)
			# Catcher on the left (+x) hand, blocker on the stick hand.
			var glove := Node3D.new()
			rig.add_child(glove)
			add_mesh(glove,Gear.catcher(side,kit,accent) if side>0 else Gear.blocker(side,kit,accent))
			goalie_gloves.append(glove)
		else:
			var glove:=Node3D.new()
			rig.add_child(glove)
			build_player_glove(glove)
			skater_gloves.append(glove)
			if not referee:
				var spray := SnowSpray.new()
				add_child(spray)
				sprays.append(spray)
	blade_position=Vector3(-0.02,0.042,0.60) if goalie else Vector3(-0.36,0.029,1.05)
	if referee: sticks.visible=false
	pose(0,0)

func add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	parent.add_child(instance)
	return instance

## Mesh of one part of the Blender skate ("boot_L", "cuff_R", ...).
static func skate_part(part: String) -> Mesh:
	if skate_parts.is_empty():
		var scene: Node = SkateMeshes.instantiate()
		for n in ["boot_L","boot_R","cuff_L","cuff_R"]:
			skate_parts[n] = (scene.find_child(n,true,false) as MeshInstance3D).mesh
		scene.free()
	return skate_parts[part]

## Mesh of one part of the Blender helmet ("helmet_shell", ...).
static func helmet_part(part: String) -> Mesh:
	if helmet_parts.is_empty():
		var scene: Node = HelmetMeshes.instantiate()
		for n in ["helmet_shell","helmet_fittings","helmet_visor"]:
			helmet_parts[n] = (scene.find_child(n,true,false) as MeshInstance3D).mesh
		scene.free()
	return helmet_parts[part]

func build_skate(parent: Node3D) -> void:
	var side := "_L" if skates.size()==0 else "_R"
	# Goalies wear the same Blender boot and shin-following cuff as skaters.
	var mesh_skate := MESH_SKATE
	add_mesh(parent,skate_part("boot"+side) if mesh_skate else Gear.skate(goalie,goalie)).material_override=Kit.skate_boot()
	if mesh_skate or not goalie:
		# Ankle cuff follows the shin (posed in pose()), so the leg always
		# enters the boot.
		var cuff := add_mesh(parent,skate_part("cuff"+side) if mesh_skate else Gear.skate_cuff())
		cuff.material_override=Kit.skate_boot()
		cuff.name = "Cuff"
		skate_cuffs.append(cuff)

func build_pad(parent: Node3D, side: float) -> void:
	# Sculpted box-style pad: flat face, outer roll, knee/boot breaks, toe bridge.
	var hand := "L" if side > 0 else "R"
	# The visible pad hangs in its own node so its fit on the leg (length down
	# over the skate, thickness) is independent of the save collision box.
	var vis := Node3D.new()
	vis.name = "PadVisual"
	parent.add_child(vis)
	pad_visuals.append(vis)
	var pad_node := parent
	parent = vis
	var lower := add_mesh(parent,pad_part("pad_lower_"+hand) if MESH_GOALIE_PAD else Gear.goalie_pad(side,kit,accent,-1.0,Gear.PAD_BREAK))
	if MESH_GOALIE_PAD: lower.material_override = Kit.goalie_pad(kit,accent)
	if MESH_GOALIE_PAD:
		# Close the toe window in the pad face (the source model's toe opening):
		# real pads are solid there, so the skate never shows through the pad.
		var cover := add_mesh(parent,Gear.pad_toe_cover())
		cover.name = "ToeCover"
		cover.material_override = Kit.goalie_pad(kit,accent)
	# Thigh rise hinges back along the thigh at the break above the knee.
	var hinge := Node3D.new()
	hinge.position = Vector3(0,Gear.PAD_BREAK,-0.04)
	# The hinge hangs from the unscaled pad node (a rotation inside the scaled
	# PadVisual would shear the rise); it carries the same constant scale.
	pad_node.add_child(hinge)
	var upper := add_mesh(hinge,pad_part("pad_upper_"+hand) if MESH_GOALIE_PAD else Gear.goalie_pad(side,kit,accent,Gear.PAD_BREAK,1.0))
	upper.position = Vector3(0,-Gear.PAD_BREAK,0.04)
	if MESH_GOALIE_PAD: upper.material_override = Kit.goalie_pad(kit,accent)
	thigh_rises.append(hinge)
	# Knee cradle, calf wrap and straps round the back of the leg.
	var rear := add_mesh(pad_node,Gear.pad_rear(Gear.PAD_WIDTH*0.5*PAD_VIS_SCALE.x,PAD_VIS_Z-0.04*PAD_VIS_SCALE.z,PAD_STANDOFF))
	rear.name = "PadRear"
	pad_rears.append(rear)

static func pad_part(part: String) -> Mesh:
	if pad_parts.is_empty():
		var scene: Node = PadMeshes.instantiate()
		for name_ in ["pad_lower_L", "pad_lower_R", "pad_upper_L", "pad_upper_R"]:
			pad_parts[name_] = (scene.find_child(name_, true, false) as MeshInstance3D).mesh
		scene.free()
	return pad_parts[part]

## Collision box over the part of the pad that faces the shooter: the whole
## pad when standing, the shin-to-knee section once the thigh rise folds back.
## Stretches a unit-length limb shell between two joints, facing forward.
func fit_limb(shell: MeshInstance3D, top: Vector3, bottom: Vector3, girth: float) -> void:
	var axis:=top-bottom
	var up:=axis.normalized()
	var forward:=(Vector3.BACK-up*up.dot(Vector3.BACK)).normalized()
	shell.transform=Transform3D(Basis(up.cross(forward)*girth,up*axis.length(),forward*girth),top)

## Save collider of one pad (pad space). The pads are rigid (owner
## 2026-11-12): the thigh rise is part of the pad in every pose, so the box
## keeps its full length in the butterfly too - it used to stop at the knee
## break there, leaving the rises (which meet at the five-hole) hollow and a
## 0.6 m gap between the pad boxes that low shots went straight through.
## In the butterfly it reaches up the rise as the drawn pad does (0.38 m).
const PAD_BOX_TOP_BFLY := 0.38
func pad_box() -> Array:
	var top:float=lerpf(Gear.PAD_LENGTH*0.5,PAD_BOX_TOP_BFLY,butterfly_posed)
	var length:float=Gear.PAD_LENGTH
	return [Transform3D(Basis(),Vector3(0,top-length*0.5,0)),Vector3(pad_size.x,length,pad_size.z)]

func build_blade() -> MeshInstance3D:
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var length_:float=stick_blade_length
	var height_:float=0.080 if goalie else 0.050
	var thickness:float=0.016 if goalie else 0.009
	for i in range(16):
		var a:=float(i)/16
		var b:=float(i+1)/16
		var p0:=blade_section(a,length_,height_,thickness)
		var p1:=blade_section(b,length_,height_,thickness)
		for side in range(4):
			var next_:=posmod(side+1,4)
			var normal:Vector3=(p1[side]-p0[side]).cross(p0[next_]-p0[side]).normalized()
			for v in [p0[side],p1[side],p1[next_],p0[side],p1[next_],p0[next_]]:
				mesh.surface_set_normal(normal)
				mesh.surface_add_vertex(v)
	for t in [0.0,1.0]:
		var points:=blade_section(t,length_,height_,thickness)
		for j in [0,1,2,0,2,3]:
			mesh.surface_set_normal(Vector3.RIGHT if t>0 else Vector3.LEFT)
			mesh.surface_add_vertex(points[j])
	mesh.surface_end()
	var instance:=MeshInstance3D.new()
	instance.mesh=mesh
	instance.material_override=material(Color("#18212a"),0.7)
	return instance

func blade_section(t: float, length_: float, height_: float, thickness: float) -> Array[Vector3]:
	var x:float=(t-0.5)*length_
	var curve:float=-t*t*0.023
	var toe:float=smoothstep(0.82,1,t)*0.012
	var top:float=height_*(1.0-smoothstep(0.91,1,t)*0.22)
	return [Vector3(x,toe-height_*0.5,curve-thickness*0.5),Vector3(x,top-height_*0.5,curve-thickness*0.5),Vector3(x,top-height_*0.5,curve+thickness*0.5),Vector3(x,toe-height_*0.5,curve+thickness*0.5)]

func build_helmet() -> void:
	if goalie:
		if MESH_GOALIE_MASK:
			if goalie_mask_parts.is_empty():
				var scene: Node = GoalieMaskMeshes.instantiate()
				for part in ["mask_shell", "mask_cage"]:
					goalie_mask_parts[part] = (scene.find_child(part, true, false) as MeshInstance3D).mesh
				scene.free()
			for part in ["mask_shell", "mask_cage"]:
				var instance := add_mesh(helmet, goalie_mask_parts[part])
				instance.position = Vector3(0, -0.035, 0.01)
				if part == "mask_shell": instance.material_override = Kit.goalie_mask(kit,accent)
			# Throat guard ("dangler") hung from the chin on two cords: covers the
			# throat under the mask, which otherwise shows as a dark gap.
			var dangler := add_mesh(helmet, Gear.goalie_dangler())
			dangler.name = "Dangler"
			dangler.material_override = Kit.helmet_shell(kit)
			var cords := add_mesh(helmet, Gear.goalie_dangler_cords())
			cords.name = "DanglerCords"
			return
		var mask := add_mesh(helmet,Gear.goalie_mask(kit,accent))
		mask.position = Vector3(0,-0.035,0.01)
		return
	# Sculpted shell (raised crown, vents, ear pieces, occipital lock) with the
	# same glossy material as before, fittings and a curved visor.
	var mesh_helmet := MESH_HELMET
	var shell := add_mesh(helmet,helmet_part("helmet_shell") if mesh_helmet else Gear.skater_helmet())
	# Painted shell with a clearcoat; plastic/webbing fittings; clear visor.
	shell.material_override = Kit.helmet_shell(Color("#132434"))
	shell.name = "Shell"
	var fittings := add_mesh(helmet,helmet_part("helmet_fittings") if mesh_helmet else Gear.helmet_fittings())
	fittings.material_override = Kit.plastic(Color("#0b1621"),0.6)
	fittings.name = "Fittings"
	var visor := add_mesh(helmet,helmet_part("helmet_visor") if mesh_helmet else Gear.visor())
	visor.material_override = Kit.visor()
	visor.name = "Visor"
	if mesh_helmet:
		for part: Node3D in [shell,fittings,visor]:
			part.position = HELMET_MESH_OFFSET
			part.scale = HELMET_MESH_SCALE

## Torso of the sweater in rest (shirt) space: half-width and front/back
## half-depths by height. Shoulder pads under the sweater give the wide,
## squared shoulder line; the hem hangs and flares over the pants.
const JERSEY_HEM := 0.865
const JERSEY_COLUMNS := 56
const JERSEY_WIDTH := [[0.86,0.258],[0.95,0.240],[1.02,0.224],[1.10,0.221],[1.20,0.230],[1.28,0.246],[1.36,0.266],[1.42,0.282],[1.46,0.276],[1.49,0.250],[1.51,0.200],[1.53,0.128],[1.555,0.072]]
const JERSEY_FRONT := [[0.86,0.180],[0.97,0.160],[1.08,0.154],[1.20,0.164],[1.30,0.176],[1.38,0.166],[1.45,0.140],[1.50,0.104],[1.555,0.064]]
const JERSEY_BACK := [[0.86,0.180],[0.97,0.156],[1.08,0.150],[1.22,0.160],[1.34,0.172],[1.42,0.166],[1.48,0.140],[1.52,0.094],[1.555,0.062]]
var jersey: MeshInstance3D
## Skaters wear the Blender-made sweater (body + sleeves) and breezers.
var mesh_kit := false
var kit_sleeves: MeshInstance3D
var kit_pants: MeshInstance3D

## Rest-space point of the sweater surface at angle a (0 = +X, PI/2 = front)
## and height y, with static cloth folds.
func jersey_point(a: float, y: float, scale_: float = 1.0) -> Vector3:
	var Prof = Gear.GearProfiles
	var w: float = Prof.curve(JERSEY_WIDTH,y)*scale_
	var front: float = Prof.curve(JERSEY_FRONT,y)*scale_
	var back: float = Prof.curve(JERSEY_BACK,y)*scale_
	if goalie:
		# Chest protector: wide square shoulders, no pinched waist.
		w *= 1.08+0.07*smoothstep(1.24,1.40,y)+0.035*(1.0-smoothstep(1.0,1.2,y))
		front *= 1.12
		back *= 1.10
		# The sweater hangs outside the wide goalie pants: the lower third
		# belts out over the hips and seat so the pants never poke through.
		var over_pants := 1.0-smoothstep(1.0,1.22,y)
		w *= 1.0+0.13*over_pants
		front *= 1.0+0.10*over_pants
		back *= 1.0+0.24*over_pants
	# Rounder at the waist, squarer across the shoulder pads.
	var square := 1.0+0.10*smoothstep(1.18,1.42,y)*pow(sin(2.0*a),2)
	var c := cos(a)
	var s := sin(a)
	var x := c*square*w
	var z := s*square*(front if s>0 else back)
	var radial := Vector2(x,z).normalized()
	var fold := 0.0
	# Hem: loose vertical folds that open up toward the bottom edge.
	var hem := smoothstep(1.06,JERSEY_HEM,y)
	fold += hem*(0.0075*sin(7.0*a+0.6)+0.0045*sin(13.0*a+2.1)+0.003*sin(19.0*a+0.3))
	# Under the arms: horizontal creases where the sweater bunches at the sides.
	var side_ := smoothstep(0.70,0.95,absf(c))
	fold -= side_*smoothstep(1.16,1.24,y)*smoothstep(1.40,1.32,y)*0.0055*(0.5+0.5*sin((y-1.16)*95.0+a*2.0))
	# Diagonal pull folds across the back from the shoulder pads.
	if s < 0:
		fold -= 0.004*smoothstep(0.2,0.8,-s)*smoothstep(1.15,1.25,y)*smoothstep(1.42,1.32,y)*(0.5+0.5*sin((y*38.0+absf(c)*14.0)))
	return Vector3(x+radial.x*fold,y,z+radial.y*fold-0.02)

## Top edge of the sweater: a V-neck at the front, a round collar elsewhere.
func jersey_neck(a: float) -> float:
	var front := maxf(0.0,sin(a))
	return 1.56-0.095*pow(front,10.0)-0.014*front

## Skin weights for a rest-space point: the hem follows the hips, the body
## the spine chain up to the chest, the shoulder pads partly the upper arms.
func jersey_weights(p: Vector3) -> Array:
	var root_w := 0.45*smoothstep(1.10,0.90,p.y)
	var chain := [[1.0,"spine05"],[1.10,"spine04"],[1.18,"spine03"],[1.26,"spine02"],[1.34,"spine01"]]
	var lower: String = chain[0][1]
	var upper: String = chain[0][1]
	var t := 0.0
	if p.y >= chain[-1][0]:
		lower = chain[-1][1]
		upper = lower
	elif p.y > chain[0][0]:
		for k in range(chain.size()-1):
			if p.y <= chain[k+1][0]:
				lower = chain[k][1]
				upper = chain[k+1][1]
				t = (p.y-chain[k][0])/(chain[k+1][0]-chain[k][0])
				break
	var arm_w := 0.35*smoothstep(0.17,0.28,absf(p.x))*smoothstep(1.37,1.45,p.y)
	var rest_w := 1.0-root_w-arm_w
	var out := {"root":root_w}
	out[lower] = out.get(lower,0.0)+rest_w*(1.0-t)
	out[upper] = out.get(upper,0.0)+rest_w*t
	if arm_w > 0.0: out["upperarm01.L" if p.x>0 else "upperarm01.R"] = arm_w
	return [out.keys(),out.values()]

func build_jersey() -> void:
	var sections := [Vector3(0.24,0.98,0.16),Vector3(0.22,1.10,0.155),Vector3(0.25,1.31,0.17),Vector3(0.27,1.44,0.14),Vector3(0.11,1.50,0.09)]
	if goalie:
		# Oversized sweater over a chest protector with shoulder floaters.
		sections = [Vector3(0.255,0.95,0.17),Vector3(0.25,1.10,0.185),Vector3(0.28,1.30,0.20),Vector3(0.30,1.44,0.17),Vector3(0.13,1.53,0.10)]
	jersey_sections = sections
	if mesh_kit:
		build_mesh_jersey()
		return
	# One continuous sweater: rolled hem inside, hem, body, shoulders, V-neck
	# and a rolled collar, as rings of JERSEY_COLUMNS points.
	var b = Gear.MeshBuilder.new()
	var rings := []
	var ring_colors := []
	var ring_uvs := []
	var levels := []  # [y or -1 for neck rows, v along the neck rise, scale, dy, uv_y]
	var hem := JERSEY_HEM+(GOALIE_HEM_RISE if goalie else 0.0)
	levels.append([hem+0.03,0.0,0.965,0.0,0.97])
	levels.append([hem-0.004,0.0,1.004,0.0,0.975])
	var body_rows := 24
	for k in range(body_rows+1):
		var y := lerpf(hem,1.40,float(k)/body_rows)
		levels.append([y,0.0,1.0,0.0,0.98+(y-hem)])
	for k in range(1,7):
		levels.append([-1.0,float(k)/6.0,1.0,0.0,0.0])
	levels.append([-1.0,1.0,1.06,0.006,1.02])
	levels.append([-1.0,1.0,1.08,-0.008,1.02])
	levels.append([-1.0,1.0,0.97,-0.018,1.02])
	for level: Array in levels:
		var ring := PackedVector3Array()
		var uv_ring := PackedVector2Array()
		var cols := PackedColorArray()
		for j in range(JERSEY_COLUMNS):
			var a := TAU*j/JERSEY_COLUMNS
			var y: float = level[0]
			if y < 0.0: y = lerpf(1.40,jersey_neck(a),level[1])
			var p := jersey_point(a,y)
			var centre := Vector3(0,p.y,-0.02)
			p = centre+(p-centre)*float(level[2])+Vector3(0,level[3],0)
			ring.append(p)
			# Symmetric u so the referee's vertical stripes have no seam.
			var u := absf(wrapf(a-PI*0.5,-PI,PI))/PI
			uv_ring.append(Vector2(0.075 if level[4]>=1.02 and referee else u,(0.98+(y-hem)) if level[0] < 0.0 and level[4]==0.0 else level[4]))
			cols.append(Color.WHITE)
		rings.append(ring)
		ring_uvs.append(uv_ring)
		ring_colors.append(cols)
	b.add_loft(rings,ring_colors,false,false,ring_uvs)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var skin := Skin.new()
	var bind_names: Array[String] = ["root","spine05","spine04","spine03","spine02","spine01","upperarm01.L","upperarm01.R"]
	for bone_name in bind_names:
		skin.add_named_bind(bone_name,(rest[bone_name] as Transform3D).affine_inverse())
	for v: Vector3 in b.vertices:
		var bw := jersey_weights(v)
		for k in range(4):
			if k < bw[0].size():
				bones.append(bind_names.find(bw[0][k]))
				weights.append(bw[1][k])
			else:
				bones.append(0)
				weights.append(0.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.vertices
	arrays[Mesh.ARRAY_NORMAL] = b.normals
	arrays[Mesh.ARRAY_TEX_UV] = b.uvs
	# UV2 for the kit shader's layout: u = angle round the body (0.75 = centre
	# back, unmirrored so numbers read correctly), v = rest height in metres.
	var uv2 := PackedVector2Array()
	for v: Vector3 in b.vertices:
		uv2.append(Vector2(fposmod(atan2(v.z+0.02,v.x),TAU)/TAU,v.y))
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = b.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var instance := MeshInstance3D.new()
	instance.name = "Jersey"
	instance.mesh = mesh
	instance.skin = skin
	instance.skeleton = NodePath("..")
	jersey = instance
	# Knit polyester sweater: sewn hem/sleeve stripes, collar and twill
	# number/nameplate drawn in the fabric (scripts/kit_materials.gd).
	apply_jersey_material()
	# Skinned to the rig's skeleton: bends and twists with the posed torso.
	skeleton.add_child(instance)

## Jersey material for the current number and nameplate (shared per colourway,
## number and name; the generated textures are shared by everyone).
func apply_jersey_material() -> void:
	if not is_instance_valid(jersey): return
	if mesh_kit:
		jersey.material_override = Kit.jersey(kit,accent,number,nameplate_text,false,KIT_HEM,KIT_COLLAR)
		return
	var hem := JERSEY_HEM+(GOALIE_HEM_RISE if goalie else 0.0)
	jersey.material_override = Kit.jersey(kit,accent,number,nameplate_text,referee,hem,0.0,GOALIE_YOKE if goalie else 0.0)

## Height where the goalie sweater's accent shoulder yoke starts (at the sides).
const GOALIE_YOKE := 1.415
## Fraction of the goalie sleeve (from the armhole) the yoke covers.
const GOALIE_SLEEVE_YOKE := 0.10

## Rest height of the sweater's hem.
func jersey_hem_height() -> float:
	if mesh_kit: return KIT_HEM
	return JERSEY_HEM+(GOALIE_HEM_RISE if goalie else 0.0)

var mesh_head := false
## The base body's shader material (assets/uniform.gdshader).
var body_material: ShaderMaterial
## Skin-tone multipliers over the scanned face texture (light to deep).
const FACE_TONES := [Color(1.0,0.97,0.95),Color(0.97,0.88,0.80),Color(0.90,0.76,0.64),Color(0.76,0.60,0.48),Color(0.58,0.44,0.34),Color(0.42,0.31,0.24)]
static var _face_mats := {}
const HAIR_COLORS := [Color(0.05,0.04,0.03),Color(0.16,0.10,0.06),Color(0.30,0.20,0.10),Color(0.40,0.31,0.17),Color(0.42,0.40,0.38),Color(0.03,0.03,0.03)]
const FACE_SHADER := preload("res://assets/skater_face.gdshader")
## Which face this skater wears; defaults to a stable pick from the jersey number.
var face_variant := -1
var head_nodes: Array[MeshInstance3D] = []

## Shared head surfaces: [mesh, skin] for "Head" and "Eyes".
static func head_parts() -> Dictionary:
	if _head_cache.is_empty():
		var scene: Node = HeadMeshes.instantiate()
		for n in ["Head","Eyes"]:
			var src := scene.find_child(n,true,false) as MeshInstance3D
			var mesh: Mesh = src.mesh
			if n == "Head": mesh = head_with_hair_mask(src.mesh,src.skin)
			_head_cache[n] = [mesh,src.skin]
		scene.free()
	return _head_cache

## Hair mask for a rest-pose point of the scanned head: x = hair amount
## (crown, back and sides of the skull, never the ears or face), y = how far
## that hair sits under the helmet (drawn as a near-black liner so the shell's
## vents never show scalp or bright hair).
static func hair_mask_at(p: Vector3) -> Vector2:
	# Hairline: high on the forehead, dropping behind the temples to the nape.
	var line := 1.728+0.030*smoothstep(0.075,0.14,p.z)
	var hair := smoothstep(line,line+0.012,p.y)
	hair = maxf(hair,smoothstep(0.050,0.030,p.z)*smoothstep(1.622,1.648,p.y))
	hair = maxf(hair,smoothstep(1.675,1.70,p.y)*smoothstep(0.085,0.065,p.z))
	# Ears stand proud of the skull below the temples.
	var ear := smoothstep(0.074,0.079,absf(p.x))*smoothstep(1.718,1.708,p.y)*smoothstep(-0.02,0.0,p.z)
	hair *= 1.0-ear
	var liner := smoothstep(1.640,1.675,p.y)
	return Vector2(hair,liner)

## Copy of the head surface whose vertex colour red channel marks where hair
## grows (crown, back and sides of the skull) in the head's rest pose.
static func head_with_hair_mask(src: Mesh, skin: Skin = null) -> ArrayMesh:
	var arrays := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	for i in range(verts.size()):
		var p := verts[i]
		var hm := hair_mask_at(p)
		# Blue: skin high on the forehead/crown that only shows through vents.
		# Alpha: 0 on the ears (goalie masks hide them, see skater_face.gdshader).
		var ear := smoothstep(0.072,0.076,absf(p.x))*smoothstep(1.725,1.715,p.y)*smoothstep(1.595,1.605,p.y)
		cols[i] = Color(hm.x,hm.y,smoothstep(1.708,1.720,p.y),1.0-ear)
	arrays[Mesh.ARRAY_COLOR] = cols
	# Rigid head: the scan's neck stump was weighted to the neck bones, which
	# the rig never poses, so the nape stretched back to the rest neck whenever
	# the head moved. Everything follows the head bone instead and the stump
	# tucks into the neck guard.
	var head_bind := -1
	if skin != null:
		for b in range(skin.get_bind_count()):
			if skin.get_bind_name(b) == "head": head_bind = b
	var flags := 0
	if head_bind >= 0 and arrays[Mesh.ARRAY_BONES] != null:
		var per := (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size()/maxi(1,verts.size())
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(verts.size()*per)
		weights.resize(verts.size()*per)
		for i in range(verts.size()):
			bones[i*per] = head_bind
			weights[i*per] = 1.0
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		if per == 8: flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	out.surface_set_material(0,src.surface_get_material(0))
	return out

## Face shapes: one scanned head, reshaped per player so the faces on the
## ice differ in build, not just skin tone and hair. Smooth, small offsets
## to the lower and mid face only (rest-pose metres: chin ~1.58-1.61,
## mouth ~1.62, nose tip ~1.65, eyes ~1.67-1.70, brow ~1.715): the skull
## above the brow is untouched, so helmets, visors and masks fit as before.
## Each row: [jaw width, chin drop, chin forward, nose forward, brow forward,
## cheekbone width, lower-face length] (fractions or metres as named below).
const FACE_SHAPES := [
	[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.08, 0.004, 0.004, -0.002, 0.003, 0.03, 0.02],
	[-0.06, 0.006, 0.002, 0.005, 0.0, -0.03, 0.035],
	[0.05, -0.003, -0.002, 0.003, 0.004, 0.05, -0.02],
	[-0.04, 0.0, 0.005, -0.003, 0.002, 0.0, 0.015],
	[0.10, 0.002, -0.003, 0.004, 0.005, 0.04, -0.01],
]
static var _shape_cache := {}
## Strength of the shape table (tuned on capture_head.gd sheets: at 1.0
## the faces read as the same man).
const FACE_SHAPE_GAIN := 1.5
static func face_shape_offset(p: Vector3, k0: Array) -> Vector3:
	var k := k0.map(func(v): return float(v)*FACE_SHAPE_GAIN)
	var q := p
	var front := smoothstep(0.02,0.09,p.z)
	var not_ear := 1.0-smoothstep(0.070,0.078,absf(p.x))*smoothstep(1.60,1.62,p.y)*smoothstep(1.73,1.71,p.y)
	# Lower-face length about the eye line.
	if p.y < 1.69: q.y = 1.69-(1.69-p.y)*(1.0+float(k[6])*smoothstep(0.0,0.06,p.z+0.02))
	# Jaw width (below the nose, front and sides).
	q.x *= 1.0+float(k[0])*smoothstep(1.66,1.60,p.y)*front*not_ear
	# Chin: drop and forward.
	var chin := smoothstep(1.625,1.585,p.y)*smoothstep(0.09,0.135,p.z)
	q.y -= float(k[1])*chin
	q.z += float(k[2])*chin
	# Nose: the bridge and tip come forward.
	q.z += float(k[3])*smoothstep(0.025,0.0,absf(p.x))*smoothstep(1.625,1.645,p.y)*smoothstep(1.70,1.68,p.y)*smoothstep(0.145,0.168,p.z)
	# Brow ridge.
	q.z += float(k[4])*smoothstep(1.695,1.71,p.y)*smoothstep(1.735,1.72,p.y)*smoothstep(0.11,0.14,p.z)
	# Cheekbones.
	q.x *= 1.0+float(k[5])*smoothstep(1.635,1.655,p.y)*smoothstep(1.69,1.675,p.y)*smoothstep(0.035,0.055,absf(p.x))*front*not_ear
	return q

## Head and eyes meshes reshaped to FACE_SHAPES[shape] (cached per shape).
static func head_shape_parts(shape: int) -> Dictionary:
	shape = posmod(shape,FACE_SHAPES.size())
	if shape == 0: return head_parts()
	if not _shape_cache.has(shape):
		var parts := head_parts()
		var out := {}
		for n in ["Head","Eyes"]:
			var src: ArrayMesh = parts[n][0]
			var mesh := ArrayMesh.new()
			for sfc in range(src.get_surface_count()):
				var arrays := src.surface_get_arrays(sfc)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for i in range(verts.size()): verts[i] = face_shape_offset(verts[i],FACE_SHAPES[shape])
				arrays[Mesh.ARRAY_VERTEX] = verts
				var flags := 0
				if arrays[Mesh.ARRAY_BONES] != null and (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() == verts.size()*8: flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
				mesh.surface_set_material(sfc,src.surface_get_material(sfc))
			out[n] = [mesh,parts[n][1]]
		_shape_cache[shape] = out
	return _shape_cache[shape]

## Face shape for this player: from the number, independent of skin tone.
var face_shape := -1
func face_shape_index() -> int:
	if face_shape >= 0: return face_shape
	return posmod(number.hash()*13+int(number)*5+3,FACE_SHAPES.size())

func build_mesh_head() -> void:
	var parts := head_parts()
	var shaped := head_shape_parts(face_shape_index())
	for n in ["Head","Eyes"]:
		var inst := skinned_garment("Mesh"+n,shaped[n])
		if n == "Eyes":
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.12
			m.metallic_specular = 0.8
			inst.material_override = m
		else:
			var v := face_variant if face_variant >= 0 else (number.hash()*7 + int(number)) % FACE_TONES.size()
			v = posmod(v,FACE_TONES.size())
			var fk := v+(100 if goalie else 0)
			if not _face_mats.has(fk):
				var src := (parts[n][0] as Mesh).surface_get_material(0) as StandardMaterial3D
				var m := ShaderMaterial.new()
				m.shader = FACE_SHADER
				m.set_shader_parameter("albedo_tex",src.albedo_texture)
				m.set_shader_parameter("hair_color",HAIR_COLORS[[3,2,1,0,5,0][v]])
				m.set_shader_parameter("tone",(FACE_TONES[v] as Color)*Color(0.97,0.94,0.92))
				m.set_shader_parameter("hide_ears",goalie)
				_face_mats[fk] = m
			inst.material_override = _face_mats[fk]
		head_nodes.append(inst)

## Skinned instance of a cached garment surface, bound to the rig skeleton.
func skinned_garment(name_: String, entry: Array) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name_
	instance.mesh = entry[0]
	instance.skin = entry[1]
	instance.skeleton = NodePath("..")
	skeleton.add_child(instance)
	return instance

## One sock per leg as a skinned mesh in the skeleton's rest pose: from
## Gear.SOCK_THIGH_LEN up the thigh (under the breezer hem) over the knee
## and down the shin to SOCK_CUFF above the ankle (inside the skate cuff),
## with the shin-guard radius profile (Gear.sock_radius: knee cap, flat shin
## plate, calf) and the thigh swell (SOCK_THIGH_CAP). Weighted to the thigh
## bone above the knee and the shin bone below, blended over SOCK_BLEND, so
## the skeleton bends it as one surface. UV: x round the leg (0..1 from the
## outside, front at 0.25), y = position down the shin as a fraction of its
## length (the shader's stripe coordinate; negative up the thigh); UV2.y = 1
## tells kit_gear.gdshader to take the rib and stripe coordinates from UV
## (the skinned position moves with the pose). Built once per leg side.
const SOCK_CUFF := 0.09        # m above the ankle where the sock ends in the cuff
const SOCK_BLEND := Vector2(-0.08,0.08)   # m below / above the knee: shin -> thigh weight (wide, so a bend stretches the front over several rings)
const SOCK_THIGH_RINGS := 8
static var _sock_cache := {}
func build_skinned_sock(sfx: String, kit_color: Color) -> Array:
	var key := sfx+kit_color.to_html()
	if _sock_cache.has(key): return _sock_cache[key]
	var t_hip: Transform3D = rest["upperleg01"+sfx]
	var t_knee: Transform3D = rest["lowerleg01"+sfx]
	var hip := t_hip.origin
	var knee := t_knee.origin
	var ankle: Vector3 = (rest["foot"+sfx] as Transform3D).origin
	var up_t := (hip-knee).normalized()
	var down_s := (ankle-knee).normalized()
	var shin_len := knee.distance_to(ankle)-SOCK_CUFF
	var rings := []   # [center, up axis, h (m above knee, - below), t (shin 0..1 or -1), thigh height]
	for k in range(SOCK_THIGH_RINGS,0,-1):
		var h := Gear.SOCK_THIGH_LEN*float(k)/SOCK_THIGH_RINGS
		rings.append([knee+up_t*h,up_t,h,-1.0])
	for k in range(Gear.SOCK_RINGS):
		var t := float(k)/(Gear.SOCK_RINGS-1)
		rings.append([knee+down_s*t*shin_len,-down_s,-t*shin_len,t])
	var st := SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Gear.SOCK_SIDES
	for ring in rings:
		var c: Vector3 = ring[0]
		var up: Vector3 = ring[1]
		var h: float = ring[2]
		var t: float = ring[3]
		var fwd := (Vector3.BACK-up*up.dot(Vector3.BACK)).normalized()
		var x_dir := up.cross(fwd)
		var w := smoothstep(SOCK_BLEND.x,SOCK_BLEND.y,h)
		for j in range(n+1):
			var a := TAU*float(j%n)/n
			var r: float
			if t >= 0.0:
				r = Gear.sock_radius(t,a)
			else:
				var front := maxf(sin(a),0.0)
				r = lerpf(0.077,0.086,h/Gear.SOCK_THIGH_LEN)+Gear.SOCK_THIGH_CAP*front*front*exp(-pow(h/0.07,2.0))
			st.set_uv(Vector2(float(j)/n,t if t >= 0.0 else -h/shin_len))
			st.set_uv2(Vector2(0.0,1.0))
			st.set_color(kit_color)
			st.set_bones(PackedInt32Array([0,1,0,0]))
			st.set_weights(PackedFloat32Array([w,1.0-w,0.0,0.0]))
			st.add_vertex(c+(x_dir*cos(a)+fwd*sin(a))*r)
	for k in range(rings.size()-1):
		for j in range(n):
			var a0 := k*(n+1)+j
			var b0 := a0+n+1
			st.add_index(a0); st.add_index(a0+1); st.add_index(b0)
			st.add_index(a0+1); st.add_index(b0+1); st.add_index(b0)
	st.generate_normals()
	var mesh := st.commit()
	var skin := Skin.new()
	skin.add_named_bind("upperleg01"+sfx,t_hip.affine_inverse())
	skin.add_named_bind("lowerleg01"+sfx,t_knee.affine_inverse())
	_sock_cache[key] = [mesh,skin]
	return [mesh,skin]

## Posed (rig-space) point where the sock ends in the skate cuff: the bottom
## ring's centre, carried by the shin bone (it has full shin weight).
func sock_end_rig(i: int) -> Vector3:
	var sfx := ".L" if i == 0 else ".R"
	var t_knee: Transform3D = rest["lowerleg01"+sfx]
	var knee := t_knee.origin
	var ankle: Vector3 = (rest["foot"+sfx] as Transform3D).origin
	var end_rest := knee+(ankle-knee).normalized()*(knee.distance_to(ankle)-SOCK_CUFF)
	var bone := skeleton.find_bone("lowerleg01"+sfx)
	var posed := skeleton.get_bone_global_pose(bone)*t_knee.affine_inverse()*end_rest
	return rig.to_local(skeleton.to_global(posed))

func build_mesh_jersey() -> void:
	var parts: Dictionary = kit_garments()
	jersey = skinned_garment("Jersey",parts["body"])
	apply_jersey_material()
	kit_sleeves = skinned_garment("JerseySleeves",parts["sleeves"])
	kit_sleeves.material_override = Kit.sleeve(kit,accent,false)

func build_mesh_kit_lower() -> void:
	var parts: Dictionary = kit_garments()
	kit_pants = skinned_garment("Pants",parts["pants"])
	kit_pants.material_override = Kit.breezers_striped(Color(0.92,0.94,0.96))
	pant_legs.append(kit_pants)

## Imported garments, built once and shared by every skater: the sweater is
## split into the body (UV mirrored round the body, UV2 = angle / rest height
## for the number, nameplate and hem stripes) and the sleeves (u round the
## arm, v shoulder -> wrist for elbow stripes and cuffs). Each entry is
## [ArrayMesh, Skin] with the skin's named binds from the glTF.
func kit_garments() -> Dictionary:
	if not _kit_cache.is_empty(): return _kit_cache
	var scene: Node = KitMeshes.instantiate()
	var jersey_src: MeshInstance3D = scene.find_child("Jersey",true,false)
	var pants_src: MeshInstance3D = scene.find_child("Pants",true,false)
	var arm := {}
	for sfx in [".L",".R"]:
		arm[sfx] = [(rest["upperarm01"+sfx] as Transform3D).origin,(rest["lowerarm01"+sfx] as Transform3D).origin,(rest["wrist"+sfx] as Transform3D).origin]
	var arrays: Array = jersey_src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size()/maxi(1,verts.size())
	var skin: Skin = jersey_src.skin
	var arm_bind := PackedByteArray()
	for b in range(skin.get_bind_count()):
		var n := skin.get_bind_name(b)
		arm_bind.append(1 if n.begins_with("upperarm") or n.begins_with("lowerarm") or n.begins_with("wrist") or n.begins_with("elbow") else 0)
	var arm_w := PackedFloat32Array()
	arm_w.resize(verts.size())
	for i in range(verts.size()):
		var w := 0.0
		for k in range(per):
			if arm_bind[bones[i*per+k]] == 1: w += weights[i*per+k]
		arm_w[i] = w
	var body_tris := PackedInt32Array()
	var sleeve_tris := PackedInt32Array()
	for t in range(0,index.size(),3):
		var w := arm_w[index[t]]+arm_w[index[t+1]]+arm_w[index[t+2]]
		# Sleeve: arm-weighted and close round the arm (armpit/back panels
		# that the arms also pull stay on the body, without elbow stripes).
		var c := (verts[index[t]]+verts[index[t+1]]+verts[index[t+2]])/3.0
		var chain: Array = arm[".L" if c.x > 0.0 else ".R"]
		var near := minf(c.distance_to(Geometry3D.get_closest_point_to_segment(c,chain[0],chain[1])),c.distance_to(Geometry3D.get_closest_point_to_segment(c,chain[1],chain[2])))
		(sleeve_tris if w > 1.5 and near < 0.12 else body_tris).append_array([index[t],index[t+1],index[t+2]])
	var body_uv := func(p: Vector3) -> Array:
		var a := atan2(p.z+0.02,p.x)
		return [Vector2(absf(wrapf(a-PI*0.5,-PI,PI))/PI,0.98+(p.y-KIT_HEM)),Vector2(fposmod(a,TAU)/TAU,p.y)]
	var sleeve_uv := func(p: Vector3) -> Array:
		var chain: Array = arm[".L" if p.x > 0.0 else ".R"]
		var l1: float = (chain[1]-chain[0]).length()
		var l2: float = (chain[2]-chain[1]).length()
		var best := INF
		var arc := 0.0
		var axis := Vector3.DOWN
		for seg in range(2):
			var a0: Vector3 = chain[seg]
			var a1: Vector3 = chain[seg+1]
			var d := a1-a0
			var t := clampf((p-a0).dot(d)/d.length_squared(),-0.5 if seg == 0 else 0.0,1.0 if seg == 0 else 1.2)
			var dist := p.distance_to(a0+d*t)
			if dist < best:
				best = dist
				arc = (t*l1) if seg == 0 else (l1+t*l2)
				axis = d.normalized()
		var r := p-(chain[0] as Vector3)
		r -= axis*r.dot(axis)
		var front := (Vector3.BACK-axis*axis.dot(Vector3.BACK)).normalized()
		var ang := atan2(r.dot(axis.cross(front)),r.dot(front))
		return [Vector2(absf(ang)/PI,clampf(arc/(l1+l2),0.0,1.0)),Vector2(0.0,p.y)]
	_kit_cache["body"] = [garment_surface(arrays,body_tris,per,body_uv,Color.WHITE,true),skin]
	_kit_cache["sleeves"] = [garment_surface(arrays,sleeve_tris,per,sleeve_uv,Color.WHITE),skin]
	var pants_arrays: Array = pants_src.mesh.surface_get_arrays(0)
	var pants_index: PackedInt32Array = pants_arrays[Mesh.ARRAY_INDEX]
	var pants_per: int = (pants_arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size()/maxi(1,(pants_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	_kit_cache["pants"] = [garment_surface(pants_arrays,pants_index,pants_per,func(p: Vector3,_n: Vector3) -> Array: return [Vector2(p.x,p.y),Vector2(breezer_side_out(p),p.y)],BREEZER_SHELL),pants_src.skin]
	scene.free()
	return _kit_cache

## Breezer side-stripe coordinate (UV2.x; the kit shader draws the stripe
## where it passes 0.975): how squarely a rest point faces outward round its
## leg's axis (straight up from the hip joint, then hip -> knee). From the
## position, not the vertex normal: the quilted pad bumps tipped the normals
## and tore the stripe into a jagged band.
func breezer_side_out(p: Vector3) -> float:
	var sfx := ".L" if p.x > 0.0 else ".R"
	var hip: Vector3 = (rest["upperleg01"+sfx] as Transform3D).origin
	var knee: Vector3 = (rest["lowerleg01"+sfx] as Transform3D).origin
	var outward := Vector3.RIGHT*signf(p.x)
	# Leg axis below the hip, vertical above it, blended over the hip so the
	# stripe has no step where they meet.
	var w := smoothstep(hip.y-0.05,hip.y+0.07,p.y)
	var facing := 0.0
	for k in range(2):
		var axis := (hip-knee).normalized() if k == 0 else Vector3.UP
		var c := Geometry3D.get_closest_point_to_segment_uncapped(p,hip,hip+axis)
		var radial := p-c
		radial -= axis*radial.dot(axis)
		var out := (outward-axis*axis.dot(outward)).normalized()
		var f := radial.normalized().dot(out) if radial.length() > 0.001 else 0.0
		facing += f*(1.0-w if k == 0 else w)
	# Stored linear in the angle from the outward line, not as its cosine:
	# a cosine threshold sits where the cosine is flat, so the coarse mesh's
	# per-vertex values blended into a wobbling stripe edge (2026-12-12).
	# 0.975 (the shader's and test_knee_sock's stripe edge) still means
	# acos(0.975) = 12.8 deg, so the stripe keeps its width.
	return clampf(1.0-acos(clampf(facing,-1.0,1.0))*STRIPE_PER_RAD,0.0,1.0)

## Side-out drop per radian from the outward line (0.025 over acos(0.975)).
const STRIPE_PER_RAD := 0.025/0.22408

## One welded, smooth-shaded surface holding the given triangles of an
## imported skinned mesh, with UVs from uv_of(rest point) and tangents.
func garment_surface(arrays: Array, tris: PackedInt32Array, per: int, uv_of: Callable, tint: Color, wrap_u2 := false) -> ArrayMesh:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var remap := {}
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	var out_uv2 := PackedVector2Array()
	var out_b := PackedInt32Array()
	var out_w := PackedFloat32Array()
	var out_i := PackedInt32Array()
	var out_c := PackedColorArray()
	for src in tris:
		if not remap.has(src):
			remap[src] = out_v.size()
			out_v.append(verts[src])
			out_n.append(normals[src])
			var uvs: Array = uv_of.call(verts[src],normals[src]) if uv_of.get_argument_count() >= 2 else uv_of.call(verts[src])
			out_uv.append(uvs[0])
			out_uv2.append(uvs[1])
			out_c.append(tint)
			for k in range(4):
				out_b.append(bones[src*per+k] if k < per else 0)
				out_w.append(weights[src*per+k] if k < per else 0.0)
		out_i.append(remap[src])
	if wrap_u2: unwrap_u2_seam(out_v,out_n,out_uv,out_uv2,out_c,out_b,out_w,out_i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = out_n
	out[Mesh.ARRAY_TEX_UV] = out_uv
	out[Mesh.ARRAY_TEX_UV2] = out_uv2
	out[Mesh.ARRAY_COLOR] = out_c
	out[Mesh.ARRAY_BONES] = out_b
	out[Mesh.ARRAY_WEIGHTS] = out_w
	out[Mesh.ARRAY_INDEX] = out_i
	var st := SurfaceTool.new()
	st.create_from_arrays(out)
	st.generate_tangents()
	return st.commit()

## UV2.x is the angle round the body (0..1), so it wraps from 1 to 0 down one
## flank. A triangle across the wrap interpolated through every angle in a
## thin sliver, and the knit, panel and stripes squeezed into it showed as a
## sparkling black/white crack under the arm (2026-11-23 close-ups). Vertices
## on the low side of such a triangle are duplicated at u + 1 (the shader's
## uses of the angle are periodic or far from the wrap).
static func unwrap_u2_seam(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, c: PackedColorArray, b: PackedInt32Array, w: PackedFloat32Array, idx: PackedInt32Array) -> void:
	var twin := {}
	for t in range(0,idx.size(),3):
		var lo := INF
		var hi := -INF
		for k in range(3):
			lo = minf(lo,uv2[idx[t+k]].x)
			hi = maxf(hi,uv2[idx[t+k]].x)
		if hi-lo <= 0.5: continue
		for k in range(3):
			var i := idx[t+k]
			if uv2[i].x >= 0.5: continue
			if not twin.has(i):
				twin[i] = v.size()
				v.append(v[i]); n.append(n[i]); uv.append(uv[i]); c.append(c[i])
				uv2.append(Vector2(uv2[i].x+1.0,uv2[i].y))
				for j in range(4):
					b.append(b[i*4+j]); w.append(w[i*4+j])
			idx[t+k] = twin[i]

func override_pose(name: String, transform_: Transform3D) -> void:
	var bone := skeleton.find_bone(name)
	if bone >= 0:
		skeleton.set_bone_global_pose_override(bone,transform_,1.0,true)

func align_bone(name: String, end_name: String, start: Vector3, end_: Vector3) -> void:
	var original: Transform3D = rest[name]
	var original_end: Transform3D = rest[end_name]
	var old_direction := (original_end.origin-original.origin).normalized()
	var new_direction := (end_-start).normalized()
	var rotation := Basis(Quaternion(old_direction,new_direction))
	override_pose(name,Transform3D(rotation * original.basis,start))

func knee_position(hip: Vector3, ankle: Vector3, pole: Vector3, upper: float, lower: float) -> Vector3:
	var axis := ankle-hip
	var distance_ := clampf(axis.length(),0.1,upper+lower-0.005)
	axis = axis.normalized()
	var along := (upper*upper-lower*lower+distance_*distance_)/(2*distance_)
	var height := sqrt(maxf(0,upper*upper-along*along))
	var perpendicular := (pole-axis*pole.dot(axis)).normalized()
	return hip+axis*along+perpendicular*height

## Picks a goalie save for a shot crossing at x (rig space, + = glove side)
## and height h: butterfly for low shots in front of the pads, a pad
## extension (one leg kicked out along the ice) for low shots wide, glove or
## blocker for higher shots to either side, and a body block in the middle.
static func choose_save(x: float, h: float, slide := 0.0, current := "") -> String:
	if h < 0.45:
		if absf(x) > 0.62:
			var stack := "stack_left" if x > 0 else "stack_right"
			if current == stack or slide*signf(x) > STACK_SLIDE: return stack
		if absf(x) > SPLITS_X: return "splits_left" if x > 0 else "splits_right"
		if absf(x) > 0.62: return "pad_left" if x > 0 else "pad_right"
		return "butterfly"
	if x > 0.18: return "glove"
	if x < -0.18: return "blocker"
	return "glove" if h > 0.95 else "body"

## Drives the save blend: the chosen save ramps in fast (a reaction), the
## others recover more slowly, and a new choice interrupts at any point.
## Each save weight is a critically damped spring (exact step, frame-rate
## independent): a save fires explosively - accelerating, then easing into
## the full pose instead of moving at constant speed and stopping dead - and
## the recovery eases out of the save and back into the stance. SAVE_SNAP
## puts the half-way point where the old 7/s linear ramp had it (0.07 s), so
## save timing in play is unchanged; SAVE_RECOVER matches the old 3/s release
## at its half-way point. No overshoot: no pose is pushed past its target.
func set_save(kind: String, target: Vector2, delta: float) -> void:
	save_kind = kind
	dive_air = move_toward(dive_air,1.0 if kind.begins_with("stack") else 0.0,delta*8.0)
	save_target = save_target.lerp(target,1.0-exp(-18.0*delta))
	for k in SAVE_KINDS:
		var goal := 1.0 if k==kind else 0.0
		var omega := SAVE_SNAP if goal > 0.0 else SAVE_RECOVER
		var x: float = float(save_weights[k])-goal
		var v: float = save_speeds[k]
		var e := exp(-omega*delta)
		var t := (v+omega*x)*delta
		v = (v-omega*t)*e
		x = (x+t)*e
		var w := clampf(goal+x,0.0,1.0)
		save_speeds[k] = v if w == goal+x else 0.0
		save_weights[k] = w

## Goalie gloves are worn on the arm, so every save pose orients them from
## the arm instead of a fixed rotation: the catcher pocket and the blocker
## board face the shooter (their ready-stance facing); the catcher's fingers
## stay upright (wrist cocked) until the glove reaches for a puck - a glove
## save or a glove-side pad stack - and then follow the forearm out, tipped
## up; the blocker turns about its face so the stick shaft stays through the
## fist. Local axes and offsets are measured
## from the ready stance, so the stance itself is unchanged.
const CATCHER_FACE := Vector3(0.312,0.120,0.942)
const BLOCKER_FACE := Vector3(-0.275,0.100,0.956)
const CATCHER_WRIST_COCK := 0.5
const CATCHER_FINGERS_LOCAL := Vector3(-0.1197,0.9928,0.0)
const BLOCKER_SHAFT_LOCAL := Vector3(-0.2433,0.9699,-0.0127)
const CATCHER_OFFSET_LOCAL := Vector3(-0.0140,0.0243,0.0366)
const BLOCKER_OFFSET_LOCAL := Vector3(-0.0673,0.0577,0.0676)

func place_goalie_glove(i: int, elbow: Vector3, wrist: Vector3) -> void:
	var b: Basis
	if i==0:
		var face := CATCHER_FACE.normalized()
		var follow := maxf(float(save_weights.glove),stack_weight() if stack_dir() > 0.0 else 0.0)
		var fingers := Vector3.UP.lerp((wrist-elbow).normalized()+Vector3(0,CATCHER_WRIST_COCK,0),follow)
		b = align_pair(Vector3.BACK,CATCHER_FINGERS_LOCAL,face,fingers)
		goalie_gloves[i].position = wrist+b*CATCHER_OFFSET_LOCAL
	else:
		# The hand never lets go: the shaft through the fist is exact and the
		# board turns as square to the shooter as that allows.
		b = align_pair(BLOCKER_SHAFT_LOCAL,Vector3.BACK,(wrist-stick_heel_at(wrist)).normalized(),BLOCKER_FACE.normalized())
		goalie_gloves[i].position = wrist+b*BLOCKER_OFFSET_LOCAL
	goalie_gloves[i].basis = b

## Rotation taking local_a onto world_a exactly and local_b as close to
## world_b as that allows (a turn about world_a).
static func align_pair(local_a: Vector3, local_b: Vector3, world_a: Vector3, world_b: Vector3) -> Basis:
	return pair_frame(world_a,world_b)*pair_frame(local_a,local_b).transposed()

static func pair_frame(a: Vector3, b: Vector3) -> Basis:
	var e1 := a.normalized()
	var e2 := b-e1*e1.dot(b)
	e2 = e2.normalized() if e2.length_squared() > 1e-8 else e1.cross(Vector3.RIGHT).normalized()
	return Basis(e1,e2,e1.cross(e2))

## Goalie eyes on the puck: as a save engages, the head turns and tips toward
## where the puck crosses (save_target, ~0.75 m in front), weighted by the
## save's own spring so it moves with the save; limited to a natural neck
## range. In the ready stance (no save) the head looks straight ahead.
const LOOK_YAW := 0.85
const LOOK_UP := 0.45
const LOOK_DOWN := 0.55
func goalie_look() -> Basis:
	var engage := 0.0
	for k in SAVE_KINDS:
		engage = maxf(engage,float(save_weights[k]))
	if engage <= 0.0: return Basis.IDENTITY
	var eye := posed_head+Vector3(0,0.05,0.10)
	var d := Vector3(save_target.x,save_target.y,0.75)-eye
	var yaw := clampf(atan2(d.x,d.z),-LOOK_YAW,LOOK_YAW)
	var pitch := clampf(atan2(-d.y,Vector2(d.x,d.z).length()),-LOOK_UP,LOOK_DOWN)
	return Basis(Vector3.UP,yaw*engage)*Basis(Vector3.RIGHT,pitch*engage)

## Splits: the stick lies flat across the ice in front of the five-hole, from
## the blocker hand across to the glove side of the hips, so the paddle seals
## the gap between the legs instead of standing up in front of the chest.
const SPLITS_GRIP_Y := 0.17
func splits_weight() -> float:
	return smoothstep(0.0,1.0,minf(float(save_weights.splits_left)+float(save_weights.splits_right),1.0))

func splits_blade() -> Vector3:
	# Across the five-hole from the blocker hand (which is on the -x side).
	return Vector3(posed_drop.x+0.24,0.042,0.66)

## Pad-stack blend (eased) and its side: +1 toward the glove side (rig +x).
func stack_weight() -> float:
	return smoothstep(0.0,1.0,minf(float(save_weights.stack_left)+float(save_weights.stack_right),1.0))

func stack_dir() -> float:
	return 1.0 if float(save_weights.stack_left) >= float(save_weights.stack_right) else -1.0

## Hand target in a pad stack (rig space, before the roll). On a glove-side
## stack the catcher ends up on top and reaches out over the stacked pads;
## otherwise a hand stays in front of the chest, so the blocker keeps the
## stick down on the ice. hand: +1 catcher, -1 blocker.
func stack_hand(hand: float) -> Vector3:
	if hand > 0.0 and stack_dir() > 0.0: return Vector3(0.62,1.30,0.30)
	# Blocker-side stack: the blocker (now the top hand) reaches up over the
	# stacked pads too, the board facing the shooter and the stick held up
	# along the top of the stack.
	if hand < 0.0 and stack_dir() < 0.0: return Vector3(-0.60,1.28,0.36)
	# Front hands spread along the body: catcher toward the head, blocker
	# toward the feet, so they never meet.
	return Vector3(-stack_dir()*0.28,1.30,0.40) if hand > 0.0 else Vector3(-stack_dir()*0.08,0.95,0.58)

## Wrist target for a reaching save, kept within the arm's reach of its shoulder.
func reach(shoulder: Vector3, target: Vector3) -> Vector3:
	return shoulder+(target-shoulder).limit_length(ARM_REACH)

## Where one skater foot is at this point of the stride. Returns the ankle
## (rig space, before the hip-reach clamp), skate yaw, toe pitch, how much the
## boot follows the shin onto its edge, and push extension. Every curve eases
## in and out, and stance and recovery meet with matching positions, so the
## foot path has no pops at touch-down or toe-off.
func stride_foot(i: int, speed: float) -> Dictionary:
	var side := 1.0 if i==0 else -1.0
	var amount := push_blend*clampf(0.55+speed/14.0,0.55,1.0)
	var cycle := fposmod(phase/TAU+float(i)*0.5,1.0)
	var foot: Vector3
	var ext := 0.0
	var lift := 0.0
	var pitch := 0.0
	var edge := 0.0
	if cycle < STANCE:
		# Glide on the plant foot, then drive it out to the side and back.
		var u := cycle/STANCE
		ext = smoothstep(0.2,1.0,u)
		foot = PLANT.lerp(TOE_OFF,ext)
		foot.z = lerpf(PLANT.z,TOE_OFF.z,0.3*smoothstep(0.0,1.0,u)+0.7*ext)
		# Rolls onto the inside edge as the push starts; at the end of the push
		# the heel peels up and the toe flicks off the ice.
		edge = smoothstep(0.0,0.4,u)
		pitch = 0.42*smoothstep(0.72,1.0,u)
	else:
		# Recovery: toe trails low, the foot swings back in under the hip, the
		# toe comes up and the blade lands flat to glide again.
		var u := (cycle-STANCE)/(1.0-STANCE)
		var back := smoothstep(0.0,0.85,u)
		foot = TOE_OFF.lerp(PLANT,back)
		foot.z = lerpf(TOE_OFF.z,PLANT.z,smoothstep(0.1,1.0,u))
		lift = sin(PI*u)*0.05
		ext = 1.0-smoothstep(0.0,1.0,u)
		edge = 1.0-smoothstep(0.0,0.35,u)
		if u < 0.3: pitch = 0.42+0.13*smoothstep(0.0,0.3,u)
		else: pitch = lerpf(0.55,-0.06,smoothstep(0.3,0.88,u))+0.06*smoothstep(0.88,1.0,u)
	foot.x *= side
	foot.y += lift
	var glide: Vector3 = GLIDE_FEET[i]
	var ankle := glide.lerp(foot,amount)
	pitch *= amount
	# Keep the runner's toe and heel on or above the ice whatever the pitch:
	# a toe-down foot pivots on its toe, so the heel and ankle rise.
	ankle.y = soft_max(ankle.y,ankle_floor(pitch),0.012)
	return {
		"ankle": ankle,
		"ext": ext*amount,
		"lift": lift*amount,
		# Toe turns out as the leg drives.
		"yaw": side*(0.06+0.42*ext)*amount,
		"pitch": pitch,
		"edge": edge*amount,
	}

## One skate's place on the backward C-cut cycle (rig space): the first half
## of its cycle it cuts the C (eased round half an ellipse from under the hip,
## out BACK_C.x and forward, curling in BACK_C.z*2 ahead), the second half it
## slides back under the hip to glide while the other cuts. Never leaves the
## ice by more than a 1.5 cm skim on the way back in.
func back_cut_foot(i: int) -> Dictionary:
	var side := 1.0 if i==0 else -1.0
	var cycle := fposmod(back_phase/TAU+float(i)*0.5,1.0)
	var ankle := BACK_BASE
	var yaw := 0.0
	var edge := 0.0
	var ext := 0.0
	if cycle < 0.5:
		var u := cycle/0.5
		var e := u*u*(3.0-2.0*u)
		var theta := -PI*0.5+PI*e
		ankle = BACK_BASE+Vector3(BACK_C.x*cos(theta),0,BACK_C.z*(1.0+sin(theta)))
		ext = cos(theta)
		edge = sin(PI*u)
		# Heel out (toe in) as the cut starts, straightening as it curls in.
		yaw = -side*BACK_TOE_IN*(1.0-e)
	else:
		var u := (cycle-0.5)/0.5
		var e := u*u*(3.0-2.0*u)
		ankle = BACK_BASE+Vector3(0,0.015*sin(PI*u),2.0*BACK_C.z*(1.0-e))
		yaw = -side*BACK_TOE_IN*e
	ankle.x *= side
	return {"ankle": ankle, "yaw": yaw, "edge": edge, "ext": ext}

## Smooth maximum: like maxf() but with a rounded corner of width k, so a
## curve switching from one input to the other never kinks (no visible pop).
static func soft_max(a: float, b: float, k: float) -> float:
	return (a+b+sqrt((a-b)*(a-b)+k*k))*0.5

## Lowest ankle height (rig space) that keeps the skate runner's toe and heel
## on or above the ice at this toe-down pitch (radians, + = toe down).
func ankle_floor(pitch: float) -> float:
	var toe := 0.06*cos(pitch)+RUNNER_TOE*sin(pitch)
	var heel := 0.06*cos(pitch)-RUNNER_HEEL*sin(pitch)
	return maxf(toe,heel)+SKATE_DROP+0.003

## Signed distance (metres, + outside) from a rig-space point to the torso
## surface, measured horizontally in shirt space; INF above/below the torso.
## Also returns the outward direction (rig space) via `out`.
func torso_clearance(p: Vector3, out: Array = []) -> float:
	if jersey_sections.is_empty(): return INF
	var local := shirt.transform.affine_inverse()*p
	var first: Vector3 = jersey_sections[0]
	var last: Vector3 = jersey_sections[jersey_sections.size()-1]
	# The padded pants carry the torso shape down over the hips.
	if local.y < first.y-0.22 or local.y > last.y: return INF
	var size := Vector2(first.x,first.z)
	for k in range(jersey_sections.size()-1):
		var a: Vector3 = jersey_sections[k]
		var b: Vector3 = jersey_sections[k+1]
		if local.y >= a.y and local.y <= b.y:
			var t := (local.y-a.y)/(b.y-a.y)
			size = Vector2(lerpf(a.x,b.x,t),lerpf(a.z,b.z,t))
			break
	var radial := Vector2(local.x,local.z+0.02)
	var r := radial.length()
	if r < 0.0001: return -minf(size.x,size.y)
	var n := sqrt(pow(radial.x/size.x,2)+pow(radial.y/size.y,2))
	out.clear()
	out.append(shirt.transform.basis*Vector3(radial.x/r,0,radial.y/r))
	return r*(1.0-1.0/n)

## Total depth by which a sleeve (shoulder -> elbow -> wrist, the same curve
## update_cloth_sleeve() builds) sinks into the torso, past the shoulder joint.
func sleeve_penetration(shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> float:
	var control := elbow*2-(shoulder+wrist)*0.5
	var total := 0.0
	for k in range(4,11):
		var t := float(k)/10.0
		var c: Vector3 = (1-t)*(1-t)*shoulder+2*(1-t)*t*control+t*t*wrist
		var radius := lerpf(0.105,0.078,t*2) if t<=0.5 else lerpf(0.078,0.060,(t-0.5)*2)
		var d := torso_clearance(c)
		if d < radius: total += radius-d
	return total

## Elbow on the arm's IK circle that keeps the sleeve out of the torso,
## preferring the natural elbow (from `pole`) when it is already clear.
func clear_elbow(shoulder: Vector3, wrist: Vector3, pole: Vector3) -> Vector3:
	var natural := knee_position(shoulder,wrist,pole,0.28,0.29)
	var worst := sleeve_penetration(shoulder,natural,wrist)
	if worst <= 0.0: return natural
	var axis := (wrist-shoulder).normalized()
	var mid := knee_position(shoulder,wrist,pole,0.28,0.29)
	var foot := shoulder+axis*axis.dot(mid-shoulder)
	var arm := mid-foot
	var best := natural
	var best_score := worst
	for k in range(1,16):
		var angle := TAU*k/16.0
		var candidate := foot+arm.rotated(axis,angle if angle<=PI else angle-TAU)
		# Elbows don't fold up over the shoulder.
		if candidate.y > shoulder.y+0.05: continue
		var score := sleeve_penetration(shoulder,candidate,wrist)+absf(angle if angle<=PI else angle-TAU)*0.01
		if score < best_score:
			best_score = score
			best = candidate
	return best

## Shoulder joint (rig space) of arm i for the current torso pose.
func shoulder_of(i: int) -> Vector3:
	var original: Transform3D = rest["upperarm01"+(".L" if i==0 else ".R")]
	var pivot: Vector3 = rest["root"].origin
	return pivot+posed_drop+bend*(original.origin-pivot)

## Moves a hand target out of the torso so the glove sits on its surface.
func clear_hand(p: Vector3, margin: float) -> Vector3:
	var out := []
	var d := torso_clearance(p,out)
	if d < margin and not out.is_empty():
		p += out[0]*(margin-d)
	return p

func pose(speed: float, turn: float) -> void:
	skeleton.clear_bones_global_pose_override()
	var root_rest: Transform3D = rest["root"]
	# Skating stance: hips about 0.80 m, knees near 100 degrees.
	var drop := Vector3(0,-0.17,0.0)
	if goalie:
		# Sit back: hips behind the heels so the shins angle ~25 degrees and the
		# pads stay upright; in the butterfly the hips come forward over the knees.
		drop = Vector3(0,lerpf(-0.33,-0.55,butterfly_posed),lerpf(-0.24,-0.04,butterfly_posed))
		# Saves move the body toward the puck: hips slide toward an extended
		# pad, and the torso leans toward a glove or blocker reach.
		var pad_shift: float = save_weights.pad_left-save_weights.pad_right
		drop += Vector3(pad_shift*0.16,-absf(pad_shift)*0.04,0)
		var split_w: float = save_weights.splits_left+save_weights.splits_right
		if split_w > 0.0:
			var dir := signf(save_weights.splits_left-save_weights.splits_right)
			var hip_y: float = (rest["upperleg01.L"] as Transform3D).origin.y
			# The push: the hips travel across first (ease out) and drop a
			# beat later (lag), as a goalie pushes into the splits; the
			# finished pose is the same.
			var sw := minf(split_w,1.0)
			var split_to := Vector3(dir*SPLITS_SHIFT,SPLITS_HIP-hip_y,-0.02)
			drop = Vector3(lerpf(drop.x,split_to.x,1.0-(1.0-sw)*(1.0-sw)),lerpf(drop.y,split_to.y,pow(sw,1.4)),lerpf(drop.z,split_to.z,sw))
		# Pad stack: the body straightens (it is laid on its side by the rig roll).
		var stack_w := stack_weight()
		if stack_w > 0.0: drop = drop.lerp(Vector3(0,-0.04,0),stack_w)
		# Post seal: hips toward the post; poke and cover: hips forward.
		drop += Vector3((float(save_weights.rvh_left)-float(save_weights.rvh_right))*RVH_HIP_SHIFT,0,0)
		drop += Vector3(0,-0.03,0.10)*float(save_weights.poke)+Vector3(0,0,0.06)*float(save_weights.cover)
	var shoulder_turn := 0.0
	if not goalie:
		stride=[stride_foot(0,speed),stride_foot(1,speed)]
		# Hard turn at speed: crossovers.
		if cross_w > 0.0:
			var cw := smoothstep(0.0,1.0,cross_w)
			for i in range(2):
				var c := crossover_foot(i)
				var f: Dictionary = stride[i]
				f.ankle = (f.ankle as Vector3).lerp(c.ankle,cw)
				for key in ["ext","lift","yaw","pitch","edge"]: f[key] = lerpf(float(f[key]),float(c[key]),cw)
		# Leaning into a turn the skates run out wide of the body (the body
		# leans in over them), both on their edges.
		if turn_lean != 0.0:
			for i in range(2):
				var f: Dictionary = stride[i]
				f.ankle = (f.ankle as Vector3)+Vector3(-turn_lean*TURN_FEET_OUT,0,0)
				f.edge = maxf(float(f.edge),smoothstep(0.05,0.3,absf(turn_lean)))
		# Weight rides over the gliding leg (away from the pushing one); the
		# hips sink as a leg drives out, and the shoulders counter-turn a touch.
		var push_side: float = stride[0].ext-stride[1].ext
		drop += Vector3(-push_side*0.075,-0.035*push_blend-0.03*soft_max(stride[0].ext,stride[1].ext,0.25),0)
		# Shoulders open toward wherever the blade is being carried, so the
		# bottom arm reaches out in front instead of across the chest.
		shoulder_turn = push_side*0.07-stick_intent.x*0.30
	# Lean into the turn: hips toward the centre over the planted skates.
	if not goalie and not referee and turn_lean != 0.0:
		drop += Vector3(signf(turn_lean)*minf(absf(turn_lean),LEAN_MAX)*0.42,-absf(turn_lean)*0.10,0)
	var sb := stroke_body() if not goalie and not referee else {}
	if not sb.is_empty():
		drop += sb.hip
		shoulder_turn += float(sb.turn)
	# Hockey stop: blend the stride toward the skid stance (see STOP_ANGLE).
	var stop_w := stop_blend()
	if stop_w > 0.0:
		var s := stop_side
		for i in range(2):
			var side := 1.0 if i==0 else -1.0
			var lead := side == -s
			# Lead blade (on the travel side) wide and a touch ahead; trail blade
			# tucked in under the hip so both shins lean back away from travel.
			var skid := Vector3(side*(0.36 if lead else 0.10),0.115,0.07 if lead else -0.08)
			var f: Dictionary = stride[i]
			f.ankle = (f.ankle as Vector3).lerp(skid,stop_w)
			f.yaw = lerpf(f.yaw,side*0.04,stop_w)
			f.pitch = f.pitch*(1.0-stop_w)
			f.edge = lerpf(f.edge,1.0,stop_w)
			f.ext = f.ext*(1.0-stop_w)
			f.lift = f.lift*(1.0-stop_w)
		# Hips drop low and sit back away from the travel; shoulders stay
		# turned a little toward where the skater was going.
		drop = drop.lerp(Vector3(s*0.13,-0.30,-0.05),stop_w)
		shoulder_turn = lerpf(shoulder_turn,-s*0.22,stop_w)
	# Backward C-cuts (see back_skate): blend both feet onto the C-cut cycle.
	var back_w := back_skate*back_skate*(3.0-2.0*back_skate) if not goalie else 0.0
	if back_w > 0.0:
		var sway := 0.0
		for i in range(2):
			var c := back_cut_foot(i)
			var f: Dictionary = stride[i]
			f.ankle = (f.ankle as Vector3).lerp(c.ankle,back_w)
			f.yaw = lerpf(f.yaw,c.yaw,back_w)
			f.pitch = f.pitch*(1.0-back_w)
			f.edge = lerpf(f.edge,c.edge,back_w)
			f.ext = lerpf(f.ext,c.ext,back_w)
			f.lift = lerpf(f.lift,(c.ankle as Vector3).y-BACK_BASE.y,back_w)
			sway += float(c.ext)*(1.0 if i==0 else -1.0)
		# Weight over the gliding skate, away from the one cutting.
		drop = drop.lerp(BACK_DROP+Vector3(-sway*0.06,0,0),back_w)
		shoulder_turn = shoulder_turn*(1.0-back_w)
	# Faceoff: skates set wide and square (a centre's a touch staggered, strong
	# side back), knees deep, weight low and forward over the dot.
	var fo_w := faceoff_blend()
	if fo_w > 0.0 and not goalie:
		var width: float = FACEOFF_FEET[faceoff_role]
		for i in range(2):
			var side := 1.0 if i==0 else -1.0
			var f: Dictionary = stride[i]
			var set_at := Vector3(side*width,0.115,0.05-0.05*side*(1.0 if faceoff_role==0 else 0.4))
			f.ankle = (f.ankle as Vector3).lerp(set_at,fo_w)
			f.yaw = lerpf(f.yaw,side*0.22,fo_w)
			f.pitch = f.pitch*(1.0-fo_w)
			f.edge = lerpf(f.edge,0.35,fo_w)
			f.ext = f.ext*(1.0-fo_w)
			f.lift = f.lift*(1.0-fo_w)
		drop = drop.lerp(FACEOFF_DROP[faceoff_role],fo_w)
		shoulder_turn = shoulder_turn*(1.0-fo_w)
	# Board hop: gather low, then knees tuck to the chest over the boards and
	# the legs extend again for the landing (board_hop.gd sample()).
	if not goalie and not hop_state.is_empty():
		var tuck: float = hop_state.tuck
		var crouch: float = hop_state.crouch
		for i in range(2):
			var side := 1.0 if i==0 else -1.0
			var f: Dictionary = stride[i]
			var base := Vector3(side*0.15,0.115,0.02)
			f.ankle = (f.ankle as Vector3).lerp(base,maxf(crouch,tuck))
			f.ankle = (f.ankle as Vector3).lerp(Vector3(side*0.13,BoardHop.TUCK_ANKLE_Y,0.20),tuck)
			f.yaw = f.yaw*(1.0-tuck)
			f.pitch = lerpf(f.pitch,-0.35,tuck)
			f.edge = f.edge*(1.0-maxf(crouch,tuck))
			f.ext = f.ext*(1.0-maxf(crouch,tuck))
			f.lift = f.lift*(1.0-maxf(crouch,tuck))
		drop = drop.lerp(Vector3(0,-0.31,-0.04),crouch)
		drop = drop.lerp(Vector3(0,-0.10,-0.06),tuck)
		shoulder_turn = shoulder_turn*(1.0-maxf(crouch,tuck))
	# Bench: sit on the seat edge, feet forward on the floor; or stand tall to cheer.
	if not goalie and (seat > 0.0 or cheer > 0.0 or stand_tall > 0.0):
		for i in range(2):
			var side := 1.0 if i==0 else -1.0
			var f: Dictionary = stride[i]
			f.ankle = (f.ankle as Vector3).lerp(Vector3(side*seat_spread,SEAT_ANKLE.y,SEAT_ANKLE.z+0.03*side),seat)
			for key in ["yaw","pitch","edge","ext","lift"]: f[key] = float(f[key])*(1.0-seat)
		drop = drop.lerp(Vector3(0,-0.05,0),maxf(cheer,stand_tall)*(1.0-seat)).lerp(SEAT_DROP,seat)
		shoulder_turn = shoulder_turn*(1.0-maxf(seat,maxf(cheer,stand_tall)))
		# Walking on the bench floor: alternate skate lifts and plants, the
		# hips riding over the planted skate and highest as it passes under.
		var walk := walk_amount*stand_tall*(1.0-seat)
		if walk > 0.0:
			var dir := Vector3(walk_dir.x,0,walk_dir.y).normalized()
			# Smooth sway and bob, in step with the plants: over the left
			# skate at its mid-stance, over the right half a cycle later; up
			# at each mid-stance, down through the hand-overs.
			var mid := fposmod(walk_phase/TAU-WALK_STANCE*0.5,1.0)*TAU
			var shift := cos(mid)
			var rise := cos(2.0*mid)
			var close := clampf(walk_close,0.0,1.0)
			var to_rig := rig.global_transform.affine_inverse()
			var bz := rig.global_transform.basis.z
			var yaw_now := atan2(bz.x,bz.z)
			if _walk_last_phase >= 0.0 and walk_phase-_walk_last_phase > 0.0001:
				var rate := wrapf(yaw_now-_walk_last_yaw,-PI,PI)/(walk_phase-_walk_last_phase)
				_walk_turn_rate = lerpf(_walk_turn_rate,rate,0.35)
			_walk_last_yaw = yaw_now
			_walk_last_phase = walk_phase
			if close > 0.0 and not _closing:
				# Walk over: note where each skate is; one in the air (or else
				# the one further from where it stands) steps in first.
				_closing = true
				var far := [0.0,0.0]
				for i in range(2):
					var st := walk_step(walk_phase,i)
					_close_from[i] = _walk_ankle[i]
					far[i] = Vector2(_walk_ankle[i].x-stride[i].ankle.x,_walk_ankle[i].z-stride[i].ankle.z).length()+(10.0 if float(st.lift) > 0.0 else 0.0)
				_close_first = 0 if far[0] >= far[1] else 1
			if _closing:
				for i in range(2):
					var f: Dictionary = stride[i]
					var stance: Vector3 = f.ankle
					var from: Vector3 = _close_from[i]
					var s := close_step(close,i == _close_first)
					var gap := Vector2(from.x-stance.x,from.z-stance.z).length()
					var e := smoothstep(0.0,1.0,s)
					# Up before it moves over, over before it comes down.
					f.ankle = from.lerp(stance,smoothstep(0.12,0.85,s))
					f.ankle.y = lerpf(from.y,stance.y,e)
					# Lifted over the step (lower for a short one); one that is
					# already in place just settles.
					if gap > 0.01: f.ankle.y += WALK_LIFT*clampf(gap/0.12,0.4,1.0)*sin(PI*e)
					for key in ["yaw","pitch","edge","ext","lift"]: f[key] = float(f[key])*(1.0-walk*(1.0-e))
				var settle := 1.0-smoothstep(0.0,1.0,close)
				drop += Vector3(shift*0.035,0.01*rise-0.01,0)*walk*settle
			else:
				for i in range(2):
					var side := 1.0 if i==0 else -1.0
					var st := walk_step(walk_phase,i)
					var f: Dictionary = stride[i]
					var stance_at := Vector3(side*WALK_WIDTH,0.115,0.02)
					var at := stance_at+Vector3(0,float(st.lift),0)+dir*float(st.along)
					var target := (f.ankle as Vector3).lerp(at,walk)
					if float(st.lift) == 0.0:
						# His first step leaves from where the skate stood.
						if walk_plants[i] == null and _walk_fresh[i]: walk_plants[i] = rig.global_transform*(f.ankle as Vector3)
						# Planted: pinned where it touched down - from the very
						# first step (it starts planted where he stood).
						if walk_plants[i] == null:
							walk_plants[i] = rig.global_transform*target
							if walk_land[i] != null: walk_plants[i] = (walk_plants[i] as Vector3).lerp(walk_land[i],float(_walk_land_w[i]))
						walk_land[i] = null
						var pinned: Vector3 = to_rig*(walk_plants[i] as Vector3)
						pinned.y = target.y
						f.ankle = pinned
						walk_lift_from[i] = walk_plants[i]
					else:
						# Swing: from where it lifted to its next landing spot.
						walk_plants[i] = null
						_walk_fresh[i] = false
						var w := float(st.swing)
						# (Leaves from where it was planted in the world, so it does
						# not drag along the floor with the body as it lifts.)
						var from: Vector3 = to_rig*(walk_lift_from[i] as Vector3)
						# Lands on a world spot picked at lift-off: where the stance
						# will want it when he gets there (the body's travel and turn
						# carried forward). A rig-space target would swing round with
						# the body as he turns to face the ice and whip the skate.
						if walk_land[i] == null:
							var left := (1.0-w)*(1.0-WALK_STANCE)
							var lead := clampf(_walk_turn_rate*left*TAU,-WALK_TURN_LEAD_MAX,WALK_TURN_LEAD_MAX)
							var land_at := Vector3(side*WALK_WIDTH,0.115,0.02).rotated(Vector3.UP,lead)+dir.rotated(Vector3.UP,lead)*(WALK_CYCLE*WALK_STANCE*0.5)
							walk_land[i] = rig.global_transform*land_at+rig.global_transform.basis*dir*(left*WALK_CYCLE)
							# (Walking straight, the rig-space target is already steady
							# and lets the first step ease out with the body; the world
							# spot takes over as he turns.)
							_walk_land_w[i] = clampf(absf(_walk_turn_rate)/WALK_TURN_WORLD,0.0,1.0)*walk
						var land: Vector3 = to_rig*(walk_land[i] as Vector3)
						f.ankle = from.lerp(target.lerp(land,float(_walk_land_w[i])),smoothstep(0.0,1.0,w))
						f.ankle.y = target.y
					for key in ["yaw","pitch","edge","ext","lift"]: f[key] = float(f[key])*(1.0-walk)
					_walk_ankle[i] = f.ankle
				drop += Vector3(shift*0.035,0.01*rise-0.01,0)*walk
	var cap := {}
	if mocap_weight>0 and not mocap.is_empty():
		cap = Mocap.sample(mocap,mocap_time,mocap_loop)
	var idle := {}
	if goalie and not idle_data.is_empty():
		idle = Mocap.sample(idle_data,idle_time)
		# Captured weight shift and bounce of a keeper set in his stance.
		var shift:Vector3=(idle.points.Hips-idle_data.mean.points.Hips)*MOCAP_HIP_HEIGHT*(1.0-butterfly_posed)
		drop += Vector3(shift.x*0.25,shift.y*0.8,0)
	var capture_weight := mocap_weight*mocap_strength
	# Linesman bends at the knees and waist over the dot to drop the puck.
	var drop_w := drop_hand*drop_hand*(3.0-2.0*drop_hand) if referee else 0.0
	if drop_w > 0.0: drop += Vector3(0,-0.10,-0.04)*drop_w
	if hit_stagger > 0.0: drop += Vector3(0,-0.05,0)*hit_amount()
	posed_drop = drop
	var root_pose := root_rest
	root_pose.origin += drop
	override_pose("root",root_pose)
	bend = Basis(Vector3.RIGHT,lerpf(0.52,0.26,butterfly_posed) if goalie else 0.50+minf(speed/40,0.18))
	if shoulder_turn != 0.0: bend = Basis(Vector3.UP,shoulder_turn)*bend
	# Faceoff: chest down over the knees, eyes on the dot.
	if fo_w > 0.0: bend = bend.slerp(Basis(Vector3.RIGHT,FACEOFF_BEND[faceoff_role]),fo_w)
	if drop_w > 0.0: bend = bend.slerp(Basis(Vector3.RIGHT,DROP_LEAN),drop_w)
	# Stop: the upper body leans back against the skid.
	if stop_w > 0.0: bend = Basis(Vector3.BACK,-stop_side*0.24*stop_w)*bend
	if not hop_state.is_empty(): bend = Basis(Vector3.RIGHT,0.38*float(hop_state.lean))*bend
	# Turning: the upper body leans into the turn with the legs.
	if not goalie and not referee and turn_lean != 0.0:
		bend = Basis(Vector3.BACK,-turn_lean*0.6)*bend
	# Stick strokes: the chest drops over a shot or poke and leans with a deke.
	if not sb.is_empty() and (float(sb.lean) != 0.0 or float(sb.bend) != 0.0):
		bend = Basis(Vector3.BACK,float(sb.lean))*Basis(Vector3.RIGHT,float(sb.bend))*bend
	# Body check: the upper body is thrown the way the hit pushed him.
	if hit_stagger > 0.0: bend = hit_bend()*bend
	if not goalie and (seat > 0.0 or cheer > 0.0 or stand_tall > 0.0):
		var tall := maxf(cheer,stand_tall)
		var upright := lerpf(0.22,0.06,cheer/maxf(tall,0.001))
		var lean := lerpf(seat_lean+0.3*seat_slump,upright,tall*(1.0-seat))
		bend = Basis(Vector3.UP,seat_yaw*0.55*(1.0-0.6*seat_slump))*Basis(Vector3.RIGHT,lerpf(0.5,lean,maxf(seat,tall)))
	if goalie:
		# Saves commit the upper body (reference: pro save photos, EA NHL):
		# reaching high, the shoulders tip toward the hand and the chest turns to
		# the puck so the arm extends fully from a raised shoulder; on a pad
		# extension the chest drops out over the lead pad.
		var reach_lean: float = save_weights.glove*clampf((save_target.x-0.2)*SAVE_LEAN_GAIN,0.0,SAVE_LEAN_MAX)-save_weights.blocker*clampf((-save_target.x-0.2)*SAVE_LEAN_GAIN,0.0,SAVE_LEAN_MAX)
		var pad_lean: float = save_weights.pad_left-save_weights.pad_right
		if reach_lean != 0.0 or pad_lean != 0.0:
			var over_pad := absf(pad_lean)
			bend = Basis(Vector3.UP,reach_lean*0.35+pad_lean*PAD_SAVE_TURN)*Basis(Vector3.BACK,-reach_lean-pad_lean*PAD_SAVE_LEAN)*Basis(Vector3.RIGHT,over_pad*PAD_SAVE_BEND)*bend
		# Poke check / cover: chest drops forward over the stick or the puck;
		# post seal: shoulders lean onto the post.
		var reach_down := float(save_weights.poke)*0.30+float(save_weights.cover)*COVER_BEND
		var post_lean := float(save_weights.rvh_left)-float(save_weights.rvh_right)
		if reach_down != 0.0 or post_lean != 0.0:
			bend = Basis(Vector3.BACK,-post_lean*0.12)*Basis(Vector3.RIGHT,reach_down)*bend
		# Splits: chest tall over the hips, tipped a little toward the lead leg.
		var split_lean: float = save_weights.splits_left-save_weights.splits_right
		if split_lean != 0.0:
			bend = Basis(Vector3.BACK,-split_lean*0.20)*Basis(Vector3.RIGHT,absf(split_lean)*0.10)*bend
		# Pad stack: straight body with a slight curl toward the shooter.
		var stack_w := stack_weight()
		if stack_w > 0.0:
			bend = Basis(Quaternion(bend.orthonormalized()).slerp(Quaternion(Vector3.RIGHT,0.14),stack_w))
	if not idle.is_empty():
		var sway:=Quaternion(idle_data.mean.dirs.spine,idle.dirs.spine)
		bend = Basis(Quaternion.IDENTITY.slerp(sway,0.7*(1.0-butterfly_posed)))*bend
	if not cap.is_empty() and "spine" in mocap_mask:
		bend = Basis(Quaternion(bend.orthonormalized()).slerp(Quaternion(Vector3.UP,cap.dirs.spine),capture_weight))
	var pivot := root_rest.origin
	var spine: Transform3D = rest["spine05"]
	var spine_pose := Transform3D(bend * spine.basis,pivot + drop + bend * (spine.origin-pivot))
	override_pose("spine05",spine_pose)
	shirt.transform = Transform3D(bend,pivot+drop-bend*pivot)
	torso_pose=Transform3D(bend,shirt.transform*Vector3(0,1.23,-0.02))
	var head: Transform3D = rest["head"]
	posed_head = pivot+drop+bend*(head.origin-pivot)
	var head_pose := head
	head_pose.origin = posed_head
	# Bench: the head turns to follow the play and drops when slumped.
	var look := Basis.IDENTITY
	if not goalie and (seat > 0.0 or cheer > 0.0 or stand_tall > 0.0):
		look = Basis(Vector3.UP,seat_yaw*(1.0-0.6*seat_slump))*Basis(Vector3.RIGHT,lerpf(-0.08*seat,0.55,seat_slump)-0.2*cheer)
		head_pose.basis = look*head.basis
	if goalie:
		look = goalie_look()
		head_pose.basis = look*head.basis
	override_pose("head",head_pose)
	helmet.position = posed_head+look*(Vector3(0,0.095,0.015) if goalie else Gear.HELMET_OFFSET)
	helmet.basis = look
	if neck_guard: update_neck_guard()
	if not goalie and not referee: pose_stroke_blade(sb)
	for i in range(2):
		var side := 1.0 if i==0 else -1.0
		var suffix := ".L" if i==0 else ".R"
		var ankle := Vector3(side*0.24,0.115,0.06)
		var hip: Vector3 = rest["upperleg01"+suffix].origin+drop
		if not goalie:
			ankle = stride[i].ankle
			# Keep the foot within the leg's reach (no stretched shins).
			var reach := ankle-hip
			if reach.length() > LEG_REACH:
				ankle = hip+reach.normalized()*LEG_REACH
				ankle.y = maxf(ankle.y,0.115)
		# Goalie ready stance: feet a little wider than the shoulders, knees in.
		if goalie: ankle = Vector3(side*lerpf(0.27,0.58+BFLY_KNEE_X-0.17,butterfly_posed),0.115,lerpf(0.0,0.10,butterfly_posed))
		if goalie and shuffle_weight>0.01:
			# Lateral shuffle: captured strafe footwork, narrowed to stay in the stance.
			var data:Dictionary=shuffle_data[0 if lateral>0 else 1]
			if not data.is_empty():
				var step:=Mocap.sample(data,shuffle_time)
				var foot_key:="LeftFoot" if i==0 else "RightFoot"
				var off:Vector3=(step.points[foot_key]-data.mean.points[foot_key])*MOCAP_HIP_HEIGHT
				ankle += Vector3(off.x*0.3,maxf(0,off.y)*0.5,off.z*0.15)*shuffle_weight
				# Goalies shuffle without bringing the feet together.
				ankle.x=side*clampf(side*ankle.x,0.25,0.33)
		feet[i] = ankle
		var knee := knee_position(hip,ankle,Vector3(-side*0.12,0,1) if goalie else Vector3(0,0,1),0.44,0.45)
		# Pads meet edge to edge at the knees rather than crossing.
		if goalie: knee.x=side*maxf(side*knee.x,Gear.PAD_WIDTH*0.5+0.036+0.035*shuffle_weight)
		# Butterfly: knees together on the ice, shins flared out behind them.
		if goalie:
			knee=knee.lerp(Vector3(side*BFLY_KNEE_X,0.13,0.24),butterfly_posed)
			# Shins flare as the knees drop, so the knees stay apart mid-drop.
			knee.x+=side*0.045*sin(PI*butterfly_posed)
			# Pad extension: this leg kicks out along the ice to seal the post,
			# pad face to the shooter; the other knee stays down in the butterfly.
			var kick: float = save_weights["pad_left" if i==0 else "pad_right"]
			var other: float = save_weights["pad_right" if i==0 else "pad_left"]
			if other > 0.0:
				# The folded leg slides with the hips, staying under its pad.
				var slide := Vector3(-side*other*0.16,0,0)
				ankle += slide
				knee += slide
				feet[i] = ankle
			if kick > 0.0:
				ankle = ankle.lerp(Vector3(side*1.02,0.12,0.06),kick)
				knee = knee.lerp(Vector3(side*0.57,0.16,0.17),kick)
				feet[i] = ankle
			# Splits: each leg straightens out along the ice to its own side from
			# the dropped hips (lead leg a touch forward, trail leg back), knee
			# almost locked, so the pads stand on their inner edges face-on.
			# Pad stack: legs straight down from the hips and together (pad edge
			# to pad edge), so after the rig roll the two pads lie one on top of
			# the other.
			var stack_w := stack_weight()
			if stack_w > 0.0:
				# Knees keep a slight bend; the boot follows the shin into the pad's
				# boot channel as in the butterfly (see the skate below).
				var stack_ankle := Vector3(side*0.155,hip.y-STACK_LEG,0.0)
				var stack_knee := knee_position(hip,stack_ankle,Vector3(0,0,1),0.44,0.45)
				stack_knee.x = side*0.16
				ankle = ankle.lerp(stack_ankle,stack_w)
				knee = knee.lerp(stack_knee,stack_w)
				feet[i] = ankle
			# Reverse VH: the off-post leg comes up out of the butterfly, skate
			# planted wide and a little forward, knee up over it, ready to push.
			var rvh_up: float = save_weights["rvh_right" if i==0 else "rvh_left"]
			if rvh_up > 0.0:
				var lunge := Vector3(side*RVH_ANKLE.x,RVH_ANKLE.y,RVH_ANKLE.z)
				var lunge_knee := knee_position(hip,lunge,Vector3(side*0.35,0.5,1.0),0.44,0.45)
				var up_w := smoothstep(0.0,1.0,rvh_up)
				ankle = ankle.lerp(lunge,up_w)
				knee = knee.lerp(lunge_knee,up_w)
				feet[i] = ankle
			var lead_w: float = save_weights["splits_left" if i==0 else "splits_right"]
			var trail_w: float = save_weights["splits_right" if i==0 else "splits_left"]
			var split_w := minf(lead_w+trail_w,1.0)
			if split_w > 0.0:
				var low := 0.12-hip.y
				var out_x := sqrt(maxf(SPLITS_LEG*SPLITS_LEG-low*low,0.04))
				var split_ankle := hip+Vector3(side*out_x,low,0.08*lead_w-0.06*trail_w)
				var split_knee := (hip+split_ankle)*0.5+Vector3(0,0.03,0.04)
				ankle = ankle.lerp(split_ankle,split_w)
				knee = knee.lerp(split_knee,split_w)
				feet[i] = ankle
		knees[i]=knee
		align_bone("upperleg01"+suffix,"lowerleg01"+suffix,hip,knee)
		align_bone("lowerleg01"+suffix,"foot"+suffix,knee,ankle)
		if pant_legs.size()>i and not mesh_kit:
			# Goalie pants stop short of the pads; the legs meet but don't overlap.
			var fill:=1.13 if goalie else 0.96
			var reach:=lerpf(0.80,0.56,butterfly_posed) if goalie else 0.94
			fit_limb(pant_legs[i],hip+Vector3(side*(0.03+butterfly_posed*0.02),0.10,0),hip.lerp(knee,reach),fill)
		var foot_pose: Transform3D = rest["foot"+suffix]
		foot_pose.origin = ankle
		var boot := Vector3.ZERO
		if not goalie:
			# The boot follows the shin: as the leg drives out to the side the
			# blade rolls onto its inside edge in line with the shin, and the toe
			# pitch comes from the stride (toe-off flick, toe-up before landing).
			var yaw: float = stride[i].yaw
			var shin_local := Basis(Vector3.UP,yaw).inverse()*(knee-ankle)
			var roll := clampf(atan2(-shin_local.x,shin_local.y),-MAX_EDGE,MAX_EDGE)*float(stride[i].edge)
			boot = Vector3(stride[i].pitch,lerpf(yaw,0.7,brake_turn*(1.0-stop_w)),roll)
		foot_pose.basis = Basis.from_euler(boot)*foot_pose.basis
		override_pose("foot"+suffix,foot_pose)
		skates[i].position = ankle+Vector3(0,-0.0525,0)
		# Butterfly: skates turn out flat so the toes clear the pad backs.
		skates[i].rotation = Vector3(0,side*0.12,0) if goalie else boot
		if goalie:
			# The boot stays on the leg. As the shin tips over (butterfly, pad
			# saves) the foot keeps an ankle angle of about 105 degrees to the shin
			# with the toe in the pad's boot channel - the same way the pad face
			# points - and the runner behind it, as in a real butterfly. The boot
			# pivots about the ankle; it is never moved off it.
			var shin_up:Vector3=(knee-ankle).normalized()
			var tipped:=maxf(smoothstep(0.05,0.30,1.0-shin_up.y),stack_weight())
			var pad_face:Vector3=(Vector3.BACK-shin_up*shin_up.dot(Vector3.BACK)).normalized()
			# As the knees go down the foot turns from toe-forward (in the pad's
			# boot channel) through pointed to toe-back behind the pad, as when
			# kneeling, so the pad hides the skate from the shooter.
			# (A pad stack lays the whole body down by rolling the rig, so the
			# shins stay upright in rig space: it counts as kneeling too.)
			var kneel:=maxf(smoothstep(0.45,0.9,1.0-shin_up.y),stack_weight())
			var foot_turn:=lerpf(ANKLE_PLANTAR,PI-ANKLE_PLANTAR,kneel)
			var toe_dir:Vector3=(pad_face*cos(foot_turn)-shin_up*sin(foot_turn)).normalized()
			var foot_up:=(shin_up-toe_dir*toe_dir.dot(shin_up)).normalized()
			var on_leg:=Basis(foot_up.cross(toe_dir),foot_up,toe_dir)
			skates[i].basis=Basis(skates[i].basis.get_rotation_quaternion().slerp(on_leg.get_rotation_quaternion(),tipped))
			skates[i].position=ankle-skates[i].basis*Vector3(0,0.0525,0)
		# Socks are skinned to the leg bones (build_skinned_sock): nothing to fit.
		if skate_cuffs.size()>i:
			# Cuff: +Y up the shin, +Z toward the toe, pivoting at the ankle.
			var up_:=cuff_axis(i,knee,ankle)
			var toe_:Vector3=skates[i].basis.z
			var fwd_:=(toe_-up_*up_.dot(toe_)).normalized()
			var cuff_pose:=Transform3D(Basis(up_.cross(fwd_),up_,fwd_),ankle)
			skate_cuffs[i].transform=skates[i].transform.affine_inverse()*cuff_pose
		if goalie:
			# The pad rides the shin: +Y up the shin, face (+Z) toward the shooter.
			var shin:Vector3=(knee-ankle).normalized()
			var face:Vector3=(Vector3.BACK-shin*shin.dot(Vector3.BACK)).normalized()
			pads[i].basis=Basis(shin.cross(face),shin,face)
			# Ride a few centimetres up the shin so the skate toe cap shows below.
			# Standing, the pad is anchored to the ankle so it always clears the skate.
			# The pad settles onto its knee anchor by 80% of the drop, so the boot
			# is already in the boot channel for the end of the drop.
			pads[i].position=(ankle+shin*0.48).lerp(knee-shin*(Gear.PAD_KNEE-0.065),smoothstep(0.0,0.8,butterfly_posed))+face*PAD_STANDOFF
			# Pad lower edges seal against the ice in butterfly.
			var box:Array=pad_box()
			var size_:Vector3=box[1]
			var box_center:Vector3=pads[i].transform*box[0].origin
			var extent:float=absf(pads[i].basis.x.y)*size_.x/2+absf(pads[i].basis.y.y)*size_.y/2+absf(pads[i].basis.z.y)*size_.z/2
			pads[i].position.y+=maxf(0,extent+0.012-box_center.y)
			# Visible pad: lengthened downward so the boot break sits on the skate
			# (the toe just shows below it), never through the ice; full length
			# only standing - in the butterfly the collision pad is already down.
			if pad_visuals.size()>i:
				# Knee landing (PAD_KNEE in pad space) sits on the knee; the boot
				# section reaches down over the skate. Dimensions never change.
				var knee_local:Vector3=pads[i].transform.affine_inverse()*knee
				pad_visuals[i].scale=PAD_VIS_SCALE
				var ankle_local:Vector3=pads[i].transform.affine_inverse()*ankle
				# Lift through the pad's thickness: the collision pad rises straight
				# up off the ice mid-drop, which on a tilted pad moves it along its
				# own z; the drawn pad stays on the leg instead (the straps wrap the
				# leg behind it and already clear the boot).
				var lift_z:float=ankle_local.z+PAD_STANDOFF
				if pad_rears.size()>i: pad_rears[i].position=Vector3(clampf(ankle_local.x,-0.06,0.06),knee_local.y,0)
				# Across the pad, the boot channel stays centred on the ankle: when the
				# collision pad is lifted off the ice mid-drop its lift has a sideways
				# component in pad space, which the drawn pad does not follow.
				pad_visuals[i].position=Vector3(clampf(ankle_local.x,-0.06,0.06),knee_local.y-Gear.PAD_KNEE*PAD_VIS_SCALE.y,PAD_VIS_Z+lift_z)
				# One rigid pad: the thigh rise is part of the drawn pad in every
				# pose (same frame as the lower section, only narrower) - it never
				# folds or bends at the knee break (owner 2026-11-12, real pads).
				thigh_rises[i].basis=Basis.IDENTITY.scaled_local(PAD_VIS_SCALE*Vector3(RISE_WIDTH,1,1))
				thigh_rises[i].position=pad_visuals[i].position+PAD_VIS_SCALE*Vector3(RISE_SIGN*side*0.02,Gear.PAD_BREAK,-0.04)
				(thigh_rises[i].get_child(0) as Node3D).position=Vector3(0,-Gear.PAD_BREAK,0.04)
		# Elbows and wrists stay on a two-hand stick posture, never running arm swings.
		var shoulder := shoulder_of(i)
		# Right-handed shot: the blade is on the skater's right (-x), so the right
		# hand (i==1) is the bottom hand riding the shaft and the left hand holds
		# the knob in front of the body. Neither arm has to reach across the chest.
		var wrist := bottom_grip(shoulder) if i==1 else stick_grip()
		var grip_point := wrist
		if not goalie and not referee:
			# The shaft runs through the closed fist, which sits 3.5 cm past the
			# wrist joint (the glove origin): put the wrist on the elbow side of
			# the grip point, within the arm's reach.
			# Offset across the shaft (toward the arm), so the shaft crosses the palm.
			var shaft_dir:=(stick_heel(stick_grip())-stick_grip()).normalized()
			var to_arm:=shoulder-wrist
			to_arm-=shaft_dir*shaft_dir.dot(to_arm)
			wrist = wrist+to_arm.normalized()*GLOVE_FIST
			if shoulder.distance_to(wrist)>STICK_ARM_REACH:
				wrist = shoulder+(wrist-shoulder).normalized()*STICK_ARM_REACH
		if referee: wrist=Vector3(side*0.32,0.96,0.03)
		# Skating backward he sits down: hands drop to just over the knees,
		# out in front, instead of riding up level with the lowered shoulders.
		if referee and back_w > 0.0: wrist = wrist.lerp(Vector3(side*0.27,0.70,0.22),back_w)
		if referee and i==1 and drop_hand > 0.0:
			# Linesman: puck held out over the dot, arm reaching from the shoulder.
			var held := shoulder+(DROP_HAND-shoulder).limit_length(0.60)
			wrist = wrist.lerp(held,drop_hand*drop_hand*(3.0-2.0*drop_hand))
		if referee and i==0 and wave_out > 0.0:
			# Faceoff violation: the free arm sweeps out to the side, "out you go".
			var swing := 0.5+0.5*sin(wave_phase)
			var reach := Vector3(side*lerpf(0.25,0.62,swing),lerpf(0.10,0.22,swing),lerpf(0.42,0.20,swing)).normalized()*0.58
			wrist = wrist.lerp(shoulder+reach,wave_out*wave_out*(3.0-2.0*wave_out))
		if not goalie and not referee and (seat > 0.0 or cheer > 0.0):
			# Bench: gloves rest on top of the knees (no stick), and go up to cheer.
			var w := 0.0
			if not seat_stick:
				var rest_ := knees[i]+Vector3(-side*0.02,0.085,-0.06)
				wrist = wrist.lerp(rest_,seat)
				w = seat
			var pump := sin(cheer_pump+i*1.3)*0.08
			var up_ := shoulder+Vector3(side*0.14,0.50+pump,0.10)
			wrist = wrist.lerp(shoulder+(up_-shoulder).limit_length(STICK_ARM_REACH),cheer)
			w = maxf(w,cheer)
			grip_point = grip_point.lerp(wrist,w)
		if i==0: hand_plant=plant_weight(shoulder)
		if i==0 and hand_plant>0.0:
			# Board hop: the top hand lets go of the stick and plants on the cap.
			# The fist rests on the cap; the wrist sits a fist's length up the arm.
			var planted:=shoulder+(hop_hand_target()-shoulder).limit_length(PLANT_REACH)
			grip_point=grip_point.lerp(planted,hand_plant)
			wrist=wrist.lerp(planted+(shoulder-planted).normalized()*GLOVE_FIST,hand_plant)
		var captured_elbow := Vector3.ZERO
		if not cap.is_empty() and "arms" in mocap_mask and not goalie:
			# Captured arm directions, scaled to this rig's segment lengths.
			captured_elbow = shoulder+cap.dirs["upper"+suffix]*0.28
			wrist = wrist.lerp(captured_elbow+cap.dirs["fore"+suffix]*0.29,capture_weight)
			# Hands at the sides hang outside the padded pants.
			if wrist.y<1.05: wrist.x=side*maxf(side*wrist.x,lerpf(0.0,0.38,capture_weight))
		if goalie:
			# Hands out in front of the body: catcher open to the shooter at the hip,
			# blocker on the stick at the top of the paddle.
			# Hands travel with the hips when a save slides the body sideways.
			wrist=Vector3(0.47+posed_drop.x,0.83-butterfly_posed*0.16+goalie_save_height,0.42) if i==0 else stick_grip()
			# Glove-side pad extension: the catcher goes out over the lead pad,
			# clear of the mask as the head turns down to the puck.
			if i==0: wrist += Vector3(0.12,-0.05,0.04)*float(save_weights.pad_left)
			var catch_w: float = save_weights.glove
			if i==0 and catch_w > 0.0:
				# Glove save: the catcher shoots out to the puck's line, pocket open.
				var aim := Vector3(clampf(save_target.x,0.22,1.0),clampf(save_target.y,0.35,1.65),0.40)
				wrist = wrist.lerp(reach(shoulder,aim),catch_w)
			if i==0 and stack_weight() > 0.0:
				wrist = wrist.lerp(reach(shoulder,stack_hand(1.0)),stack_weight())
			# Shot into the chest: the catcher clamps in over the puck.
			if i==0 and float(save_weights.body) > 0.0:
				wrist = wrist.lerp(Vector3(0.24+posed_drop.x,0.92+goalie_save_height,0.46),float(save_weights.body))
			# Cover: the catcher comes down over the puck in front of the pads.
			if i==0 and float(save_weights.cover) > 0.0:
				wrist = wrist.lerp(reach(shoulder,COVER_GLOVE+Vector3(posed_drop.x,0,0)),float(save_weights.cover))
		# Elbows: the top-hand elbow points out and back a little; the bottom
		# arm hangs nearly straight, elbow tucked in toward the body.
		var pole := Vector3(side*0.6,-0.8,-0.1) if goalie else (Vector3(side*0.45,-0.25,-1.0) if i==0 else Vector3(side*0.5,-0.2,-0.8))
		if referee: pole = Vector3(side,0,-0.3)
		if captured_elbow != Vector3.ZERO:
			pole = pole.lerp((captured_elbow-(shoulder+wrist)*0.5).normalized(),capture_weight)
		# Bottom hand and glove stay on the outside of the jersey.
		if not goalie and not referee and captured_elbow == Vector3.ZERO and i==0: wrist = clear_hand(wrist,0.075)
		var elbow := clear_elbow(shoulder,wrist,pole)
		if goalie: place_goalie_glove(i,elbow,wrist)
		posed_wrists[i]=wrist
		posed_elbows[i]=elbow
		if not goalie: fit_glove(i,wrist,elbow,grip_point if not referee and captured_elbow==Vector3.ZERO else Vector3.INF)
		if cloth_sleeves.size()>i: update_cloth_sleeve(cloth_sleeves[i],shoulder,elbow,wrist)
		align_bone("upperarm01"+suffix,"lowerarm01"+suffix,shoulder,elbow)
		align_bone("lowerarm01"+suffix,"wrist"+suffix,elbow,wrist)
		var wrist_pose: Transform3D = rest["wrist"+suffix]
		wrist_pose.origin = wrist
		override_pose("wrist"+suffix,wrist_pose)
	if goalie: separate_thigh_rises()
	rig.rotation.z = clampf(turn,-0.13,0.13)
	# Stop: hips (and the whole rig) turn across the line of travel.
	rig.rotation.y = PI+stop_yaw*stop_w
	# Faceoff tie-up: the loser leans his body into the winner.
	var tie: Array = tie_up_offset()
	rig.rotation.z += float(tie[1])
	rig.position = rig.basis*(tie[0] as Vector3)
	# Pad stack: lay the straightened body on its side (lead-side hand up, feet
	# to the post) and rest it on the ice.
	# The dive: he pushes off and the hips travel across first (shift eases
	# out), the body rolls onto its side behind them (roll lags), and on
	# the way in he is briefly off the ice (DIVE_ARC). Getting up, the roll
	# comes off first and he slides back after. Full stack = same pose.
	var stack_w := stack_weight() if goalie else 0.0
	var shift_w := 1.0-(1.0-stack_w)*(1.0-stack_w)
	var roll_w := pow(stack_w,DIVE_ROLL_LAG)
	stack_roll = stack_dir()*STACK_ROLL*roll_w
	if stack_w > 0.0:
		rig.rotation.z += stack_roll
		var arc := DIVE_ARC*4.0*stack_w*(1.0-stack_w)*dive_air
		rig.position += Basis(Vector3.UP,rig.rotation.y)*Vector3(stack_dir()*STACK_SHIFT*shift_w,STACK_LIFT*roll_w+arc,0)
	update_stick()

## The thigh rises are rigid parts of the pads (see pose()); kept as a hook.
func separate_thigh_rises() -> void:
	pass

## Plays a captured clip over the procedural pose. Mask entries: "spine",
## "arms", "stick_up". Returns false when the clip file is not installed.
func play_mocap(clip_name: String, loop := false, mask: Array = ["spine","arms"], rate := 1.0, duration := -1.0, strength := 1.0) -> bool:
	var data := Mocap.clip(clip_name,self)
	if data.is_empty(): return false
	mocap=data
	mocap_time=0.0
	mocap_loop=loop
	mocap_mask=mask
	mocap_rate=rate
	mocap_end=duration if duration>0 else float(data.length)
	mocap_strength=strength
	mocap_fade=1.0
	return true

func stop_mocap() -> void:
	mocap_fade=0.0

func update_butterfly(_delta: float) -> void:
	butterfly_posed = smoothstep(0.0,1.0,clampf(butterfly,0.0,1.0))

func update_layers(delta: float) -> void:
	if is_inside_tree():
		var world:=global_position
		if last_world!=Vector3.INF and delta>0:
			# Measured in the upright rig frame (the pad-stack roll taken out).
			var local_velocity:Vector3=(rig.global_basis.orthonormalized()*Basis(Vector3.BACK,-stack_roll)).inverse()*((world-last_world)/delta)
			lateral=lerpf(lateral,local_velocity.x,1-exp(-10*delta))
			# Direction of travel for hockey stops (ignores teleports).
			var moved:=(world-last_world)/delta
			moved.y=0
			if moved.length()<30: travel=travel.lerp(moved,1-exp(-15*delta))
		last_world=world
	if not mocap.is_empty():
		mocap_time+=delta*mocap_rate
		if not mocap_loop and mocap_time>=mocap_end-0.3: mocap_fade=0.0
		mocap_weight=move_toward(mocap_weight,mocap_fade,delta*4)
		if mocap_weight<=0 and mocap_fade==0: mocap={}
	raised_stick=mocap_weight*mocap_strength if "stick_up" in mocap_mask and not mocap.is_empty() else move_toward(raised_stick,0,delta*4)
	if goalie and is_inside_tree():
		if idle_data.is_empty() and Mocap.available("Goalkeeper_Idle"): idle_data=Mocap.clip("Goalkeeper_Idle",self)
		idle_time+=delta
		if shuffle_data[0].is_empty() and Mocap.available("Left_Strafe"):
			shuffle_data=[Mocap.clip("Left_Strafe",self),Mocap.clip("Right_Strafe",self)]
		shuffle_weight=move_toward(shuffle_weight,clampf((absf(lateral)-0.25)/1.5,0,1)*(1.0-butterfly_posed),delta*5)
		var data:Dictionary=shuffle_data[0 if lateral>0 else 1]
		if not data.is_empty():
			# Advance the footwork by distance covered so steps match the slide.
			var stride:float=maxf(0.1,data.travel.length()*MOCAP_HIP_HEIGHT/data.length)
			shuffle_time+=delta*absf(lateral)/stride

## Starts a board hop from `a` to `b` (parent space, see board_hop.gd) over the
## board plane x = board_x; the body stays put while this visual travels.
## `carried`: the stick is already up (a fresh player getting off the bench).
func start_hop(a: Vector3, b: Vector3, board_x: float, carried := false) -> void:
	hop_a = a
	hop_b = b
	hop_board_x = board_x
	hop_u = 0.0
	hop_yaw0 = rotation.y
	hop_guard = 1.0 if carried else -1.0
	hop_state = BoardHop.sample(0.0,a,b,board_x)
	position = a

## Board hop hand plant: the board-cap point (rig space) the top hand presses
## on, and how much it is planted (the hop's plant curve, faded to nothing as
## the cap passes out of arm's reach so the hand never floats above it).
func hop_hand_target() -> Vector3:
	return (transform*rig.transform).affine_inverse()*(hop_state.hand as Vector3)

func plant_weight(shoulder: Vector3) -> float:
	if goalie or referee or hop_state.is_empty(): return 0.0
	var w: float = hop_state.get("plant",0.0)
	if w <= 0.0: return 0.0
	var d := shoulder.distance_to(hop_hand_target())
	return w*clampf((PLANT_REACH-d)/PLANT_REACH_FADE,0.0,1.0)

func hopping() -> bool:
	return hop_u >= 0.0 and hop_u < 1.0

## True once a started hop has reached its end (until cancel_hop()).
func hop_finished() -> bool:
	return hop_u >= 1.0

## Ends any hop and puts the visual back on its body.
func cancel_hop() -> void:
	hop_u = -1.0
	hop_state = {}
	position = Vector3.ZERO

func update_hop(delta: float) -> void:
	if hop_u < 0.0: return
	hop_u = minf(hop_u+delta/BoardHop.DURATION,1.0)
	hop_state = BoardHop.sample(hop_u,hop_a,hop_b,hop_board_x)
	position = hop_state.offset
	var f: Vector3 = hop_state.facing
	var yaw := atan2(-f.x,-f.z)
	rotation.y = lerp_angle(hop_yaw0,yaw,BoardHop.turn_weight(hop_u,angle_difference(hop_yaw0,yaw)))
	if hop_u >= 1.0:
		# Landed: stand normally where the hop ended.
		hop_state = {}

## --- Body-check reaction -------------------------------------------------
## take_hit(): the skater staggers for `seconds` - the torso is thrown the way
## the hit pushed him (sharp at first, then recovering) and he sinks a little
## at the knees. hit_stagger runs 1 -> 0 over the reaction.
var hit_stagger := 0.0
var hit_seconds := 0.7
var hit_dir := Vector3.ZERO     # push direction in this node's space (-Z = his front)

func take_hit(local_push: Vector3, seconds: float = 0.7) -> void:
	local_push.y = 0
	hit_dir = local_push.normalized() if local_push.length() > 0.01 else Vector3(0,0,1)
	hit_seconds = maxf(seconds,0.1)
	hit_stagger = 1.0

## Strength of the stagger now: snaps in over the first 15 %, eases back out.
func hit_amount() -> float:
	if hit_stagger <= 0.0: return 0.0
	var t := 1.0-hit_stagger
	return smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.3,1.0,t))

## Torso lean of the stagger, in rig space (the rig is turned PI, so its +Z is
## the skater's front and its +X his left).
func hit_bend() -> Basis:
	var a := hit_amount()
	return Basis(Vector3.BACK,hit_dir.x*0.42*a)*Basis(Vector3.RIGHT,-hit_dir.z*0.34*a)

## Turning, read from the skater's own motion (no caller passes it): the
## centripetal acceleration of his path sets a lean into the turn - hips
## toward the centre over planted skates, legs angled in, boots on their
## edges, chest tipped with them - and in a hard turn at speed the stride
## blends into crossovers (crossover_foot()). lat_acc is the sideways
## acceleration in rig space (+ = turn centre on the rig's +x side).
const LEAN_MAX := 0.42              # rad (24 deg): a hard NHL turn
const TURN_FEET_OUT := 0.25         # m of skate offset (away from the centre) per rad of lean
const CROSS_ACC_START := 3.0        # m/s^2 sideways: crossovers start
const CROSS_ACC_FULL := 6.5         # ... and are full
var lat_acc := 0.0
var turn_lean := 0.0
var cross_w := 0.0
var cross_side := 1.0
var _turn_last_pos := Vector3.INF
var _turn_vel := Vector3.ZERO
func update_turning(delta: float) -> void:
	if goalie or referee or delta <= 0.0 or not is_inside_tree(): return
	var p := global_position
	var lat := 0.0
	var speed := 0.0
	var forward_ok := false
	if _turn_last_pos != Vector3.INF and p.distance_to(_turn_last_pos) < 1.0:
		var v := (p-_turn_last_pos)/delta
		v.y = 0.0
		var prev := _turn_vel
		_turn_vel = _turn_vel.lerp(v,1.0-exp(-18.0*delta))
		speed = _turn_vel.length()
		if speed > 1.0:
			var dir := _turn_vel/speed
			var acc := (_turn_vel-prev)/delta
			var perp := acc-dir*dir.dot(acc)
			var right := rig.global_basis.x
			right.y = 0.0
			lat = clampf(perp.dot(right.normalized()),-15.0,15.0)
			var fwd := rig.global_basis.z
			fwd.y = 0.0
			forward_ok = dir.dot(fwd.normalized()) > 0.5
	else:
		_turn_vel = Vector3.ZERO
	_turn_last_pos = p
	var calm := 1.0-maxf(maxf(seat,cheer),maxf(stand_tall,faceoff_blend()))
	if not hop_state.is_empty(): calm = 0.0
	lat_acc = lerpf(lat_acc,lat*calm,1.0-exp(-6.0*delta))
	turn_lean = lerpf(turn_lean,clampf(atan2(lat_acc,9.81),-LEAN_MAX,LEAN_MAX),1.0-exp(-8.0*delta))
	var want := smoothstep(CROSS_ACC_START,CROSS_ACC_FULL,absf(lat_acc))*(1.0 if forward_ok and speed > 2.5 else 0.0)*push_blend*calm
	# The crossing side only flips once the old crossovers have faded out.
	if cross_w < 0.05 and absf(lat_acc) > 0.5: cross_side = signf(lat_acc)
	if signf(lat_acc) != cross_side: want = 0.0
	cross_w = move_toward(cross_w,want,delta*(3.0 if want > cross_w else 4.0))

## One skate on the crossover cycle (rig space, same phase as the stride):
## the outside skate pushes out, then is lifted, carried forward past the
## inside skate's toe and set down across it; the inside skate plants under
## the inside hip and pushes under the body toward the outside (the
## crossunder), then swings back.
const CROSS_LAND := Vector3(0.05, 0.115, 0.27)    # outside skate set down across (x toward the centre)
const CROSS_PUSH := Vector3(0.40, 0.115, -0.16)   # outside skate's push, out and back
const UNDER_PLANT := Vector3(0.24, 0.115, 0.0)    # inside skate's plant under the inside hip
const UNDER_PUSH := Vector3(0.14, 0.115, -0.14)   # inside skate's push under the body (to the outside)
func crossover_foot(i: int) -> Dictionary:
	var side := 1.0 if i==0 else -1.0
	var outside := side == -cross_side
	var cycle := fposmod(phase/TAU+float(i)*0.5,1.0)
	var foot: Vector3
	var lift := 0.0
	var ext := 0.0
	var pitch := 0.0
	if outside:
		var land := Vector3(-side*CROSS_LAND.x,CROSS_LAND.y,CROSS_LAND.z)
		var push := Vector3(side*CROSS_PUSH.x,CROSS_PUSH.y,CROSS_PUSH.z)
		if cycle < STANCE:
			var u := cycle/STANCE
			ext = smoothstep(0.1,1.0,u)
			foot = land.lerp(push,ext)
			pitch = 0.35*smoothstep(0.75,1.0,u)
		else:
			# Forward first, then across in front of the other skate's toe.
			var u := (cycle-STANCE)/(1.0-STANCE)
			foot = Vector3(lerpf(push.x,land.x,smoothstep(0.35,1.0,u)),push.y,lerpf(push.z,land.z,smoothstep(0.0,0.55,u)))
			lift = sin(PI*u)*0.09
			ext = 1.0-smoothstep(0.0,1.0,u)
			pitch = lerpf(0.35,-0.05,smoothstep(0.0,0.8,u))
	else:
		var plant := Vector3(side*UNDER_PLANT.x,UNDER_PLANT.y,UNDER_PLANT.z)
		var under := Vector3(-side*UNDER_PUSH.x,UNDER_PUSH.y,UNDER_PUSH.z)
		if cycle < STANCE:
			var u := cycle/STANCE
			ext = smoothstep(0.1,1.0,u)
			foot = plant.lerp(under,ext)
		else:
			# Back under the inside hip first (behind the outside skate's
			# heel), then forward to the plant - never through the other boot.
			var u := (cycle-STANCE)/(1.0-STANCE)
			foot = Vector3(lerpf(under.x,plant.x,smoothstep(0.0,0.45,u)),under.y,lerpf(under.z,plant.z,smoothstep(0.4,1.0,u)))
			lift = sin(PI*u)*0.05
			ext = 1.0-smoothstep(0.0,1.0,u)
	foot.y += lift
	return {"ankle":foot,"ext":ext,"lift":lift,"yaw":side*0.10*(1.0 if outside else -0.5),"pitch":pitch,"edge":1.0}

## Starts a stick stroke (StrokeAnim.library()) at time `from_t`, cross-fading
## from whatever the stick and body are doing now.
func play_stroke(kind: String, from_t := 0.0) -> void:
	if goalie or referee or not StrokeAnim.has(kind): return
	# From the skating pose a stroke starts on its own first key (the same
	# pose): no cross-fade needed. Interrupting one, blend from where it is.
	stroke_from = stroke_current()
	stroke_fade = 0.0 if stroke_active() or from_t > 0.0 else 1.0
	stroke_kind = kind
	stroke_t = from_t
	stroke_hold = -1.0
	stroke_charging = false
	# Slap shot / one-timer: the puck is pushed out to where the swing will
	# meet it and waits there on the ice while the stick goes up.
	if StrokeAnim.holds_puck(kind): stroke_spot = contact_point(kind)

## Mid-blade at the moment of release of a stroke, for the current stance.
func contact_point(kind: String) -> Vector3:
	var at := StrokeAnim.release_at(kind)
	var top := stick_grip_base()
	var base_dir := (stick_heel_at(top)-top).normalized()
	var p := StrokeAnim.blade(kind,at,top+StrokeAnim.body(kind,at).grip,base_dir)
	p.y = StrokeAnim.BLADE_Y
	return p

## Ends any stroke (cross-fading back to skating).
func stop_stroke() -> void:
	if stroke_kind == "": return
	stroke_from = stroke_current()
	stroke_fade = 0.0
	stroke_kind = ""
	stroke_hold = -1.0
	stroke_charging = false

## Loaded for a one-timer while the pass is on its way: stick back and up,
## waiting (up to `seconds`) for the puck.
func load_one_timer(seconds := 1.4) -> void:
	if stroke_kind == "one_timer" and stroke_hold >= 0.0: return
	play_stroke("one_timer")
	stroke_hold = StrokeAnim.windup_at("one_timer")
	set_meta("one_timer_wait",seconds)

## The puck leaves the stick now: a stroke of this kind already wound up (a
## CPU shot, the user's held charge, a loaded one-timer) swings through from
## its contact point; otherwise the stroke starts just before contact.
func release_stroke(kind: String) -> void:
	if goalie or referee: return
	if not StrokeAnim.has(kind): kind = "pass"
	var at := StrokeAnim.release_at(kind)
	if stroke_kind == kind and stroke_t <= at+0.02:
		stroke_t = maxf(stroke_t,at-0.03)
		stroke_hold = -1.0
		stroke_charging = false
	else:
		play_stroke(kind,maxf(at-0.05,0.0))

func stroke_active() -> bool:
	return stroke_kind != "" or stroke_fade < 1.0

func deking() -> bool:
	return StrokeAnim.is_deke(stroke_kind)

## The stroke's own pose this instant (no cross-fade): body channels plus
## the blade target (rig space) for the top hand at top_base (the stroke's
## grip offset already applied), or an empty pose when no stroke runs.
func stroke_raw(top_base: Vector3, base_blade: Vector3) -> Dictionary:
	if stroke_kind == "":
		return {"grip":Vector3.ZERO,"turn":0.0,"lean":0.0,"bend":0.0,"hip":Vector3.ZERO,"blade":base_blade}
	var b := StrokeAnim.body(stroke_kind,stroke_t)
	var base_dir := (stick_heel_at(top_base)-top_base).normalized()
	b.blade = StrokeAnim.blade(stroke_kind,stroke_t,top_base,base_dir)
	return b

## Body channels with the cross-fade applied (blade from stroke_out).
func stroke_current() -> Dictionary:
	if stroke_out.is_empty():
		return {"grip":Vector3.ZERO,"turn":0.0,"lean":0.0,"bend":0.0,"hip":Vector3.ZERO,"blade":blade_position}
	return stroke_out.duplicate()

func stroke_body() -> Dictionary:
	var raw := {"grip":Vector3.ZERO,"turn":0.0,"lean":0.0,"bend":0.0,"hip":Vector3.ZERO}
	if stroke_kind != "": raw = StrokeAnim.body(stroke_kind,stroke_t)
	if stroke_fade < 1.0 and not stroke_from.is_empty():
		var w := smoothstep(0.0,1.0,stroke_fade)
		for k in ["grip","turn","lean","bend","hip"]: raw[k] = lerp(stroke_from[k],raw[k],w)
	return raw

## Blade face roll now (rad, + closed toward the target): follows the
## stroke's StrokeAnim.face() curve through a critically damped spring
## (FACE_SPRING rad/s), so an interrupted stroke or a cross-fade never snaps
## the blade - it starts and stops rolling from rest.
var blade_face := 0.0
var blade_face_v := 0.0
const FACE_SPRING := 26.0
func update_stroke(delta: float) -> void:
	if goalie or referee: return
	var face_target := StrokeAnim.face(stroke_kind,stroke_t) if stroke_kind != "" else 0.0
	var w := FACE_SPRING
	# Sub-steps of <= 1/120 s keep the explicit spring stable on a frame hitch.
	var steps := maxi(1,ceili(delta*120.0))
	var h := delta/steps
	for i in range(steps):
		blade_face_v += (w*w*(face_target-blade_face)-2.0*w*blade_face_v)*h
		blade_face += blade_face_v*h
	# The user's held shot: wind up and wait at the top until the release.
	if shot_charge > 0.01 and charge_kind != "":
		if not stroke_charging or stroke_kind != charge_kind:
			play_stroke(charge_kind)
			stroke_charging = true
		stroke_hold = StrokeAnim.windup_at(charge_kind)*clampf(shot_charge*1.6,0.3,1.0)
	elif stroke_charging:
		# Charge let go without a shot (lost the puck): unwind.
		stop_stroke()
	if has_meta("one_timer_wait") and stroke_kind == "one_timer" and stroke_hold >= 0.0:
		var left := float(get_meta("one_timer_wait"))-delta
		set_meta("one_timer_wait",left)
		if left <= 0.0: stop_stroke()
	stroke_fade = minf(1.0,stroke_fade+delta/STROKE_FADE)
	if stroke_kind == "": return
	stroke_t += delta
	if stroke_hold >= 0.0: stroke_t = minf(stroke_t,maxf(stroke_hold,0.0))
	if stroke_t >= StrokeAnim.duration(stroke_kind):
		stroke_kind = ""
		stroke_hold = -1.0

## Where the carried puck is held (world): on the blade, except while a slap
## or one-timer winds up, when it waits on the ice where the swing will meet it.
## The pass coming to him (world position of the puck), or INF when none.
func reach_for(world: Vector3) -> void:
	reach_point = Vector3.INF if world == Vector3.INF or not is_inside_tree() else rig.to_local(world)

func get_puck_world() -> Vector3:
	if stroke_kind != "" and StrokeAnim.holds_puck(stroke_kind) and stroke_t < StrokeAnim.release_at(stroke_kind):
		return rig.to_global(stroke_spot)
	return get_blade_world()

func animate(speed: float, delta: float, turn: float = 0, pushing: bool = true, braking: bool = false) -> void:
	hit_stagger = maxf(0.0,hit_stagger-delta/hit_seconds)
	update_hop(delta)
	if hop_u >= 0.0:
		speed = 0.0
		pushing = false
		braking = false
	update_layers(delta)
	update_butterfly(delta)
	update_turning(delta)
	update_stop(speed,delta,braking)
	brake_turn = move_toward(brake_turn,1.0 if braking and not goalie else 0.0,delta*6)
	shot_follow = maxf(0,shot_follow-delta*3)
	update_stroke(delta)
	var want_stick := desired_stick
	if carrying and not goalie and desired_stick.length() < 0.1 and stroke_kind == "":
		var fast := clampf(speed/8.0,0.0,1.0)
		dribble_t += delta*DRIBBLE_HZ*lerpf(1.0,0.7,fast)
		var amp := DRIBBLE_X*lerpf(1.0,0.55,fast)
		want_stick = Vector2(sin(dribble_t*TAU)*amp,-0.25*fast+0.08*sin(dribble_t*TAU*2.0))
	stick_intent=stick_intent.lerp(want_stick,1-exp(-14*delta))
	blade_position=Vector3(-0.02+butterfly_posed*0.05,0.042,0.60-butterfly_posed*0.04).lerp(Vector3(-stack_dir()*0.23,0.35,0.62),stack_weight()).lerp(splits_blade(),splits_weight()).lerp(POKE_BLADE,float(save_weights.poke)) if goalie else Vector3(-(0.36+stick_intent.x*0.45),0.029,1.05-stick_intent.y*0.26)
	# A pass coming: the blade goes out to meet it (within the stick's reach).
	reach_w = move_toward(reach_w,1.0 if reach_point != Vector3.INF and not goalie else 0.0,delta*6.0)
	if reach_w > 0.0 and reach_point != Vector3.INF:
		var meet := Vector3(clampf(reach_point.x,-0.95,0.25),blade_position.y,clampf(reach_point.z,0.65,1.45))
		blade_position = blade_position.lerp(meet,smoothstep(0.0,1.0,reach_w)*0.85)
	# Stop: the stick reaches out in front for balance.
	if not goalie: blade_position += Vector3(-0.04,0,0.16)*stop_blend()
	# Faceoff: settle into the stance quickly, break out of it a little slower.
	faceoff = move_toward(faceoff,faceoff_target,delta*(4.0 if faceoff_target > faceoff else 3.0))
	var fo_w := faceoff_blend()
	if fo_w > 0.0: blade_position = blade_position.lerp(FACEOFF_BLADE[faceoff_role],fo_w)
	# The draw: poised over the drop, then the winner's sweep or loser's jab.
	if draw_time >= 0.0:
		draw_time += delta
		blade_position += draw_blade_offset()*fo_w
	drop_hand = move_toward(drop_hand,drop_hand_target,delta*(5.0 if drop_hand_target > drop_hand else 2.5))
	# Board hop: lift the stick clear of the boards (blade rises first, so it
	# never sweeps through the dasher on the way up or down).
	stick_carry = float(hop_state.get("carry",0.0)) if not goalie and not referee and not hop_state.is_empty() else 0.0
	# Stood close to the boards (or facing them as the hop starts) the stick on
	# the ice would reach into them: lift it at least as far as that needs.
	if not goalie and not referee and not hop_state.is_empty():
		var need := board_clearance_carry()
		hop_guard = need if hop_guard < 0.0 else move_toward(hop_guard,need,STICK_GUARD_RATE*delta)
		stick_carry = maxf(stick_carry,hop_guard)
	if stick_carry>0.0:
		var up := 1.0-pow(1.0-stick_carry,3.0)
		var carried := carry_blade()
		blade_position = Vector3(lerpf(blade_position.x,carried.x,stick_carry),lerpf(blade_position.y,carried.y,up),lerpf(blade_position.z,carried.z,stick_carry))
	var target := clampf(speed/5.0,0,1) if pushing and not braking and not goalie else 0.0
	# Critically damped spring (not a linear ramp) so starting or easing off a
	# push - including into a hockey stop - never kinks the foot path.
	var substeps := clampi(ceili(delta*120.0),1,24)
	var h := delta/substeps
	for k in range(substeps):
		push_rate += (81.0*(target-push_blend)-18.0*push_rate)*h
		push_blend = clampf(push_blend+push_rate*h,0.0,1.0)
	if push_blend > 0.01:
		phase += delta * TAU * lerpf(0.7,1.25,clampf(speed/10,0,1))
	# Backward skating: restart the C-cut cycle (left skate cuts first) each
	# time it blends in from nothing.
	if back_skate == 0.0 and back_skate_target > 0.0: back_phase = 0.0
	back_skate = move_toward(back_skate,back_skate_target,delta*(5.0 if back_skate_target > back_skate else 2.5))
	if back_skate > 0.0: back_phase += delta*TAU*clampf(speed,0.8,4.0)/BACK_CYCLE
	pose(speed,turn)
	update_spray(speed)

## Eased 0..1 weight of the hockey-stop pose (smootherstep: no velocity or
## acceleration jump as the blend starts or ends).
func stop_blend() -> float:
	if goalie: return 0.0
	var x := clampf(stop_weight,0.0,1.0)
	return x*x*x*(x*(x*6.0-15.0)+10.0)

## Heading of the direction of travel relative to this node's facing
## (radians, 0 = skating forward); 0 when not moving or not in the tree.
func travel_heading() -> float:
	if travel.length() < 0.5 or not is_inside_tree(): return 0.0
	var local:Vector3=global_basis.orthonormalized().inverse()*travel
	return atan2(-local.x,-local.z)

## Starts a hockey stop on a hard deceleration from speed and ends it once the
## skater has (nearly) stopped or eased off; the pose blends in fast and out
## more slowly so the recovery to the normal stance has no pop.
func update_stop(speed: float, delta: float, braking: bool) -> void:
	if delta <= 0.0: return
	var raw := 0.0
	# Clamped so a one-frame impact (boards, a hit) doesn't read as a stop.
	if last_speed >= 0.0: raw = clampf((last_speed-speed)/delta,-30.0,30.0)
	last_speed = speed
	decel = lerpf(decel,raw,1.0-exp(-20.0*delta))
	if goalie or referee:
		stopping = false
		stop_weight = 0.0
		return
	var heading := travel_heading()
	if not stopping and speed > STOP_MIN_SPEED and (braking or decel > STOP_DECEL):
		stopping = true
		stop_timer = 0.0
		# Turn whichever way is shorter from where the body faces now.
		stop_side = 1.0 if absf(wrapf(heading+STOP_ANGLE,-PI,PI)) <= absf(wrapf(heading-STOP_ANGLE,-PI,PI)) else -1.0
		if stop_weight < 0.05: stop_yaw = wrapf(heading+stop_side*STOP_ANGLE,-PI,PI)
	if stopping:
		stop_timer += delta
		stop_yaw = lerp_angle(stop_yaw,heading+stop_side*STOP_ANGLE,1.0-exp(-8.0*delta))
		if speed < 0.6 or (stop_timer > 0.3 and not braking and decel < 2.5):
			stopping = false
	stop_weight = move_toward(stop_weight,1.0 if stopping else 0.0,delta*(3.5 if stopping else 2.5))

## Snow spray off both blades while a stop is scraping, thrown along the
## direction of travel; the lead (travel-side) blade throws the most.
func update_spray(speed: float) -> void:
	if sprays.is_empty() or not is_inside_tree(): return
	var on := stopping and stop_weight > 0.35 and speed > 1.5
	var dir := travel if travel.length() > 0.5 else -global_basis.z
	dir.y = 0
	if dir.length_squared() < 0.0001: dir = Vector3.FORWARD
	dir = dir.normalized()
	var amount := clampf((speed-1.5)/7.0,0.0,1.0)
	for i in range(sprays.size()):
		var lead := (1.0 if i==0 else -1.0) == -stop_side
		sprays[i].global_transform = Transform3D(Basis.looking_at(dir,Vector3.UP),skates[i].global_position+Vector3(0,0.012,0)+dir*0.05)
		sprays[i].spray(on,amount*(1.0 if lead else 0.55),speed)

func set_number(value: String) -> void:
	number=value
	apply_jersey_material()

func set_nameplate(value: String) -> void:
	nameplate_text=value.to_upper()
	apply_jersey_material()

func stick_grip() -> Vector3:
	if goalie:
		# The stick hand stays wide through the drop (clear of the rigid pad's
		# knee end swinging in) and closes in only as the knees land.
		var mid_drop:=sin(PI*butterfly_posed)
		var grip := Vector3(lerpf(-0.36,-0.24,smoothstep(0.6,1.0,butterfly_posed))-0.05*mid_drop+posed_drop.x,0.60-butterfly_posed*0.12,0.49+0.06*mid_drop)
		# Splits: the stick hand comes down with the hips so the paddle lies
		# along the ice in front of the pads instead of standing up.
		var split_w := minf(float(save_weights.splits_left)+float(save_weights.splits_right),1.0)
		if split_w > 0.0: grip = grip.lerp(Vector3(-0.42+posed_drop.x,SPLITS_GRIP_Y,0.52),split_w)
		var stack_w := stack_weight()
		if stack_w > 0.0: grip = grip.lerp(reach(shoulder_of(1),stack_hand(-1.0)),stack_w)
		# Poke check: the stick hand drives the paddle out along the ice.
		var poke_w: float = save_weights.poke
		if poke_w > 0.0: grip = grip.lerp(reach(shoulder_of(1),POKE_GRIP+Vector3(posed_drop.x,0,0)),poke_w)
		# Shot into the chest: the blocker tucks in beside the catcher.
		var body_w: float = save_weights.body
		if body_w > 0.0: grip = grip.lerp(Vector3(-0.30+posed_drop.x,0.70,0.50),body_w*0.6)
		var block_w: float = save_weights.blocker
		if block_w > 0.0:
			# Blocker save: the stick hand punches out to the puck's line and the
			# paddle follows it.
			var aim := Vector3(clampf(save_target.x,-1.0,-0.28),clampf(save_target.y,0.45,1.45),0.50)
			grip = grip.lerp(reach(shoulder_of(1),aim),block_w)
		return grip
	# Top hand on the knob in front of the top-hand hip: upper arm down, elbow
	# back beside the body, forearm roughly level so the shaft crosses the palm
	# (not held end-on like a torch). Rides with the shoulders as the skater
	# crouches, and moves with stickhandling and shots.
	var grip := stick_grip_base()+stroke_grip
	# Stop: hands come down with the hips and push the stick out front.
	grip += Vector3(0,-0.10,0.06)*stop_blend()
	# Faceoff: the top hand comes down and forward so the shaft lies low.
	grip += Vector3(0.04,-0.08,0.08)*faceoff_blend()*(1.0 if faceoff_role==0 else 0.5)
	# Board hop: the knob comes down to the hip as the stick is carried.
	if stick_carry>0.0: grip = grip.lerp(carry_knob(),stick_carry)
	# Bench: knob held up in front of the chin, stick leaning back against him.
	if seat>0.0: grip = grip.lerp(seat_knob(),seat)
	# Pulling the stick in never drives the top hand into the hip pads.
	grip.z = maxf(grip.z,shoulder_of(0).z+0.15)
	# The top hand holds the stick in front of the jersey, never inside it.
	return clear_hand(grip,0.075)

## Top hand on the skating stick, before any stroke moves it.
func stick_grip_base() -> Vector3:
	return shoulder_of(0)+Vector3(-0.11-stick_intent.x*0.20,-0.235,0.15-stick_intent.y*0.05)

## Stroke offset of the top hand this frame (set in pose_stroke_blade()).
var stroke_grip := Vector3.ZERO
## Puts the stick where the stroke wants it: the top hand moves by the
## stroke's grip offset and the blade goes to the stroke's target at the
## stick's full length (StrokeAnim.blade()), cross-faded from the pose the
## stroke interrupted. Runs after the torso is posed (the hands ride it).
func pose_stroke_blade(sb: Dictionary) -> void:
	stroke_grip = sb.get("grip",Vector3.ZERO)
	var top := stick_grip()
	var raw := stroke_raw(top,blade_position)
	var out := raw.duplicate()
	if stroke_fade < 1.0 and not stroke_from.is_empty():
		var w := smoothstep(0.0,1.0,stroke_fade)
		out.blade = (stroke_from.blade as Vector3).lerp(raw.blade,w)
	for k in ["grip","turn","lean","bend","hip"]: out[k] = sb.get(k,raw[k])
	stroke_grip = out.grip
	blade_position = out.blade
	blade_position.y = maxf(blade_position.y,StrokeAnim.BLADE_Y)
	stroke_out = out

func seat_knob() -> Vector3:
	return shoulder_of(0)+SEAT_KNOB

## Bench stick: blade on the floor (local y 0.07: the rubber floor is 4 cm
## up) straight in front, one stick length from the knob.
func seat_blade() -> Vector3:
	var knob := seat_knob()
	return Vector3(knob.x+0.04,0.07,knob.z+SEAT_BLADE_AHEAD)

## Knob end of the stick shaft (past the top hand), in the shaft's parent
## space: lets tests check the seated stick stands above the helmet.
func stick_knob_end() -> Vector3:
	return stick_shaft.position+stick_shaft.basis.y.normalized()*stick_shaft.scale.y*0.5

## Bench figures (arena_benches.gd): pose the seated/cheering stance without
## the skating layers. Cheap enough to call only when the inputs change.
func pose_seated() -> void:
	stick_intent = Vector2.ZERO
	desired_stick = Vector2.ZERO
	blade_position = Vector3(-0.36,0.029,1.05).lerp(seat_blade(),seat)
	# Getting up to go out on a line change: stick comes up as for the hop.
	if stick_carry>0.0: blade_position = blade_position.lerp(carry_blade(),stick_carry)
	raised_stick = cheer if seat_stick else 0.0
	pose(0,0)

## One skate's place in the bench walk cycle: `along` (metres along the
## direction of travel from under the hip), `lift` (blade height above the
## floor) and `load` (1 while it carries the weight, eased at the hand-overs).
## Planted, it slides back exactly as fast as the body moves forward, so it
## stays put on the floor; in the swing it comes through low and lands ahead.
static func walk_step(phase: float, i: int) -> Dictionary:
	var c := fposmod(phase/TAU+float(i)*0.5,1.0)
	var half := WALK_CYCLE*WALK_STANCE*0.5
	if c < WALK_STANCE:
		var u := c/WALK_STANCE
		# Weight comes on just after the plant and goes as the other lands.
		var load := smoothstep(0.0,0.2,u)*(1.0-smoothstep(0.8,1.0,u))
		return {"along":lerpf(half,-half,u),"lift":0.0,"load":load,"swing":0.0}
	var w := (c-WALK_STANCE)/(1.0-WALK_STANCE)
	# Swing: the skate leaves and lands at rest on the floor (in the world),
	# so along the body it starts and ends moving back at walking speed.
	var body := WALK_CYCLE*(1.0-WALK_STANCE)
	var along := -half+(2.0*half+body)*smoothstep(0.0,1.0,w)-body*w
	return {"along":along,"lift":WALK_LIFT*sin(PI*w),"load":0.0,"swing":w}

## Board hop: how far the stick must be carried (0..1) so a blade left on the
## ice does not reach into the dasher - the blade's distance past the face of
## the boards on the side the skater is on, with a STICK_BOARD_MARGIN lead-in.
## Checked at the current heading and, ahead of the turn into the boards, at
## the hop's facing (lifted over STICK_LEAD_IN of the hop) so the stick is
## already coming up as the turn swings the blade toward the boards.
const STICK_BOARD_MARGIN := 0.35
const STICK_LEAD_IN := 0.02
const STICK_GUARD_RATE := 3.5
func board_clearance_carry() -> float:
	var need := blade_board_need(transform)
	if hop_u < BoardHop.VAULT_START:
		var f: Vector3 = hop_state.facing
		var ahead := Transform3D(Basis(Vector3.UP,atan2(-f.x,-f.z)),position)
		need = maxf(need,blade_board_need(ahead)*BoardHop.smooth(hop_u/STICK_LEAD_IN))
	return need

func blade_board_need(xf: Transform3D) -> float:
	var mid := hop_board_x-BoardHop.BOARD_DEPTH*0.5
	var side := signf(position.x-mid)
	if side == 0.0: side = 1.0
	var face := mid+side*BoardHop.BOARD_DEPTH*0.5
	var reach := -INF
	# Toe and heel of the blade on the ice, in the body's (parent) space.
	var to_parent := xf*rig.transform
	for k in [-0.5,0.5]:
		var p: Vector3 = to_parent*(blade_position+Vector3(stick_blade_length*k,0,0))
		reach = maxf(reach,(face-p.x)*side)
	return BoardHop.smooth((reach+STICK_BOARD_MARGIN)/STICK_BOARD_MARGIN)

## Board hop carried stick: knob and mid-blade points (rig space).
func carry_knob() -> Vector3:
	return shoulder_of(0)+CARRY_KNOB

func carry_blade() -> Vector3:
	var d := CARRY_DIR.normalized()
	var toe := Vector3(d.x,0,d.z).normalized()
	return carry_knob()+d*CARRY_LENGTH+toe*stick_blade_length*0.48

## Heel of the blade (where the shaft meets it) for a top-hand position.
func stick_heel(top: Vector3) -> Vector3:
	var toe_dir:=stick_toe_dir(top,blade_position)
	toe_dir=stick_toe_dir(top,blade_position-toe_dir*stick_blade_length*0.48)
	return blade_position-toe_dir*stick_blade_length*0.48

## Bottom hand: a point ON the shaft, 27-42 % of the way from the knob to the
## heel (a real grip is two to three hand-widths apart), as low as the arm
## comfortably reaches from this shoulder. The fist closes round the shaft.
const GLOVE_FIST := 0.035
## Shoulder to wrist joint with the elbow just short of locked.
const STICK_ARM_REACH := 0.565
const BOTTOM_REACH := STICK_ARM_REACH+GLOVE_FIST
func bottom_grip(shoulder: Vector3) -> Vector3:
	var top:=stick_grip()
	var heel:=stick_heel(top)
	var best:=top.lerp(heel,0.27)
	for k in range(21):
		var t:=lerpf(0.27,0.42,k/20.0)
		var p:=top.lerp(heel,t)
		if shoulder.distance_to(p)<=BOTTOM_REACH: best=p
	return best

## Heel of the stick blade for a stick held at `top` (rig space): the blade
## lies flat on the ice in the shaft's plane, running on from the heel in the
## direction the shaft leans (away from the hands), as on a real stick.
## blade_position (the puck pocket, used by gameplay) stays mid-blade. A
## goalie stick is rigid: a raised blocker lifts it instead of stretching it.
func stick_heel_at(top: Vector3) -> Vector3:
	var toe_dir:=stick_toe_dir(top,blade_position)
	toe_dir=stick_toe_dir(top,blade_position-toe_dir*stick_blade_length*0.48)
	var bottom:=blade_position-toe_dir*stick_blade_length*0.48
	if goalie: bottom = top+(bottom-top).limit_length(GOALIE_STICK_REACH)
	return bottom

var face_sign := 1.0
func update_stick() -> void:
	var top:=stick_grip()
	var bottom:=stick_heel_at(top)
	var toe_dir:=stick_toe_dir(top,blade_position)
	toe_dir=stick_toe_dir(top,blade_position-toe_dir*stick_blade_length*0.48)
	if raised_stick>0.01:
		# Celebration: the stick goes up with the top hand, blade high.
		var hand:Vector3=posed_wrists[1]
		var lift:=((hand-posed_elbows[1]).normalized()+Vector3(0,1.6,0)).normalized()
		top=top.lerp(hand-lift*0.12,raised_stick)
		bottom=bottom.lerp(hand+lift*1.30,raised_stick)
	var flat:=Basis(toe_dir,Vector3.UP,toe_dir.cross(Vector3.UP))
	var blade_xf:=Transform3D()
	if not goalie:
		# Skater stick: the blade (with its hosel) is placed first; the shaft
		# runs from the top of the hosel to the knob, so blade and shaft join
		# in one tapered piece instead of meeting at a corner.
		var lift_dir:=(top-bottom).normalized()
		# A blade lifted off the ice by a stroke (follow-through, slap windup)
		# turns with the shaft instead of staying flat.
		var stroke_lift := smoothstep(0.06,0.6,blade_position.y)*0.7
		var blade_basis:=flat.slerp(Basis(Quaternion(Vector3.UP,lift_dir)).orthonormalized(),maxf(maxf(raised_stick,stick_carry),stroke_lift))
		# Wrist roll: turn the blade about its own length (heel fixed) by
		# blade_face; + closes it toward rig forward whichever hand shoots.
		if absf(blade_face)>0.0001:
			face_sign=1.0 if blade_basis.z.z>=0.0 else -1.0
			blade_basis=blade_basis.rotated(blade_basis.x.normalized(),blade_face*face_sign)
		blade_xf=Transform3D(blade_basis,bottom+blade_basis*Vector3(stick_blade_length*0.48,0,0))
		bottom=blade_xf*StickModel.hosel_top(stick_blade_length)
	var axis:=top-bottom
	stick_shaft.position=(top+bottom)*0.5
	stick_shaft.basis=Basis(Quaternion(Vector3.UP,axis.normalized()))
	if not goalie:
		# Wide faces of the shaft lie in the blade's plane (as on a real stick).
		var up_:=axis.normalized()
		var n_:=flat.z-up_*up_.dot(flat.z)
		if n_.length_squared()>0.0001:
			n_=n_.normalized()
			# The shaft rolls with the wrists (blade_face) about its own axis.
			if absf(blade_face)>0.0001: n_=n_.rotated(up_,blade_face*face_sign)
			stick_shaft.basis=Basis(up_.cross(n_),up_,n_)
	# A goalie's hand sits at the top of the paddle; the shaft runs on past it.
	var beyond:=0.42 if goalie else 0.06
	if not goalie and seat>0.0:
		# Bench: the hand is round the shaft, the rest of the stick runs on
		# past it to the knob (full stick length from the heel).
		var held:=seat*(1.0-raised_stick)*(1.0-stick_carry)
		beyond=lerpf(beyond,maxf(beyond,SEAT_STICK_LENGTH-axis.length()),held)
	stick_shaft.scale=Vector3(1,axis.length()+beyond,1)
	stick_shaft.position+=axis.normalized()*beyond*0.5
	if goalie:
		var paddle_top:Vector3=bottom.lerp(top,0.97)
		goalie_paddle.position=(bottom+paddle_top)*0.5
		goalie_paddle.basis=stick_shaft.basis
		goalie_paddle.scale=Vector3(1,bottom.distance_to(paddle_top),1)
	if goalie:
		stick_blade.basis=flat.slerp(stick_shaft.basis.orthonormalized(),maxf(raised_stick,stick_carry))
		stick_blade.position=bottom+stick_blade.basis*Vector3(stick_blade_length*0.48,0,0)
	else:
		stick_blade.transform=blade_xf
	grip_tape.position=top+axis.normalized()*maxf(beyond-0.06,0.0)
	if goalie_stick_mesh!=null:
		# Rigid stick: heel at the proxy blade's heel, shaft up the proxy shaft,
		# blade turned toward the proxy blade's toe.
		var up_s:=axis.normalized()
		var toe_w:Vector3=stick_blade.basis*Vector3.RIGHT
		var x_s:=(toe_w-up_s*up_s.dot(toe_w)).normalized()
		goalie_stick_mesh.transform=Transform3D(Basis(x_s,up_s,x_s.cross(up_s))*GOALIE_STICK_SCALE,bottom)
		grip_tape.visible=false
	grip_tape.basis=stick_shaft.basis

## Axis of a skate's ankle cuff: the shin direction, but a stiff boot only
## flexes so far from the foot's own up axis (CUFF_FLEX), like a real skate.
const CUFF_FLEX := 0.52
func cuff_axis(i: int, knee: Vector3, ankle: Vector3) -> Vector3:
	var shin:=(knee-ankle).normalized()
	if skates.size()<=i: return shin
	var foot_up:Vector3=Basis.from_euler(skates[i].rotation).y
	var angle:=foot_up.angle_to(shin)
	if angle<=CUFF_FLEX: return shin
	return foot_up.slerp(shin,CUFF_FLEX/angle).normalized()

## Horizontal direction from the shaft's heel to the toe: the shaft's lean,
## projected on the ice. Falls back to the player's side if the shaft is upright.
func stick_toe_dir(top: Vector3, heel: Vector3) -> Vector3:
	# A goalie's stick lies across the crease in front of the skates.
	if goalie: return Vector3.RIGHT
	var d:=heel-top
	d.y=0
	if d.length()<0.05:
		d=Vector3(-1,0,0.4)
	return d.normalized()

func get_blade_world() -> Vector3:
	return rig.to_global(blade_position)

func get_goalie_gear() -> Dictionary:
	# Actor-local transforms: the physical and visible gear share one source.
	var frame:=transform*rig.transform
	return {
		"Mask":{"transform":frame*helmet.transform,"size":Vector3(0.24,0.30,0.29),"zone":"mask","bounce":0.30},
		"Torso":{"transform":frame*torso_pose,"size":Vector3(0.56,0.59,0.33),"zone":"body","bounce":0.08},
		"PadLeft":{"transform":frame*pads[0].transform*pad_box()[0],"size":pad_box()[1],"zone":"pad","bounce":0.20},
		"PadRight":{"transform":frame*pads[1].transform*pad_box()[0],"size":pad_box()[1],"zone":"pad","bounce":0.20},
		"Catcher":{"transform":frame*goalie_gloves[0].transform,"size":Vector3(0.26,0.40,0.10),"zone":"catcher","bounce":0.02},
		"Blocker":{"transform":frame*goalie_gloves[1].transform,"size":Vector3(0.205,0.385,0.05),"zone":"blocker","bounce":0.48},
		"GoalieBlade":{"transform":frame*stick_blade.transform,"size":Vector3(0.39,0.08,0.036),"zone":"stick","bounce":0.40},
		"Paddle":{"transform":frame*Transform3D(goalie_paddle.basis.orthonormalized(),goalie_paddle.position),"size":Vector3(0.088,goalie_paddle.scale.y,0.026),"zone":"stick","bounce":0.35},
		# The padded arms between the chest and the gloves: without them a
		# shot just inside the blocker or catcher passed between glove and
		# body (0.36 m gap at the blocker, goalie_gallery "high" cases).
		"UpperArmLeft":arm_box(frame,shoulder_of(0),posed_elbows[0],GOALIE_UPPER_ARM),
		"ForearmLeft":arm_box(frame,posed_elbows[0],posed_wrists[0],GOALIE_FOREARM),
		"UpperArmRight":arm_box(frame,shoulder_of(1),posed_elbows[1],GOALIE_UPPER_ARM),
		"ForearmRight":arm_box(frame,posed_elbows[1],posed_wrists[1],GOALIE_FOREARM),
	}

## Goalie arm save boxes (thickness across the arm, m): chest-protector arms
## are chunky padded tubes.
const GOALIE_UPPER_ARM := 0.15
const GOALIE_FOREARM := 0.13
func arm_box(frame: Transform3D, a: Vector3, b: Vector3, thick: float) -> Dictionary:
	var d := b-a
	var up := d.normalized() if d.length() > 0.01 else Vector3.UP
	var basis_ := Basis(Quaternion(Vector3.UP,up)) if absf(up.dot(Vector3.UP)) < 0.9999 else Basis()
	return {"transform":frame*Transform3D(basis_,(a+b)*0.5),"size":Vector3(thick,maxf(d.length(),0.05),thick),"zone":"arm","bounce":0.10}

func build_player_glove(parent: Node3D) -> void:
	# Thumbs on opposite sides so each hand is a mirror of the other.
	var side := 1.0 if skater_gloves.size()==0 else -1.0
	var mesh: Mesh = glove_part("glove_L" if side>0.0 else "glove_R",kit) if MESH_GLOVE else Gear.skater_glove(kit,side)
	add_mesh(parent,mesh).material_override=Kit.gloves()

## Blender glove ("glove_L"/"glove_R") with its colour masks replaced by the
## same palette as Gear.skater_glove(): black palm leather, red kit, green kit
## roll, blue cuff, white binding. Cached per hand and kit colour.
static func glove_part(part: String, kit_color: Color) -> Mesh:
	var key := part+kit_color.to_html()
	if glove_parts.has(key): return glove_parts[key]
	if not glove_parts.has(part):
		var scene: Node = GloveMeshes.instantiate()
		glove_parts[part] = (scene.find_child(part,true,false) as MeshInstance3D).mesh
		scene.free()
	var src: Mesh = glove_parts[part]
	var palette := {Color(0,0,0):Color("#18232c"),Color(1,0,0):kit_color,Color(0,1,0):kit_color.darkened(0.25),Color(0,0,1):kit_color.lightened(0.08),Color(1,1,1):Color.WHITE}
	var out := ArrayMesh.new()
	for si in range(src.get_surface_count()):
		var arrays := src.surface_get_arrays(si)
		var masks: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var cols := PackedColorArray()
		cols.resize(masks.size())
		for vi in range(masks.size()):
			var m := masks[vi]
			cols[vi] = palette[Color(roundf(m.r),roundf(m.g),roundf(m.b))]
		arrays[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	glove_parts[key] = out
	return out

## Closes glove i round the stick at the wrist: cuff (+Y) back along the
## forearm toward the elbow, shaft through the fist along local X, back of
## the hand (+Z) facing away from the body.
## Hole through the closed fist (glove space): the shaft runs through it.
const GLOVE_HOLE := Vector3(0,-0.035,-0.005)
## Thumb side (local x sign) of each glove mesh: left hand +1, right hand -1.
const GLOVE_THUMB := [1.0,-1.0]
func fit_glove(i: int, wrist: Vector3, elbow: Vector3, grip_point := Vector3.INF) -> void:
	var up := (elbow-wrist).normalized()
	var shaft := (stick_grip()-stick_heel(stick_grip())).normalized()
	# A hand planted on the board cap (board hop) lies along the boards.
	if i==0 and hand_plant>0.0: shaft=shaft.lerp(Vector3.RIGHT if shaft.x>=0.0 else Vector3.LEFT,hand_plant).normalized()
	var x: Vector3
	if grip_point==Vector3.INF:
		x = shaft-up*up.dot(shaft)
		if x.length_squared() < 0.0001: x = up.cross(Vector3.BACK)
		x = x.normalized()
	else:
		# The shaft runs diagonally across the palm (real grips are not square
		# to the forearm): split the difference between the forearm-square
		# fist and the shaft (40 % of the way), so the cuff stays on the forearm and the stick
		# still lies in the fingers.
		var square := shaft-up*up.dot(shaft)
		square = square.normalized() if square.length_squared()>0.0001 else up.cross(Vector3.BACK).normalized()
		x = square.slerp(shaft if shaft.dot(square)>0.0 else -shaft,0.4).normalized()
		up = (up-x*x.dot(up))
		up = up.normalized() if up.length_squared()>0.0001 else x.cross(Vector3.BACK).normalized()
	var z := x.cross(up)
	if grip_point==Vector3.INF:
		var away := wrist-torso_pose.origin
		if z.dot(away) < 0.0:
			x = -x
			z = -z
	else:
		# On the stick both thumbs point DOWN the shaft toward the blade (the
		# top hand wraps over the knob, thumb along the shaft, never on top of
		# the butt end). Glove i has its thumb on local +x * GLOVE_THUMB[i].
		var toward_blade := -shaft
		if (x*GLOVE_THUMB[i]).dot(toward_blade) < 0.0:
			x = -x
			z = -z
	var basis_ := Basis(x,up,z)
	# Seat the fist on the shaft: the hole through the fingers is on the grip point.
	var origin := wrist if grip_point==Vector3.INF else grip_point-basis_*GLOVE_HOLE
	skater_gloves[i].transform = Transform3D(basis_,origin)

## Neck guard top ring relative to the posed head joint, and its half-width /
## half-depth (the scanned neck stump is ~0.069 wide and reaches z 0.14).
const NECK_GUARD_TOP := Vector3(0,-0.066,0.006)
const NECK_GUARD_RADII := Vector2(0.086,0.108)
const SLEEVE_ROWS := 14
const SLEEVE_SIDES := 22
## Neck guard: a padded collar tube from inside the jersey neckline up under
## the jaw, following the posed torso and head.
func update_neck_guard() -> void:
	var bottom: Vector3 = shirt.transform*Vector3(0,1.47,0.006)
	# The top ring sits level under the jaw in head space (the head stays
	# upright while the torso leans) and is wide enough to swallow the scanned
	# head's neck stump, whose ragged lower edge would otherwise poke through.
	var top: Vector3 = posed_head+NECK_GUARD_TOP
	var old:Array=neck_guard.get_meta("pose",[])
	if old.size()==2 and bottom.is_equal_approx(old[0]) and top.is_equal_approx(old[1]):return
	neck_guard.set_meta("pose",[bottom,top])
	var bx: Vector3 = shirt.transform.basis.x.normalized()
	var bz: Vector3 = shirt.transform.basis.z.normalized()
	const SIDES:=28
	const ROWS:=8
	var rings:=[]
	for r in range(ROWS+1):
		var t:=float(r)/ROWS
		var e:=smoothstep(0.0,1.0,t)
		# Flares into the collar, snug round the neck, then the head-space ring.
		var pinch:=1.0-0.04*sin(PI*t)
		var ring:=[]
		for k in range(SIDES):
			var a:=TAU*k/SIDES
			var low:=bottom+(bx*cos(a)*0.105+bz*sin(a)*0.097)
			var high:=top+Vector3(cos(a)*NECK_GUARD_RADII.x,0.0,sin(a)*NECK_GUARD_RADII.y)
			var c:=bottom.lerp(top,t)
			ring.append(c+(low.lerp(high,e)-bottom.lerp(top,e))*pinch)
		rings.append(ring)
	# Rolled top edge turned inward so the rim reads as padded, not a cut tube.
	var rim:=[]
	for k in range(SIDES):
		var p: Vector3 = rings[ROWS][k]
		rim.append(top+(p-top)*0.86+Vector3(0,0.006,0))
	rings.append(rim)
	var verts:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for ring in rings:
		for p in ring: verts.append(p)
	for r in range(rings.size()-1):
		for k in range(SIDES):
			var k1:=(k+1)%SIDES
			var i0:=r*SIDES+k
			var i1:=r*SIDES+k1
			var i2:=(r+1)*SIDES+k
			var i3:=(r+1)*SIDES+k1
			indices.append_array([i0,i3,i2,i0,i1,i3])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_INDEX]=indices
	var st:=SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	var mesh:ArrayMesh=neck_guard.mesh
	mesh.clear_surfaces()
	st.commit(mesh)

func update_cloth_sleeve(instance: MeshInstance3D, shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> void:
	# A continuous curved cloth envelope follows the exact arm IK targets.
	var old:Array=instance.get_meta("arm_pose",[])
	if old.size()==3 and shoulder.is_equal_approx(old[0]) and elbow.is_equal_approx(old[1]) and wrist.is_equal_approx(old[2]):return
	instance.set_meta("arm_pose",[shoulder,elbow,wrist])
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var rows:=SLEEVE_ROWS
	var cols:=SLEEVE_SIDES
	# Bend direction at the elbow: the sleeve bunches on the inside of the bend.
	var bend_dir:=(elbow-(shoulder+wrist)*0.5)
	var bent:=clampf(bend_dir.length()/0.12,0.0,1.0)
	bend_dir=bend_dir.normalized() if bend_dir.length()>0.001 else Vector3.ZERO
	var across:=Vector3.ZERO
	var tuck:=(torso_pose.origin+Vector3(0,0.20,0)-shoulder)
	tuck=tuck.normalized()*0.035 if tuck.length()>0.001 else Vector3.ZERO
	# Path: straight upper arm and forearm joined by a short rounded elbow
	# (not one long curve, which read as a bent noodle).
	var l1:=shoulder.distance_to(elbow)
	var l2:=elbow.distance_to(wrist)
	var d1:=(elbow-shoulder)/maxf(l1,0.001)
	var d2:=(wrist-elbow)/maxf(l2,0.001)
	var fillet:=minf(0.055,minf(l1,l2)*0.4)
	var total:=l1+l2
	var elbow_t:=l1/maxf(total,0.001)
	for row in range(rows+1):
		var t:=float(row)/rows
		var arc:=t*total
		var center:Vector3
		var axis:Vector3
		if arc<l1-fillet:
			center=shoulder+d1*arc
			axis=d1
		elif arc>l1+fillet:
			center=elbow+d2*(arc-l1)
			axis=d2
		else:
			var q:=(arc-(l1-fillet))/(2.0*fillet)
			var p0:=elbow-d1*fillet
			var p2:=elbow+d2*fillet
			center=(1-q)*(1-q)*p0+2*(1-q)*q*elbow+q*q*p2
			axis=(2*(1-q)*(elbow-p0)+2*q*(p2-elbow)).normalized()
		# The armhole starts in under the shoulder pad, so the sleeve grows out
		# of the sweater instead of butting against it.
		center+=tuck*(1.0-smoothstep(0.0,0.16,t))
		# Parallel-transport the ring frame so the sleeve never twists.
		if row==0:
			across=axis.cross(Vector3.FORWARD).normalized()
			if across.length_squared()<0.01:across=axis.cross(Vector3.RIGHT).normalized()
		else:
			across=(across-axis*across.dot(axis)).normalized()
		var depth:=axis.cross(across).normalized()
		# Sleeve over shoulder cap, upper arm, elbow pad and forearm: it flares
		# into the armhole, follows the arm and ends loose inside the glove cuff.
		var u:=t/maxf(elbow_t,0.01) if t<=elbow_t else 1.0+(t-elbow_t)/maxf(1.0-elbow_t,0.01)
		var radius_:float
		if u<=1.0: radius_=lerpf(0.074,0.060,smoothstep(0.0,0.45,u))
		else: radius_=lerpf(0.058,0.050,u-1.0)
		# Elbow pad under the sleeve.
		radius_+=0.008*exp(-pow((u-1.0)/0.16,2))
		# Arm protector: bulky upper arm and elbow, tapering into the glove cuff.
		if goalie: radius_*=lerpf(1.42,1.16,smoothstep(0.9,1.8,u))
		for column in range(cols+1):
			var angle:=TAU*column/cols
			var radial:Vector3=across*cos(angle)+depth*sin(angle)
			var r:=radius_
			# Folds: rings of creases on the inside of the elbow bend, light
			# lengthwise drape folds elsewhere.
			var inner:=maxf(0.0,-radial.dot(bend_dir))
			r-=0.006*bent*inner*exp(-pow((t-0.5)/0.12,2))*(0.5+0.5*sin(t*70.0))
			r+=0.0025*sin(angle*5.0+t*3.0)*(1.0-exp(-pow((t-0.5)/0.1,2)))
			vertices.append(center+radial*r)
			normals.append(radial)
			uvs.append(Vector2(float(column)/cols,t))
			if row<rows and column<cols:
				var a:=row*(cols+1)+column
				indices.append_array(PackedInt32Array([a,a+cols+1,a+cols+2,a,a+cols+2,a+1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:ArrayMesh=instance.mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
