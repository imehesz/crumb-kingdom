-- What is in each player's belly, per food field. The "Carry" attribute holds the total;
-- food from older saves may be missing here, so the parts can add up to less than the total.
local Belly = {}
local contents = {} -- [player] = { [field name] = amount }

function Belly.load(player, saved) contents[player] = saved or {} end
function Belly.data(player) return contents[player] end
function Belly.remove(player) contents[player] = nil end

function Belly.of(player, field)
	return contents[player] and contents[player][field] or 0
end

function Belly.add(player, field, amount)
	local c = contents[player]
	if c then c[field] = (c[field] or 0) + amount end
end

-- Takes up to `amount` of one food, returns how much there was
function Belly.take(player, field, amount)
	local got = math.min(Belly.of(player, field), amount)
	if got > 0 then
		local left = contents[player][field] - got
		contents[player][field] = if left > 0 then left else nil
	end
	return got
end

-- Drops food until the parts fit in `total`
function Belly.fit(player, total)
	local c = contents[player]
	if not c then return end
	local names, sum = {}, 0
	for name, n in c do table.insert(names, name) sum += n end
	for _, name in names do
		if sum <= total then return end
		sum -= Belly.take(player, name, sum - total)
	end
end

return Belly
