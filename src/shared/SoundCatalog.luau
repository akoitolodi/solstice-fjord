--!strict
-- SoundCatalog.luau
-- Built-in rbxasset://sounds/ soundscape catalog shaped with DSP SoundEffects for zero asset permission errors.

local SoundCatalog = {}

export type SoundPreset = {
	Asset: string,
	Volume: number,
	PlaybackSpeed: number,
	Looped: boolean?,
	PitchRange: { number }?,
	Effects: { { Class: string, Props: { [string]: number } } }?,
}

SoundCatalog.CustomOverrides = {
	OceanSurf = nil :: string?,
	RiverRush = nil :: string?,
	AlpineBreeze = nil :: string?,
	CampfireCrackle = nil :: string?,
	DiscoveryChime = nil :: string?,
	ShutterClick = nil :: string?,
	WaterSplash = nil :: string?,
	FishingBite = nil :: string?,
	MenuOpen = nil :: string?,
	MenuClose = nil :: string?,
	UiTap = nil :: string?,
}

SoundCatalog.Presets = {
	OceanSurf = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.24,
		PlaybackSpeed = 0.26,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = 5.0, MidGain = -4.0, HighGain = -18.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 0.18, Depth = 0.62, Duty = 0.55 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.2, DryLevel = 0, WetLevel = -6 } },
		},
	},
	RiverRush = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.22,
		PlaybackSpeed = 0.52,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -3.0, MidGain = 1.5, HighGain = -6.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.8, DryLevel = 0, WetLevel = -8 } },
		},
	},
	AlpineBreeze = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.18,
		PlaybackSpeed = 0.34,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -10.0, MidGain = -1.0, HighGain = -12.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 0.26, Depth = 0.45, Duty = 0.65 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.8, DryLevel = -2, WetLevel = -5 } },
		},
	},
	CampfireCrackle = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.16,
		PlaybackSpeed = 0.72,
		Looped = true,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -8.0, MidGain = 2.0, HighGain = 4.0 } },
			{ Class = "TremoloSoundEffect", Props = { Frequency = 4.8, Depth = 0.55, Duty = 0.35 } },
		},
	},
	DiscoveryChime = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.28,
		PlaybackSpeed = 1.18,
		Looped = false,
		Effects = {
			{ Class = "EqualizerSoundEffect", Props = { LowGain = -4.0, MidGain = 2.0, HighGain = -3.0 } },
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 2.6, DryLevel = -2, WetLevel = -3 } },
		},
	},
	ShutterClick = {
		Asset = "rbxasset://sounds/switch.wav",
		Volume = 0.40,
		PlaybackSpeed = 1.35,
		Looped = false,
	},
	WaterSplash = {
		Asset = "rbxasset://sounds/impact_water.mp3",
		Volume = 0.32,
		PlaybackSpeed = 0.96,
		Looped = false,
		PitchRange = { 0.88, 1.08 },
	},
	FishingBite = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.30,
		PlaybackSpeed = 1.42,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.4, DryLevel = 0, WetLevel = -6 } },
		},
	},
	MenuOpen = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.16,
		PlaybackSpeed = 1.04,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.2, DryLevel = 0, WetLevel = -7 } },
		},
	},
	MenuClose = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.14,
		PlaybackSpeed = 0.84,
		Looped = false,
		Effects = {
			{ Class = "ReverbSoundEffect", Props = { DecayTime = 1.0, DryLevel = 0, WetLevel = -9 } },
		},
	},
	UiTap = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.16,
		PlaybackSpeed = 1.15,
		Looped = false,
	},
}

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
		sound.Volume = preset.Volume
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
	end
	sound.Parent = parent
	return sound
end

function SoundCatalog.PlayOneShot(presetName: string, parent: Instance, volumeScale: number?): Sound
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	local sound = SoundCatalog.CreateSound(presetName, parent)
	if volumeScale then
		sound.Volume = sound.Volume * volumeScale
	end
	if preset and preset.PitchRange then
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
