local function has_key(key)
	for _, binding in ipairs(mp.get_property_native("input-bindings")) do
		if binding.key == key then
			return true
		end
	end

	return false
end

local function own_count()
	local count = 0

	for _, binding in ipairs(mp.get_property_native("input-bindings")) do
		if binding.owner == mp.get_script_name() then
			count = count + 1
		end
	end

	return count
end

mp.add_timeout(0.1, function()
	mp.add_key_binding("x", "late-test-binding", function() end)
end)

mp.add_timeout(1.5, function()
	assert(has_key("q"), "original q binding disappeared")
	assert(has_key("й"), "q did not produce translated й")
	assert(has_key("Ctrl+й"), "Ctrl+q did not produce translated Ctrl+й")
	assert(has_key("п-ц"), "g-w did not produce translated п-ц")
	assert(has_key("Ctrl+ф-и"), "Ctrl+a-b did not produce translated Ctrl+ф-и")
	assert(has_key("ф-и-с"), "a-b-c did not produce translated ф-и-с")
	assert(has_key("ф-й-с"), "a-q-c did not produce translated ф-й-с")
	assert(has_key("ч"), "x did not produce translated ч")
	assert(not has_key("late-test-binding"), "fake key name leaked as key")
	assert(own_count() >= 1, "no own bindings found")

	mp.command("quit")
end)
