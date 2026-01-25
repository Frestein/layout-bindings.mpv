-- Thanks https://github.com/zenwarr/mpv-config/blob/master/scripts/russian-layout-bindings.lua
--
--[[
As mpv does not natively support shortcuts independent of the keyboard layout (https://github.com/mpv-player/mpv/issues/351), this script tries to workaround this issue for some limited cases with russian (йцукен) keyboard layout.
Upon startup, it takes currently active bindings from `input-bindings` property and duplicates them for the russian layout.
You can adapt the script for your preferred layout, but it won't (of course) work for layouts sharing unicode characters with the english layout.

Known issues:
- When bindings are defined in `input.conf`, mpv determines by the attached command whether this binding should be repeatable or not.
  But when defining a binding from inside a script, the script should decide whether the binding should be repeatable.
  And mpv does not give any information on whether a binding was detected to be repeatable, so we have no easy way to determine this.
  So this script uses a quick and dirty solution: it just checks if the command has `repeatable` word in it and if it does, it sets the binding to be repeatable.
  And if you define a binding in `input.conf` and you want its translated counterpart to be repeatable too, you should explicitly add `repeatable` prefix to the command (for example: translated shortcut for `. sub-seek 1` is not going to be repeatable while `. repeatable sub-seek 1` is).
]]

local key_mapping = {
	q = "й",
	w = "ц",
	e = "у",
	r = "к",
	t = "е",
	y = "н",
	u = "г",
	i = "ш",
	o = "щ",
	p = "з",
	a = "ф",
	s = "ы",
	d = "в",
	f = "а",
	g = "п",
	h = "р",
	j = "о",
	k = "л",
	l = "д",
	z = "я",
	x = "ч",
	c = "с",
	v = "м",
	b = "и",
	n = "т",
	m = "ь",
	Q = "Й",
	W = "Ц",
	E = "У",
	R = "К",
	T = "Е",
	Y = "Н",
	U = "Г",
	I = "Ш",
	O = "Щ",
	P = "З",
	A = "Ф",
	S = "Ы",
	D = "В",
	F = "А",
	G = "П",
	H = "Р",
	J = "О",
	K = "Л",
	L = "Д",
	Z = "Я",
	X = "Ч",
	C = "С",
	V = "М",
	B = "И",
	N = "Т",
	M = "Ь",
	[","] = "б",
	["."] = "ю",
	["`"] = "ё",
	["["] = "х",
	["]"] = "ъ",
}

local function split(inputstr, sep)
	local result = {}

	for str in string.gmatch(inputstr, "([^" .. sep .. "]+)") do
		table.insert(result, str)
	end

	return result
end

local repeatable_commands = {
	"sub-seek",
	"seek",
	"playlist-next",
	"playlist-prev",
	"add",
	"loadfile",
}
local function guess_repeatable_command(cmd)
	for _, rc in ipairs(repeatable_commands) do
		if string.find(cmd, rc, 1, true) then
			return true
		end
	end

	if string.find(cmd, "repeatable", 1, true) then
		return true
	end

	return false
end

local function translate_keybinding(key)
	local parts = split(key, "+")
	local translated_parts = {}
	local changed = false

	for _, part in ipairs(parts) do
		local mapped = key_mapping[part]
		if mapped then
			table.insert(translated_parts, mapped)
			changed = true
		else
			table.insert(translated_parts, part)
		end
	end

	if changed then
		return table.concat(translated_parts, "+")
	else
		return nil
	end
end

mp.add_timeout(1, function()
	local bindings = mp.get_property_native("input-bindings")

	if not bindings then
		mp.msg.warn("Failed to get input-bindings")
		return
	end

	for _, binding in ipairs(bindings) do
		if binding.key then
			local translated_key = translate_keybinding(binding.key)

			if translated_key then
				local name = binding.name or ("translated_" .. translated_key)

				mp.add_key_binding(translated_key, name, function()
					mp.command(binding.cmd)
				end, {
					repeatable = guess_repeatable_command(binding.cmd),
				})
			end
		end
	end
end)
