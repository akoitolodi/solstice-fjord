--!strict
-- SoundCatalog.luau
-- Centralized audio catalog with CustomOverrides slots (for Creator Store / uploaded rbxassetid:// IDs),
-- zero-error built-in DSP-shaped fallbacks, SlotMetadata documentation, and normalized MAX_VOLUME capping.

local SoundCatalog = {}

SoundCatalog.MAX_VOLUME = 0.45

export type SoundPreset = {
	Asset: string,
	Volume: number,
	PlaybackSpeed: number,
	Looped: boolean?,
	PitchRange: { number }?,
	Effects: { { Class: string, Props: { [string]: number } } }?,
}

export type AudioSlotMeta = {
	slot: string,
	description: string,
	kind: "Loop" | "One-Shot",
	suggestedLength: string,
	field: string,
}

SoundCatalog.CustomOverrides = {
	-- Layered spatial ambience loops
	OceanSurfDeep = nil :: string?,
	OceanSurfFoam = nil :: string?,
	WindLow = nil :: string?,
	WindGust = nil :: string?,
	ForestBirdsDay = nil :: string?,
	ForestCricketsNight = nil :: string?,
	RiverRush = nil :: string?,
	WaterfallSplash = nil :: string?,
	CampfireCrackle = nil :: string?,
	-- Calm Day / Night background music loops
	MusicDay = nil :: string?,
	MusicNight = nil :: string?,
	-- Surface footsteps & world activity one-shots
	FootstepGrass = nil :: string?,
	FootstepWood = nil :: string?,
	FootstepStone = nil :: string?,
	FootstepSnow = nil :: string?,
	FootstepSand = nil :: string?,
	SitDown = nil :: string?,
	KayakPaddle = nil :: string?,
	GliderWhoosh = nil :: string?,
	ShutterClick = nil :: string?,
	DiscoveryChime = nil :: string?,
	MenuOpen = nil :: string?,
	MenuClose = nil :: string?,
	UiTap = nil :: string?,
	WaterSplash = nil :: string?,
	FishingBite = nil :: string?,
}

SoundCatalog.SlotMetadata = {
	{ slot = "OceanSurfDeep", description = "Deep rolling coastal ocean surf swell", kind = "Loop", suggestedLength = "30–60s", field = "SoundCatalog.CustomOverrides.OceanSurfDeep" },
	{ slot = "OceanSurfFoam", description = "Bright soft shoreline surf hiss & wave wash", kind = "Loop", suggestedLength = "20–45s", field = "SoundCatalog.CustomOverrides.OceanSurfFoam" },
	{ slot = "WindLow", description = "Warm low alpine & fjord valley breeze bed", kind = "Loop", suggestedLength = "30–60s", field = "SoundCatalog.CustomOverrides.WindLow" },
	{ slot = "WindGust", description = "Intermittent higher mountain ridge wind swell", kind = "Loop", suggestedLength = "20–40s", field = "SoundCatalog.CustomOverrides.WindGust" },
	{ slot = "ForestBirdsDay", description = "Peaceful daytime pine forest songbirds & rustle", kind = "Loop", suggestedLength = "45–90s", field = "SoundCatalog.CustomOverrides.ForestBirdsDay" },
	{ slot = "ForestCricketsNight", description = "Gentle evening & night meadow crickets", kind = "Loop", suggestedLength = "30–60s", field = "SoundCatalog.CustomOverrides.ForestCricketsNight" },
	{ slot = "RiverRush", description = "Steady mid-gorge clear river current flow", kind = "Loop", suggestedLength = "25–45s", field = "SoundCatalog.CustomOverrides.RiverRush" },
	{ slot = "WaterfallSplash", description = "Airy waterfall mist & plunging lagoon cascade", kind = "Loop", suggestedLength = "20–40s", field = "SoundCatalog.CustomOverrides.WaterfallSplash" },
	{ slot = "CampfireCrackle", description = "Cozy hearth & cedar campfire warm crackle", kind = "Loop", suggestedLength = "20–45s", field = "SoundCatalog.CustomOverrides.CampfireCrackle" },
	{ slot = "MusicDay", description = "Warm calm acoustic/piano daytime relaxation theme", kind = "Loop", suggestedLength = "90–180s", field = "SoundCatalog.CustomOverrides.MusicDay" },
	{ slot = "MusicNight", description = "Quiet mellow starlit pad/guitar night theme", kind = "Loop", suggestedLength = "90–180s", field = "SoundCatalog.CustomOverrides.MusicNight" },
	{ slot = "FootstepGrass", description = "Soft meadow grass & pine needle step", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.FootstepGrass" },
	{ slot = "FootstepWood", description = "Warm timber bridge/pier plank footstep", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.FootstepWood" },
	{ slot = "FootstepStone", description = "Crisp granite terrace or pebble trail step", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.FootstepStone" },
	{ slot = "FootstepSnow", description = "Quiet muffled alpine snow crunch", kind = "One-Shot", suggestedLength = "0.2–0.5s", field = "SoundCatalog.CustomOverrides.FootstepSnow" },
	{ slot = "FootstepSand", description = "Soft coastal Golden Cove dry/wet sand step", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.FootstepSand" },
	{ slot = "SitDown", description = "Gentle wooden bench creak / settle cushion", kind = "One-Shot", suggestedLength = "0.4–0.8s", field = "SoundCatalog.CustomOverrides.SitDown" },
	{ slot = "KayakPaddle", description = "Soft rhythmic wooden paddle water dip", kind = "One-Shot", suggestedLength = "0.5–0.9s", field = "SoundCatalog.CustomOverrides.KayakPaddle" },
	{ slot = "GliderWhoosh", description = "Warm airy hang-glider launch & breeze rush", kind = "One-Shot", suggestedLength = "0.8–1.5s", field = "SoundCatalog.CustomOverrides.GliderWhoosh" },
	{ slot = "ShutterClick", description = "Tactile vintage camera shutter click", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.ShutterClick" },
	{ slot = "DiscoveryChime", description = "Warm bell chord on new viewpoint or catch", kind = "One-Shot", suggestedLength = "1.2–2.2s", field = "SoundCatalog.CustomOverrides.DiscoveryChime" },
	{ slot = "MenuOpen", description = "Soft cream paper / wooden drawer menu open", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.MenuOpen" },
	{ slot = "MenuClose", description = "Soft descending drawer / leaf menu close", kind = "One-Shot", suggestedLength = "0.2–0.4s", field = "SoundCatalog.CustomOverrides.MenuClose" },
	{ slot = "UiTap", description = "Warm gentle pebble button tap", kind = "One-Shot", suggestedLength = "0.1–0.2s", field = "SoundCatalog.CustomOverrides.UiTap" },
	{ slot = "WaterSplash", description = "Bobber cast & fish surface splash", kind = "One-Shot", suggestedLength = "0.5–1.0s", field = "SoundCatalog.CustomOverrides.WaterSplash" },
	{ slot = "FishingBite", description = "Friendly water chime when fish nibbles hook", kind = "One-Shot", suggestedLength = "0.5–1.0s", field = "SoundCatalog.CustomOverrides.FishingBite" },
} :: { AudioSlotMeta }

SoundCatalog.Presets = {
	OceanSurfDeep = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.22,
		PlaybackSpeed = 0.22,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = 4.0, MidGain = -5.0, HighGain = -22.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 0.16, Depth = 0.65, Duty = 0.55 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.4, DryLevel = 0, WetLevel = -6 } },
		},
	},
	OceanSurfFoam = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.12,
		PlaybackSpeed = 0.44,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -12.0, MidGain = -2.0, HighGain = -8.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 0.22, Depth = 0.55, Duty = 0.48 } },
		},
	},
	WindLow = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.14,
		PlaybackSpeed = 0.30,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -10.0, MidGain = -2.0, HighGain = -14.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.6, DryLevel = -2, WetLevel = -5 } },
		},
	},
	WindGust = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.16,
		PlaybackSpeed = 0.48,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -14.0, MidGain = 0.0, HighGain = -10.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 3.0, DryLevel = -3, WetLevel = -4 } },
		},
	},
	ForestBirdsDay = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.08,
		PlaybackSpeed = 1.65,
		Looped = false,
		PitchRange = { 1.45, 1.95 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -24.0, MidGain = -2.0, HighGain = -6.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.2, DryLevel = -4, WetLevel = -3 } },
		},
	},
	ForestCricketsNight = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.07,
		PlaybackSpeed = 1.85,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -26.0, MidGain = -8.0, HighGain = 2.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 6.5, Depth = 0.72, Duty = 0.38 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.6, DryLevel = -3, WetLevel = -6 } },
		},
	},
	RiverRush = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.17,
		PlaybackSpeed = 0.46,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -4.0, MidGain = 1.0, HighGain = -10.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.8, DryLevel = 0, WetLevel = -8 } },
		},
	},
	WaterfallSplash = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.19,
		PlaybackSpeed = 0.74,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -10.0, MidGain = 2.0, HighGain = -4.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.4, DryLevel = -1, WetLevel = -5 } },
		},
	},
	CampfireCrackle = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.14,
		PlaybackSpeed = 0.72,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -8.0, MidGain = 2.0, HighGain = 3.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 4.8, Depth = 0.55, Duty = 0.35 } },
		},
	},
	MusicDay = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.14,
		PlaybackSpeed = 0.667,
		Looped = false,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -6.0, MidGain = 1.0, HighGain = -14.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 4.2, DryLevel = -4, WetLevel = -1 } },
		},
	},
	MusicNight = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.13,
		PlaybackSpeed = 0.445,
		Looped = false,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -2.0, MidGain = -2.0, HighGain = -18.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 4.8, DryLevel = -5, WetLevel = -1 } },
		},
	},
	FootstepGrass = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.08,
		PlaybackSpeed = 0.72,
		Looped = false,
		PitchRange = { 0.66, 0.80 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -8.0, MidGain = -4.0, HighGain = -14.0 } },
		},
	},
	FootstepWood = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.10,
		PlaybackSpeed = 0.84,
		Looped = false,
		PitchRange = { 0.78, 0.92 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = 2.0, MidGain = 0.0, HighGain = -10.0 } },
		},
	},
	FootstepStone = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.10,
		PlaybackSpeed = 1.08,
		Looped = false,
		PitchRange = { 0.98, 1.15 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -6.0, MidGain = 1.0, HighGain = -6.0 } },
		},
	},
	FootstepSnow = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.08,
		PlaybackSpeed = 1.35,
		Looped = false,
		PitchRange = { 1.20, 1.48 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -16.0, MidGain = -6.0, HighGain = -12.0 } },
		},
	},
	FootstepSand = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.07,
		PlaybackSpeed = 0.92,
		Looped = false,
		PitchRange = { 0.84, 1.04 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -12.0, MidGain = -4.0, HighGain = -16.0 } },
		},
	},
	SitDown = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.12,
		PlaybackSpeed = 0.68,
		Looped = false,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = 0.0, MidGain = -4.0, HighGain = -14.0 } },
		},
	},
	KayakPaddle = {
		Asset = "rbxasset://sounds/impact_water.mp3",
		Volume = 0.16,
		PlaybackSpeed = 0.78,
		Looped = false,
		PitchRange = { 0.72, 0.88 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -2.0, MidGain = -3.0, HighGain = -8.0 } },
		},
	},
	GliderWhoosh = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.18,
		PlaybackSpeed = 0.82,
		Looped = false,
		PitchRange = { 0.76, 0.92 },
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -10.0, MidGain = 1.0, HighGain = -10.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.8, DryLevel = 0, WetLevel = -6 } },
		},
	},
	DiscoveryChime = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.22,
		PlaybackSpeed = 1.12,
		Looped = false,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -4.0, MidGain = 1.5, HighGain = -5.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.6, DryLevel = -2, WetLevel = -3 } },
		},
	},
	ShutterClick = {
		Asset = "rbxasset://sounds/switch.wav",
		Volume = 0.28,
		PlaybackSpeed = 1.30,
		Looped = false,
	},
	WaterSplash = {
		Asset = "rbxasset://sounds/impact_water.mp3",
		Volume = 0.24,
		PlaybackSpeed = 0.94,
		Looped = false,
		PitchRange = { 0.86, 1.06 },
	},
	FishingBite = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.24,
		PlaybackSpeed = 1.38,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.4, DryLevel = 0, WetLevel = -6 } },
		},
	},
	MenuOpen = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.14,
		PlaybackSpeed = 1.04,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.2, DryLevel = 0, WetLevel = -7 } },
		},
	},
	MenuClose = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.12,
		PlaybackSpeed = 0.84,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.0, DryLevel = 0, WetLevel = -9 } },
		},
	},
	UiTap = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.13,
		PlaybackSpeed = 1.15,
		Looped = false,
	},
}

function SoundCatalog.NormalizeVolume(vol: number): number
	return math.clamp(vol, 0, SoundCatalog.MAX_VOLUME)
end

function SoundCatalog.HasCustomOverride(presetName: string): boolean
	local override = (SoundCatalog.CustomOverrides :: { [string]: string? })[presetName]
	return override ~= nil and override ~= ""
end

function SoundCatalog.ResolveAsset(presetName: string): string
	local override = (SoundCatalog.CustomOverrides :: { [string]: string? })[presetName]
	if override and override ~= "" then
		return override
	end
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	if preset then
		return preset.Asset
	end
	return "rbxasset://sounds/button.wav"
end

function SoundCatalog.CreateSound(presetName: string, parent: Instance): Sound
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	local sound = Instance.new("Sound")
	sound.Name = presetName
	sound.SoundId = SoundCatalog.ResolveAsset(presetName)
	if preset then
		sound.Volume = SoundCatalog.NormalizeVolume(preset.Volume)
		sound.PlaybackSpeed = preset.PlaybackSpeed
		sound.Looped = preset.Looped == true
		if preset.Effects then
			for i, fxDef in ipairs(preset.Effects) do
				local ok, fx = pcall(Instance.new, fxDef.Class)
				if ok and fx then
					fx.Name = fxDef.Class .. "_" .. tostring(i)
					for propName, propVal in pairs(fxDef.Props) do
						pcall(function()
							(fx :: any)[propName] = propVal
						end)
					end
					fx.Parent = sound
				end
			end
		end
	else
		sound.Volume = SoundCatalog.NormalizeVolume(0.15)
	end
	sound.Parent = parent
	return sound
end

function SoundCatalog.PlayOneShot(presetName: string, parent: Instance, volumeScale: number?, pitchOverride: number?): Sound
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	local sound = SoundCatalog.CreateSound(presetName, parent)
	if volumeScale then
		sound.Volume = SoundCatalog.NormalizeVolume(sound.Volume * volumeScale)
	else
		sound.Volume = SoundCatalog.NormalizeVolume(sound.Volume)
	end
	if pitchOverride then
		sound.PlaybackSpeed = pitchOverride
	elseif preset and preset.PitchRange then
		local minP = preset.PitchRange[1]
		local maxP = preset.PitchRange[2]
		sound.PlaybackSpeed = minP + math.random() * (maxP - minP)
	end
	sound.Looped = false
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	return sound
end

return SoundCatalog
