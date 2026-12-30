class_name Sfx
extends RefCounted
## Sound effects synthesized in code the first time each one is played,
## so the project still ships without a single audio file.
##   Sfx.play_at(node, "click")  plays a 3D sound at the node's position.

const RATE := 22050

static var _cache := {}


## Set while a saved game is being put back, so nothing clicks or slams.
static var muted := false


static func play_at(node: Node3D, sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if muted or node == null or not node.is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.94, 1.06)  # never quite the same twice
	player.unit_size = 3.0
	player.max_distance = 25.0
	player.bus = Effects.world_bus()
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP  # heard only with Polish on
	node.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func stream(sound: String) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = _make(sound)
	return _cache[sound]


## Makes the slow sounds (the town's loops, the bell) on a worker thread, so
## the first time one plays nothing stutters. `ready(sound)` says when it's in.
static func prepare(sounds: Array[String]) -> void:
	var todo: Array[String] = []
	for sound in sounds:
		if not _cache.has(sound):
			todo.append(sound)
	if todo.is_empty():
		return
	WorkerThreadPool.add_task(func() -> void:
		var made := {}
		for sound in todo:
			made[sound] = _make(sound)
		_store.call_deferred(made))


static func _store(made: Dictionary) -> void:
	for sound: String in made:
		if not _cache.has(sound):
			_cache[sound] = made[sound]


static func ready(sound: String) -> bool:
	return _cache.has(sound)


static func names() -> Array[String]:
	return ["click", "door_open", "door_close", "drawer", "pickup", "throw", "thud", "chime", "step", "sit", "engine",
		"step_wood", "step_grass", "step_sand", "step_road", "step_stone", "step_water", "step_metal", "knock", "hey",
		"gull", "bell", "horn", "air_brake", "chatter", "busker",
		"zap", "flame", "swing", "clang", "coin", "roar"]


## Sounds made to loop seamlessly (the town's background beds).
const LOOPS := ["chatter", "busker"]


static func _make(sound: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var samples := PackedFloat32Array()
	match sound:
		"click":  # light switch, TV and radio buttons
			samples = _render(0.05, func(t: float) -> float:
				return (sin(TAU * 2200.0 * t) * 0.6 + rng.randf_range(-1, 1) * 0.4) * exp(-t * 120.0))
		"door_open":  # slow wooden creak
			samples = _render(0.6, func(t: float) -> float:
				var f := 140.0 + 60.0 * sin(TAU * 3.0 * t)
				var saw := fmod(t * f, 1.0) * 2.0 - 1.0
				return saw * 0.25 * sin(PI * t / 0.6) + rng.randf_range(-1, 1) * 0.05)
		"door_close":  # short creak, then the latch thud
			samples = _render(0.65, func(t: float) -> float:
				var creak := (fmod(t * 170.0, 1.0) * 2.0 - 1.0) * 0.18 * exp(-t * 4.0)
				var hit := 0.0
				if t > 0.5:
					var h := t - 0.5
					hit = (sin(TAU * 70.0 * h) * 0.6 + rng.randf_range(-1, 1) * 0.25) * exp(-h * 30.0)
				return creak + hit)
		"drawer":  # wood sliding on wood
			samples = _lowpass(_render(0.35, func(t: float) -> float:
				return rng.randf_range(-1, 1) * sin(PI * t / 0.35) * 0.9), 0.08)
		"engine":  # a growly loop; the car bends its pitch with speed
			samples = _lowpass(_render(1.0, func(t: float) -> float:
				var base := fmod(t * 48.0, 1.0) * 2.0 - 1.0
				var second := fmod(t * 96.0 + 0.3, 1.0) * 2.0 - 1.0
				var thump := sin(TAU * 24.0 * t)
				return base * 0.45 + second * 0.25 + thump * 0.3 + rng.randf_range(-1, 1) * 0.12), 0.25)
			var looped := _to_wav(samples)
			looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
			looped.loop_end = samples.size()
			return looped
		"pickup":  # soft rising blip
			samples = _render(0.08, func(t: float) -> float:
				return sin(TAU * (320.0 + 2500.0 * t) * t) * 0.35 * exp(-t * 30.0))
		"throw":  # whoosh
			samples = _lowpass(_render(0.3, func(t: float) -> float:
				return rng.randf_range(-1, 1) * sin(PI * t / 0.3)), 0.25)
		"thud":  # something landing
			samples = _render(0.18, func(t: float) -> float:
				return (sin(TAU * 95.0 * t) * 0.6 + rng.randf_range(-1, 1) * 0.25) * exp(-t * 28.0))
		"chime":  # console accepting a game: two rising notes
			samples = _render(0.7, func(t: float) -> float:
				var a := sin(TAU * 660.0 * t) * exp(-t * 6.0)
				var b := 0.0
				if t > 0.12:
					b = sin(TAU * 990.0 * (t - 0.12)) * exp(-(t - 0.12) * 5.0)
				return (a + b) * 0.3)
		"step":  # footstep on a wooden floor
			samples = _lowpass(_render(0.09, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.7 + sin(TAU * 110.0 * t) * 0.5) * exp(-t * 45.0)), 0.3)
		"step_wood":  # a hollow knock on boards
			samples = _lowpass(_render(0.11, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.55 + sin(TAU * 105.0 * t) * 0.6 + sin(TAU * 230.0 * t) * 0.2) * exp(-t * 40.0)), 0.3)
		"step_grass":  # a soft swish and rustle
			samples = _lowpass(_render(0.16, func(t: float) -> float:
				var swell := sin(PI * minf(t / 0.16, 1.0))
				return rng.randf_range(-1, 1) * swell * (0.55 + 0.45 * absf(sin(TAU * 60.0 * t)))), 0.22)
		"step_sand":  # a dull, gritty crunch
			samples = _lowpass(_render(0.18, func(t: float) -> float:
				var grain := 1.0 if rng.randf() < 0.35 else 0.4
				return rng.randf_range(-1, 1) * grain * exp(-t * 14.0) * minf(t * 60.0, 1.0)), 0.12)
		"step_road":  # a sharp scuff on tarmac
			samples = _lowpass(_render(0.09, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.8 + sin(TAU * 170.0 * t) * 0.25) * exp(-t * 55.0)), 0.55)
		"step_stone":  # a clean tap on concrete
			samples = _render(0.08, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.5 + sin(TAU * 240.0 * t) * 0.4) * exp(-t * 70.0))
		"step_water":  # wading: a splash with a bubble
			samples = _lowpass(_render(0.3, func(t: float) -> float:
				var splash := rng.randf_range(-1, 1) * minf(t * 40.0, 1.0) * exp(-t * 11.0)
				var bubble := sin(TAU * (380.0 + 900.0 * t) * t) * 0.25 * exp(-t * 18.0)
				return splash * 0.8 + bubble), 0.28)
		"step_metal":  # a ladder rung
			samples = _render(0.22, func(t: float) -> float:
				var ring := sin(TAU * 520.0 * t) * 0.3 + sin(TAU * 1340.0 * t) * 0.15
				return (ring + rng.randf_range(-1, 1) * 0.3 * exp(-t * 80.0)) * exp(-t * 16.0))
		"sit":  # chair creak
			samples = _render(0.25, func(t: float) -> float:
				return (fmod(t * 120.0, 1.0) * 2.0 - 1.0) * 0.2 * exp(-t * 9.0))
		"knock":  # three knuckle raps on a wooden door
			samples = _lowpass(_render(0.75, func(t: float) -> float:
				var out := 0.0
				for start: float in [0.0, 0.22, 0.42]:
					var h := t - start
					if h >= 0.0:
						out += (sin(TAU * 150.0 * h) * 0.7 + sin(TAU * 310.0 * h) * 0.25 + rng.randf_range(-1, 1) * 0.35) * exp(-h * 45.0)
				return out * 0.8), 0.35)
		"hey":  # someone whistling to get your attention: up, then down
			samples = _render(0.9, func(t: float) -> float:
				var f := 1500.0 + 700.0 * sin(PI * minf(t / 0.35, 1.0)) if t < 0.4 else 1900.0 - 600.0 * (t - 0.5) / 0.4
				var on := 1.0 if t < 0.38 or t > 0.5 else 0.0
				var fade := minf(t * 30.0, 1.0) * minf((0.9 - t) * 20.0, 1.0)
				return sin(TAU * f * t) * 0.22 * on * fade)
		"gull":  # a herring gull: two falling cries
			samples = _render(1.0, func(t: float) -> float:
				var out := 0.0
				for start: float in [0.0, 0.42]:
					var h := t - start
					if h >= 0.0 and h < 0.34:
						var f := 1900.0 - 1300.0 * h
						var env := sin(PI * h / 0.34)
						out += (sin(TAU * f * h) * 0.5 + sin(TAU * f * 2.0 * h) * 0.2 + rng.randf_range(-1, 1) * 0.12) * env
				return out * 0.5)
		"bell":  # the town hall bell: one strike, ringing out
			samples = _render(3.5, func(t: float) -> float:
				var out := 0.0
				var partials := [[0.5, 0.5, 0.6], [1.0, 1.0, 0.9], [1.19, 0.6, 1.3], [1.5, 0.4, 1.6], [2.0, 0.3, 2.2], [2.74, 0.2, 3.0]]
				for p: Array in partials:
					out += sin(TAU * 330.0 * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
				return out * 0.3 * minf(t * 400.0, 1.0))
		"horn":  # the ferry's deep horn
			samples = _lowpass(_render(2.2, func(t: float) -> float:
				var a := fmod(t * 98.0, 1.0) * 2.0 - 1.0
				var b := fmod(t * 147.0, 1.0) * 2.0 - 1.0
				var env := minf(t * 6.0, 1.0) * minf((2.2 - t) * 4.0, 1.0)
				return (a * 0.5 + b * 0.35) * env), 0.12)
		"air_brake":  # the bus pulling up: a hiss of air
			samples = _render(0.9, func(t: float) -> float:
				return rng.randf_range(-1, 1) * 0.35 * minf(t * 40.0, 1.0) * exp(-t * 3.5))
			var smooth := 0.0  # take the low rumble out: what's left hisses
			for i in samples.size():
				smooth += 0.08 * (samples[i] - smooth)
				samples[i] -= smooth
		"swing":  # a blade through the air
			samples = _lowpass(_render(0.22, func(t: float) -> float:
				return rng.randf_range(-1, 1) * pow(sin(PI * t / 0.22), 2.0) * 1.3), 0.45)
		"clang":  # metal on something hard
			samples = _render(0.35, func(t: float) -> float:
				return (sin(TAU * 1370.0 * t) * 0.35 + sin(TAU * 2210.0 * t) * 0.25 + sin(TAU * 3490.0 * t) * 0.15 + rng.randf_range(-1, 1) * 0.3 * exp(-t * 90.0)) * exp(-t * 16.0))
		"coin":  # two bright taps
			samples = _render(0.22, func(t: float) -> float:
				var late := maxf(0.0, t - 0.06)
				return sin(TAU * 1980.0 * t) * 0.25 * exp(-t * 40.0) + (sin(TAU * 2640.0 * late) * 0.3 * exp(-late * 22.0) if t > 0.06 else 0.0))
		"roar":  # stone grinding on stone, from a very big chest
			samples = _lowpass(_render(1.3, func(t: float) -> float:
				var f := 62.0 - 18.0 * t + 5.0 * sin(TAU * 9.0 * t)
				return ((fmod(t * f, 1.0) * 2.0 - 1.0) * 0.8 + rng.randf_range(-1, 1) * 0.5) * sin(PI * pow(t / 1.3, 0.6))), 0.16)
		"zap":  # energy: a falling buzz
			samples = _render(0.28, func(t: float) -> float:
				var f := 1400.0 * exp(-t * 9.0) + 120.0
				return (sin(TAU * f * t) * 0.35 + rng.randf_range(-1, 1) * 0.12) * exp(-t * 11.0))
		"flame":  # a breath of fire
			samples = _lowpass(_render(0.5, func(t: float) -> float:
				return rng.randf_range(-1, 1) * minf(t * 25.0, 1.0) * exp(-t * 6.0)), 0.14)
		"chatter":  # people talking in the café, a murmur that never says a word
			samples = _chatter(rng)
		"busker":  # a guitar picking through four chords, over and over
			samples = _busker()
		_:
			push_warning("Unknown sound '%s'" % sound)
			samples = _render(0.01, func(_t: float) -> float: return 0.0)
	var wav := _to_wav(samples)
	if sound in LOOPS:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


## Six seconds of several voices: syllables at a talking pace, each a buzz
## through a vowel-ish band, softened so no words come through. The ends
## fade into each other so it loops without a seam.
static func _chatter(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var seconds := 6.0
	var count := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	for voice in 4:
		var pitch := rng.randf_range(110.0, 230.0)
		var t := rng.randf_range(0.0, 0.5)
		while t < seconds:
			var length := rng.randf_range(0.08, 0.22)
			var vowel := rng.randf_range(500.0, 1100.0)
			var start := int(t * RATE)
			var n := int(length * RATE)
			for i in n:
				var k := (start + i) % count  # wraps round: seamless loop
				var h := float(i) / RATE
				var env := sin(PI * h / length)
				var buzz := fmod(h * pitch, 1.0) * 2.0 - 1.0
				out[k] += (buzz * 0.3 + sin(TAU * vowel * h) * 0.25 + rng.randf_range(-1, 1) * 0.08) * env * 0.35
			t += length + rng.randf_range(0.03, 0.12) + (rng.randf_range(0.3, 0.9) if rng.randf() < 0.12 else 0.0)
	return _lowpass(out, 0.18)


## A plucked guitar (Karplus-Strong strings) arpeggiating C, G, Am, F, two
## bars each, 8 seconds in all; the last note dies away into the first.
static func _busker() -> PackedFloat32Array:
	var chords := [[130.81, 164.81, 196.0, 261.63], [98.0, 146.83, 196.0, 246.94], [110.0, 164.81, 220.0, 261.63], [87.31, 130.81, 174.61, 220.0]]
	var seconds := 8.0
	var count := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var beat := 0.25
	var pattern := [0, 2, 1, 3, 2, 1, 3, 2]
	for c in chords.size():
		for b in 8:
			var freq: float = chords[c][pattern[b]]
			var start := int((c * 2.0 + b * beat) * RATE)
			var period := int(RATE / freq)
			var ring := PackedFloat32Array()
			ring.resize(period)
			for i in period:
				ring[i] = rng.randf_range(-1, 1)
			var n := int(1.6 * RATE)
			for i in n:
				var j := i % period
				var nxt := (i + 1) % period
				var value := ring[j]
				ring[j] = 0.497 * (ring[j] + ring[nxt])
				out[(start + i) % count] += value * 0.3
	return _lowpass(out, 0.5)


static func _render(seconds: float, wave: Callable) -> PackedFloat32Array:
	var count := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = wave.call(float(i) / RATE)
	return out


## One-pole low-pass filter: smaller amount = duller sound.
static func _lowpass(samples: PackedFloat32Array, amount: float) -> PackedFloat32Array:
	var previous := 0.0
	for i in samples.size():
		previous += amount * (samples[i] - previous)
		samples[i] = previous
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	for i in samples.size():
		samples[i] = samples[i] / peak * 0.8  # filtering loses volume: bring it back up
	return samples


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
