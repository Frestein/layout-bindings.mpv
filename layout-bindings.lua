-- Mirror key bindings for alternate keyboard layouts.
-- SPDX-License-Identifier: GPL-3.0-only

local mp = require("mp")
local mp_options = require("mp.options")

local options = {
	keymap_file = "",
}

mp_options.read_options(options, "layout-bindings")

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

	for index, binding in ipairs(bindings) do
		local section = binding.section or "default"
		local is_inactive = section == "encode" or (binding.priority ~= nil and binding.priority < 0)

		if binding.key and binding.cmd ~= "ignore" and not is_inactive then
			local translated_key = translate_keybinding(binding.key)

			if translated_key then
				local name = "layout_bindings_translated_" .. tostring(index)

				mp.add_key_binding(translated_key, name, function()
					mp.command(binding.cmd)
				end, {
					repeatable = guess_repeatable_command(binding.cmd),
				})
			end
		end
	end
end)
