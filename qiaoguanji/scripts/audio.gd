class_name JarAudio
extends Node

var muted = false
var streams = {}
const RATE = 22050
# Pentatonic scale (C5, D5, E5, G5, A5, C6, D6, E6, G6) for crisp Oriental joy
const PENTA = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51, 1567.98]

func play_sound(kind: String, rarity: int = 0):
	if muted:
		return
	var key = kind + "_" + str(rarity)
	if not streams.has(key):
		streams[key] = synthesize(kind, rarity)
	var player = AudioStreamPlayer.new()
	player.stream = streams[key]
	player.volume_db = -5.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func synthesize(kind: String, rarity: int) -> AudioStreamWAV:
	# [start_freq, duration, osc_type, gain, end_freq, delay]
	var notes: Array = []
	var noise = 0.0
	var noise_duration = 0.0
	var total_sec = 1.4
	match kind:
		"swing":
			notes = [[420, 0.11, "sine", 0.06, 130, 0.0]]
			noise = 0.22
			noise_duration = 0.13
			total_sec = 0.22
		"hit":
			# Punchy low thud + resonant pottery/metal body knock
			notes = [
				[185, 0.14, "triangle", 0.28, 52, 0.0],
				[620, 0.11, "sine", 0.12, 340, 0.0],
				[1120, 0.08, "sine", 0.07, 890, 0.005],
			]
			noise = 0.42
			noise_duration = 0.065
			total_sec = 0.25
		"hit_crystal":
			notes = [
				[220, 0.11, "triangle", 0.20, 75, 0.0],
				[1680, 0.22, "sine", 0.14, 1590, 0.0],
				[2520, 0.18, "sine", 0.08, 2410, 0.01],
			]
			noise = 0.28
			noise_duration = 0.05
			total_sec = 0.30
		"hit_save":
			# Crisp metallic ping when synergy saves hammer durability
			notes = [[1980, 0.24, "sine", 0.13, 2120, 0.0], [2970, 0.18, "sine", 0.07, 3050, 0.02]]
			total_sec = 0.32
		"break":
			notes = [
				[240, 0.26, "saw", 0.18, 48, 0.0],
				[1650, 0.28, "sine", 0.09, 1180, 0.0],
				[2240, 0.26, "sine", 0.08, 1540, 0.025],
				[2920, 0.24, "sine", 0.07, 1980, 0.05],
			]
			noise = 0.62
			noise_duration = 0.42
			total_sec = 0.55
		"coin":
			notes = [
				[1318, 0.09, "triangle", 0.15, 1340, 0.0],
				[1760, 0.22, "sine", 0.16, 1780, 0.065],
				[2637, 0.20, "sine", 0.08, 2637, 0.07],
			]
			total_sec = 0.36
		"buy":
			notes = [[587, 0.09, "triangle", 0.11, 610, 0.0], [880, 0.14, "triangle", 0.11, 880, 0.055]]
			total_sec = 0.26
		"door":
			notes = [[165, 0.12, "triangle", 0.08, 92, 0.0], [330, 0.11, "sine", 0.05, 260, 0.04]]
			noise = 0.06
			noise_duration = 0.09
			total_sec = 0.22
		"wear_perfect":
			# Sparkling jade-chime shimmer for Perfect condition
			notes = [
				[1568, 0.28, "sine", 0.12, 1568, 0.0],
				[2093, 0.34, "sine", 0.11, 2093, 0.06],
				[3136, 0.42, "sine", 0.08, 3136, 0.12],
			]
			total_sec = 0.62
		"wear_damaged":
			# Subtle ceramic dust-crumble crackle
			notes = [[340, 0.11, "triangle", 0.09, 175, 0.0], [220, 0.14, "saw", 0.05, 110, 0.05]]
			noise = 0.20
			noise_duration = 0.12
			total_sec = 0.28
		"synergy":
			# Resonant bronze-chime & guqin pentatonic chord for cabinet combo activation
			notes = [
				[261.6, 0.85, "sine", 0.18, 261.6, 0.0],
				[523.2, 0.72, "triangle", 0.12, 523.2, 0.05],
				[659.2, 0.68, "sine", 0.11, 659.2, 0.11],
				[784.0, 0.65, "sine", 0.12, 784.0, 0.17],
				[1046.5, 0.78, "sine", 0.13, 1046.5, 0.23],
			]
			total_sec = 1.15
		"gameover":
			# Solemn antique bronze bell toll for bankruptcy ending
			notes = [
				[196.0, 1.45, "sine", 0.26, 192.0, 0.0],
				[293.6, 1.15, "triangle", 0.11, 289.0, 0.04],
				[392.0, 0.90, "sine", 0.08, 386.0, 0.08],
				[146.8, 1.35, "sine", 0.20, 144.0, 0.42],
			]
			total_sec = 1.90
		"abyss_reveal":
			notes = [
				[98.0, 0.94, "triangle", 0.18, 92.0, 0.0],
				[144.0, 0.88, "sine", 0.14, 139.0, 0.08],
				[286.0, 0.67, "sine", 0.09, 262.0, 0.15],
				[567.0, 0.52, "sine", 0.05, 518.0, 0.28],
			]
			total_sec = 1.08
		"prismatic_rift":
			# Low bronze chime with gently detuned bell partials.
			notes = [
				[146.83, 0.82, "triangle", 0.22, 144.9, 0.0],
				[381.6, 0.69, "sine", 0.15, 376.4, 0.02],
				[624.4, 0.58, "sine", 0.10, 618.0, 0.06],
				[909.4, 0.43, "sine", 0.06, 896.0, 0.12],
			]
			noise = 0.04
			noise_duration = 0.12
			total_sec = 0.86
		"rare":
			match rarity:
				0:
					notes = [[523.25, 0.18, "triangle", 0.11, 523.25, 0.0]]
					total_sec = 0.28
				1:
					notes = [[523.25, 0.20, "triangle", 0.12, 523.25, 0.0], [659.25, 0.26, "sine", 0.13, 659.25, 0.07]]
					total_sec = 0.42
				2:
					for i in 3:
						notes.append([PENTA[i], 0.30, "triangle", 0.13, PENTA[i], i * 0.075])
					notes.append([PENTA[5], 0.38, "sine", 0.11, PENTA[5], 0.22])
					total_sec = 0.70
				3:
					for i in 4:
						notes.append([PENTA[i + 1], 0.36, "triangle", 0.14, PENTA[i + 1], i * 0.075])
					notes.append([293.66, 0.65, "sine", 0.20, 293.66, 0.0])
					notes.append([PENTA[6], 0.55, "sine", 0.13, PENTA[6], 0.30])
					total_sec = 0.95
				4:
					# Legendary golden bell + shimmering pentatonic arpeggio
					notes.append([130.81, 1.05, "sine", 0.28, 128.0, 0.0])
					notes.append([261.63, 0.95, "triangle", 0.15, 261.63, 0.02])
					for i in 6:
						notes.append([PENTA[i], 0.42, "triangle", 0.13, PENTA[i], 0.06 + i * 0.07])
					notes.append([PENTA[8], 0.72, "sine", 0.14, PENTA[8], 0.50])
					total_sec = 1.35
				5:
					# Mythic soaring fanfare (includes Genesis Godstone) + deep gong swell + double octave shimmer
					notes.append([65.4, 1.55, "sine", 0.36, 55.0, 0.0])
					notes.append([130.81, 1.40, "triangle", 0.19, 130.81, 0.02])
					notes.append([261.63, 1.25, "sine", 0.15, 261.63, 0.05])
					for i in PENTA.size():
						notes.append([PENTA[i], 0.50, "triangle", 0.13, PENTA[i], 0.07 + i * 0.065])
					notes.append([2093.0, 0.90, "sine", 0.14, 2093.0, 0.66])
					noise = 0.22
					noise_duration = 0.40
					total_sec = 1.75
				_:
					# Tier 6 Prismatic Heirloom: 3.4s celestial gong and harp cascade.
					# Act 1: Primordial cosmic gong swell (0.0 - 0.8s)
					notes.append([55.0, 1.95, "sine", 0.36, 49.0, 0.0])
					notes.append([110.0, 1.65, "triangle", 0.18, 110.0, 0.03])
					notes.append([164.81, 1.40, "sine", 0.14, 164.81, 0.06])
					notes.append([329.63, 1.10, "sine", 0.12, 329.63, 0.10])
					# Act 2: Sparkling rising celestial pentatonic harp glissando (0.48 - 1.55s)
					var celestial = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51, 1567.98, 1760.0, 2093.0, 2349.32, 2637.02]
					for i in celestial.size():
						var f = celestial[i]
						var dly = 0.46 + i * 0.068
						notes.append([f, 0.62, "triangle", 0.11, f, dly])
						notes.append([f * 1.5, 0.48, "sine", 0.055, f * 1.5, dly + 0.02])
					# Act 3: Grand resonant rainbow temple chime finale chord (1.42 - 3.35s)
					var chord = [130.81, 261.63, 392.0, 523.25, 659.25, 783.99, 1046.5, 1567.98, 2093.0, 3135.96]
					for j in chord.size():
						var cf = chord[j]
						var amp = 0.16 if j < 3 else (0.11 if j < 7 else 0.075)
						notes.append([cf, 1.85, "sine", amp, cf, 1.40 + j * 0.032])
					noise = 0.28
					noise_duration = 0.55
					total_sec = 3.40

	var count = int(RATE * total_sec)
	var samples = PackedFloat32Array()
	samples.resize(count)
	for note in notes:
		var phase = 0.0
		var start = int(note[5] * RATE)
		var length = int(note[1] * RATE)
		for i in length:
			var t = i / float(maxi(1, length))
			var f = float(note[0]) * pow(float(note[4]) / maxf(1.0, float(note[0])), t)
			phase += TAU * f / RATE
			var wave = sin(phase)
			match note[2]:
				"square": wave = 1.0 if wave > 0.0 else -1.0
				"triangle": wave = 2.0 / PI * asin(wave)
				"saw": wave = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			var attack = minf(1.0, float(i) / 48.0)
			var env = attack * pow(0.002 / maxf(0.005, float(note[3])), t)
			if start + i < count:
				samples[start + i] += wave * float(note[3]) * env
	var previous = 0.0
	for i in mini(count, int(noise_duration * RATE)):
		var value = randf_range(-1.0, 1.0)
		samples[i] += (value - previous) * noise * (1.0 - i / maxf(1.0, noise_duration * RATE)) * 0.52
		previous = value
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
