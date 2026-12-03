-- Mirror key bindings for alternate keyboard layouts.
-- SPDX-License-Identifier: GPL-3.0-only

local mp = require("mp")
local mp_options = require("mp.options")

local options = {
	keymap_file = "",
	debug = false,
}

mp_options.read_options(options, "layout-bindings")

local function log_debug(message)
	if options.debug then
		mp.msg.info(message)
	end
end

local function read_keymap(path)
	local key_mapping = {}

	if path == "" then
		mp.msg.warn("No keymap_file configured; no translated bindings will be created")
		return key_mapping
	end

	local expanded_path = mp.command_native({ "expand-path", path })
	local file = io.open(expanded_path, "r")

	if not file then
		mp.msg.warn("Failed to read keymap file: " .. tostring(expanded_path))
		return key_mapping
	end

	local contents = file:read("*a")
	file:close()

	for line in string.gmatch(contents, "[^\r\n]+") do
		local trimmed = line:match("^%s*(.-)%s*$")
		trimmed = trimmed:gsub("%s+#.*$", "")

		if trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
			local source, target = trimmed:match("^(%S+)%s+(%S+)%s*$")

			if source and target then
				key_mapping[source] = target
			else
				mp.msg.warn("Ignoring invalid keymap line: " .. trimmed)
			end
		end
	end

	return key_mapping
end

local key_mapping = read_keymap(options.keymap_file)

local repeatable_commands = {
	["sub-seek"] = true,
	["seek"] = true,
	["playlist-next"] = true,
	["playlist-prev"] = true,
	["add"] = true,
	["loadfile"] = true,
}

local command_prefixes = {
	["osd-auto"] = true,
	["no-osd"] = true,
	["osd-bar"] = true,
	["osd-msg"] = true,
	["osd-msg-bar"] = true,
	["raw"] = true,
	["expand-properties"] = true,
	["repeatable"] = true,
	["nonrepeatable"] = true,
	["nonscalable"] = true,
	["async"] = true,
	["sync"] = true,
}

local function guess_repeatable_command(cmd)
	local first_command = (cmd or ""):match("^([^;]*)") or ""
	local command_name

	for word in first_command:gmatch("%S+") do
		if word == "nonrepeatable" then
			return false
		end

		if word == "repeatable" then
			return true
		end

		if command_prefixes[word] or word:match("^osd%-") then
			-- keep scanning for another command prefix
		else
			command_name = word
			break
		end
	end

	return command_name ~= nil and repeatable_commands[command_name] == true
end

local function split_key_parts(key)
	local parts = {}

	for part in string.gmatch(key, "([^+]+)") do
		table.insert(parts, part)
	end

	if key == "+" or key:sub(-1) == "+" then
		table.insert(parts, "+")
	end

	return parts
end

local function split_key_sequence(key)
	local parts = {}

	if key == "-" then
		table.insert(parts, "-")
		return parts
	end

	for part in string.gmatch(key, "([^-]+)") do
		table.insert(parts, part)
	end

	if key:sub(-1) == "-" then
		table.insert(parts, "-")
	end

	return parts
end

local function translate_key(key)
	local parts = split_key_parts(key)
	local translated_parts = {}

	for _, part in ipairs(parts) do
		table.insert(translated_parts, key_mapping[part] or part)
	end

	return table.concat(translated_parts, "+")
end

local function translate_keybinding(key)
	local parts = split_key_sequence(key)
	local translated_parts = {}
	local changed = false

	for _, part in ipairs(parts) do
		local translated_part = translate_key(part)

		table.insert(translated_parts, translated_part)

		if translated_part ~= part then
			changed = true
		end
	end

	if changed then
		return table.concat(translated_parts, "-")
	else
		return nil
	end
end

local translated_names = {}
local rescan_pending = false
local applying_rescan = false

local own_owner = mp.get_script_name()
local own_section = "input_" .. own_owner

local function is_own_binding(binding)
	if binding.owner and binding.owner == own_owner then
		return true
	end

	if binding.section and binding.section == own_section then
		return true
	end

	if binding.name and translated_names[binding.name] then
		return true
	end

	return false
end

local function rescan()
	local bindings = mp.get_property_native("input-bindings")

	if not bindings then
		mp.msg.warn("Failed to get input-bindings")
		return
	end

	applying_rescan = true

	for name in pairs(translated_names) do
		mp.remove_key_binding(name)
	end

	translated_names = {}

	local multi_key_first_keys = {}

	for _, binding in ipairs(bindings) do
		local section = binding.section or "default"
		local is_inactive = section == "encode" or (binding.priority ~= nil and binding.priority < 0)

		if not is_own_binding(binding) and binding.key and binding.cmd ~= "ignore" and not is_inactive then
			local translated_key = translate_keybinding(binding.key)

			if translated_key then
				local sequence = split_key_sequence(translated_key)

				if #sequence > 1 then
					multi_key_first_keys[sequence[1]] = true
				end
			end
		end
	end

	local translation_index = 0

	for _, binding in ipairs(bindings) do
		local section = binding.section or "default"
		local is_inactive = section == "encode" or (binding.priority ~= nil and binding.priority < 0)

		if not is_own_binding(binding) and binding.key and binding.cmd ~= "ignore" and not is_inactive then
			local translated_key = translate_keybinding(binding.key)

			if translated_key then
				local sequence = split_key_sequence(translated_key)

				if #sequence > 1 or not multi_key_first_keys[translated_key] then
					translation_index = translation_index + 1

					local name = "layout_bindings_translated_" .. tostring(translation_index)
					local is_repeatable = guess_repeatable_command(binding.cmd)

					translated_names[name] = true

					log_debug(
						"layout-bindings: MIRROR key="
							.. binding.key
							.. " translated_key="
							.. translated_key
							.. " name="
							.. name
							.. " repeatable="
							.. tostring(is_repeatable)
							.. " cmd="
							.. tostring(binding.cmd)
					)

					mp.add_key_binding(translated_key, name, function()
						log_debug(
							"layout-bindings: CALL name="
								.. name
								.. " key="
								.. binding.key
								.. " translated_key="
								.. translated_key
								.. " cmd="
								.. tostring(binding.cmd)
						)
						mp.command(binding.cmd)
					end, {
						repeatable = is_repeatable,
					})
				end
			end
		end
	end

	mp.flush_keybindings()
	applying_rescan = false
end

local function schedule_rescan()
	if rescan_pending or applying_rescan then
		return
	end

	rescan_pending = true

	mp.add_timeout(0, function()
		rescan_pending = false
		rescan()
	end)
end

mp.register_event("script-loaded", schedule_rescan)
mp.register_event("file-loaded", schedule_rescan)
mp.observe_property("input-bindings", "native", schedule_rescan)

schedule_rescan()
