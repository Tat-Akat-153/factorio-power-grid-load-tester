local constants = require("scripts.constants")

local power = {}

-- Engine power_usage is energy per tick in joules; all public values are watts.
function power.to_engine(watts)
    return watts / 60
end

function power.from_engine(value)
    return value * 60
end

function power.clamp(value)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    if value < constants.min_w then
        value = constants.min_w
    elseif value > constants.max_w then
        value = constants.max_w
    end
    -- Keep tick values exactly representable enough for save/load and blueprint tags.
    return math.floor(value * 1000 + 0.5) / 1000
end

function power.read_tags(tags)
    if type(tags) ~= "table" then
        return nil
    end
    local value = tags[constants.tag]
    if type(value) == "number" then
        return power.clamp(value)
    end
    return nil
end

function power.apply(entity, watts)
    if not entity or not entity.valid or entity.name ~= constants.entity_name then
        return false
    end
    watts = power.clamp(watts)
    if watts == nil then
        return false
    end
    entity.power_production = 0
    entity.power_usage = power.to_engine(watts)
    -- Two ticks of demand, with a tiny floor for the engine's buffer model.
    -- This permits full 1 TW throughput without masking brownouts for minutes
    -- at low power. The property is writable for electric energy interfaces.
    entity.electric_buffer_size = math.max(1, watts / 30)
    entity.electric_interface_mode = defines.electric_interface_mode.secondary_input
    return true, watts
end

function power.get(entity, records)
    if not entity or not entity.valid then
        return constants.default_w
    end
    local record = records[entity.unit_number]
    if record and type(record.watts) == "number" then
        return record.watts
    end
    local tagged = power.read_tags(entity.tags)
    if tagged then
        return tagged
    end
    local actual = power.from_engine(entity.power_usage)
    if actual > 0.0001 then
        return power.clamp(actual)
    end
    return constants.default_w
end

local units = {
    {suffix = "TW", multiplier = 1e12},
    {suffix = "GW", multiplier = 1e9},
    {suffix = "MW", multiplier = 1e6},
    {suffix = "kW", multiplier = 1e3},
    {suffix = "W", multiplier = 1}
}

function power.format(watts, precise)
    watts = power.clamp(watts) or 0
    if watts == 0 then
        return "0 W"
    end
    local selected = units[#units]
    for _, unit in ipairs(units) do
        if watts >= unit.multiplier then
            selected = unit
            break
        end
    end
    local value = watts / selected.multiplier
    local digits = precise and 3 or (value >= 100 and 0 or value >= 10 and 1 or 2)
    local text = string.format("%." .. digits .. "f", value)
    text = text:gsub("(%..-)0+$", "%1"):gsub("%.$", "")
    return text .. " " .. selected.suffix
end

local function trim_decimal(text)
    if text:find(".", 1, true) then
        text = text:gsub("0+$", ""):gsub("%.$", "")
    end
    return text
end

function power.format_input(watts)
    watts = power.clamp(watts) or 0
    local text = string.format("%.3f", watts)
    return trim_decimal(text) .. "W"
end

function power.convert_input(watts, unit)
    local multipliers = {W = 1, kW = 1e3, MW = 1e6, GW = 1e9, TW = 1e12}
    local divisor = multipliers[unit]
    if not divisor then return power.format_input(watts) end
    -- Fifteen fractional digits preserve the full 0.001 W input resolution
    -- when converting even the smallest value to TW (1e-15 TW).
    return trim_decimal(string.format("%.15f", watts / divisor)) .. unit
end

-- Accepts plain watts, case-insensitive W/kW/MW/GW/TW, and trailing J/s.
-- Commas and spaces are ignored. Bare numbers and unknown suffixes are rejected
-- by parse so the GUI never silently changes a factor-of-1000 input.
function power.parse(input)
    if type(input) == "number" then
        return power.clamp(input)
    end
    if type(input) ~= "string" then
        return nil
    end
    local text = input:gsub(",", ""):gsub("%s+", "")
    if text == "" then
        return nil
    end
    local lower = text:lower()
    local joule_base = lower:match("^(.*)joules/second$") or lower:match("^(.*)j/s$")
    if joule_base then
        lower = joule_base .. "w"
    end
    if lower:match("^[%+%-]?%d*%.?%d+$") then
        -- A bare number is accepted only for zero; nonzero values need a unit
        -- to prevent ambiguous W/kW entries.
        if tonumber(lower) == 0 then
            return 0
        end
        return nil
    end
    local number, suffix = lower:match("^([%+%-]?%d*%.?%d+)([kmgt]?w)$")
    if not number then
        return nil
    end
    number = tonumber(number)
    if not number or number ~= number then
        return nil
    end
    local multipliers = {w = 1, kw = 1e3, mw = 1e6, gw = 1e9, tw = 1e12}
    local watts = number * multipliers[suffix]
    if watts == math.huge or watts == -math.huge then
        return nil
    end
    return power.clamp(watts)
end

-- Log slider: 0 at the left end, a 1 W detent at 1%, then 1 W–1 TW.
function power.from_slider(position)
    position = math.max(0, math.min(1, tonumber(position) or 0))
    if position <= 0 then
        return 0
    elseif position < 0.01 then
        return 1
    end
    local t = (position - 0.01) / 0.99
    return power.clamp(10 ^ (12 * t))
end

function power.to_slider(watts)
    watts = power.clamp(watts) or 0
    if watts < 1 then
        return 0
    end
    return 0.01 + 0.99 * (math.log(watts) / math.log(1e12))
end

function power.network_text(entity)
    if not entity.is_connected_to_electric_network() then
        return {"gui-power-grid-load-tester.network-isolated"}
    end
    local subnetwork = entity.electric_network
    local network = subnetwork and subnetwork.valid and subnetwork.parent_network
    if not network or not network.valid then
        return {"gui-power-grid-load-tester.network-connected"}
    end
    local flow = network.flow_last_tick
    if type(flow) ~= "table" then
        return {"gui-power-grid-load-tester.network-connected"}
    end
    -- flow_last_tick values are joules per tick.
    local demand = power.format((flow.maximum_consumption or 0) * 60, true)
    local satisfaction = math.floor((flow.consumption_satisfaction or 0) * 100 + 0.5)
    return {
        "gui-power-grid-load-tester.network-summary",
        demand,
        tostring(satisfaction)
    }
end

return power
