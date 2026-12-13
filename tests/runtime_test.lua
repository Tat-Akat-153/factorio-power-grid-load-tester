-- Headless integration test. This file is excluded from distributable zips.
local T = {}
local power = require("scripts.power")
local constants = require("scripts.constants")
local gui = require("scripts.gui")

local checks = 0
local failures = {}
local function check(condition, message)
    checks = checks + 1
    if not condition then
        failures[#failures + 1] = message
        log("FAIL: " .. message)
    end
end
local function near(a, b, message, tolerance)
    tolerance = tolerance or 0.01
    check(type(a) == "number" and math.abs(a - b) <= tolerance,
        string.format("%s (got %s, expected %s)", message, tostring(a), tostring(b)))
end

local surface
local player
local entities = {}
local phase = 0
local phase_tick = 0
local save_path

local function machine(x, y)
    local e = surface.create_entity{
        name = constants.entity_name,
        position = {x, y},
        force = "player",
        raise_built = true
    }
    check(e and e.valid, "machine created at " .. x .. "," .. y)
    if e then entities[#entities + 1] = e end
    return e
end

local function find_element(root, name)
    if root.name == name then return root end
    for _, child in pairs(root.children) do
        local found = find_element(child, name)
        if found then return found end
    end
    return nil
end

local function click(element)
    remote.call("power_grid_load_tester", "_test_click", {
        player_index = player.index,
        element = element,
        tick = game.tick
    })
end

local function set_input(value)
    local input = find_element(player.gui.screen["pgl-dialog"], constants.gui.power_input)
    input.text = value
    remote.call("power_grid_load_tester", "_test_confirmed", {
        player_index = player.index,
        element = input,
        tick = game.tick
    })
end

local function assert_power(entity, watts, label)
    near(power.from_engine(entity.power_usage), watts, label .. " actual engine watts", 0.05)
    near(remote.call("power_grid_load_tester", "get_power", entity.unit_number) or -1, watts, label .. " stored watts")
    check(entity.power_production == 0, label .. " never produces power")
end

local function build_power_network()
    -- All test machines share one electric island. The interface supplies
    -- enough for the 1 TW assertion without involving solar/daylight.
    local source = surface.create_entity{
        name = "electric-energy-interface",
        position = {-12, 0},
        force = "player",
        raise_built = true
    }
    source.electric_interface_mode = defines.electric_interface_mode.primary_output
    source.power_production = 2e12 / 60
    source.power_usage = 0
    source.electric_buffer_size = 100e9
    source.energy = 100e9
    local poles = {}
    for x = -9, 12, 3 do
        poles[#poles + 1] = surface.create_entity{
            name = "medium-electric-pole",
            position = {x, -2},
            force = "player",
            raise_built = true
        }
    end
    check(source and source.valid and #poles == 8, "test power source and poles exist")
    return source
end

function T.start()
    game.speed = 1
    player = game.players[1]
    surface = player.surface
    if not player.character then
        local character = surface.create_entity{
            name = "character",
            position = {0, 8},
            force = "player"
        }
        if character and character.valid then
            player.set_controller{type = defines.controllers.character, character = character}
        end
    end
    player.teleport({0, 8})
    player.insert{name = "blueprint", count = 1}
    local permission_group = player.permission_group
    if permission_group then
        log("PERMISSIONS energy=" .. tostring(permission_group.allows_action(defines.input_action.set_entity_energy_property)) ..
            " copy=" .. tostring(permission_group.allows_action(defines.input_action.copy_entity_settings)) ..
            " paste=" .. tostring(permission_group.allows_action(defines.input_action.paste_entity_settings)))
    end
    build_power_network()

    -- Parser and formatter edge cases.
    near(power.parse("0"), 0, "parse zero")
    near(power.parse("1 W"), 1, "parse watts")
    near(power.parse("1.21GW"), 1.21e9, "parse GW without space")
    near(power.parse("250 kW"), 250e3, "parse kW")
    near(power.parse("0.5 TW"), 5e11, "parse fractional TW")
    near(power.parse("9999 TW"), 1e12, "over maximum clamps")
    check(power.parse("1.21") == nil, "bare number rejected")
    check(power.parse("abc MW") == nil, "bad suffix rejected")
    check(power.parse("-3 W") == 0, "negative clamps to zero")
    check(power.format(1.21e9) == "1.21 GW", "format GW: " .. power.format(1.21e9))
    check(power.format(1e12) == "1 TW", "format TW")
    check(power.format_input(121e6) == "121000000W", "integer watts input preserves zeros")
    check(power.format_input(123456789.25) == "123456789.25W", "decimal watts input preserves precision")
    check(power.convert_input(1.21e9, "GW") == "1.21GW", "unit conversion preserves value")
    local one_watt_tw = power.convert_input(1, "TW")
    near(power.parse(one_watt_tw) or -1, 1, "1 W to TW conversion round-trip")
    local milli_watt_tw = power.convert_input(0.001, "TW")
    near(power.parse(milli_watt_tw) or -1, 0.001, "0.001 W to TW conversion round-trip")

    local a = machine(0, 0)
    local b = machine(4, 0)
    local c = machine(8, 0)
    if not (a and b and c) then T.finish(false) return end

    -- Remote and native property clamping.
    remote.call("power_grid_load_tester", "set_power", a.unit_number, 1)
    assert_power(a, 1, "1 W")
    remote.call("power_grid_load_tester", "set_power", a.unit_number, 1.21e9)
    assert_power(a, 1.21e9, "1.21 GW")
    remote.call("power_grid_load_tester", "set_power", a.unit_number, 1e12)
    assert_power(a, 1e12, "1 TW")
    a.power_usage = 9e15
    -- watchdog is checked in a later phase.

    -- GUI opens and applies typed input.
    player.selected = a
    gui.ensure_relative(player, a, {})
    local relative = player.gui.relative[constants.gui.relative_root]
    check(relative and relative.valid and relative.visible, "relative launcher visible")
    click(relative["pgl-open-relative"])
    local dialog = player.gui.screen[constants.gui.dialog]
    check(dialog and dialog.valid, "custom dialog opens")
    if dialog and dialog.valid then
        set_input("121 MW")
        assert_power(a, 121e6, "GUI typed 121 MW")
        local slider = find_element(dialog, constants.gui.slider)
        slider.slider_value = power.to_slider(1e9)
        remote.call("power_grid_load_tester", "_test_value_changed", {
            player_index = player.index,
            element = slider,
            tick = game.tick
        })
        assert_power(a, 1e9, "GUI slider 1 GW")
        click(find_element(dialog, constants.gui.zero))
        assert_power(a, 0, "GUI stop button")
        click(find_element(dialog, constants.gui.max))
        assert_power(a, 1e12, "GUI full load")
        click(find_element(dialog, constants.gui.copy))
        player.clear_cursor()
        click(find_element(dialog, constants.gui.close))
        check(not player.gui.screen[constants.gui.dialog], "custom dialog closes")
    end

    -- Direct entity settings copy path.
    remote.call("power_grid_load_tester", "set_power", a.unit_number, 777e6)
    remote.call("power_grid_load_tester", "_test_paste", {
        player_index = player.index,
        source = a,
        destination = b,
        tick = game.tick
    })
    assert_power(b, 777e6, "settings paste")

    -- Clone path.
    local cloned
    local cloned_entities = surface.clone_entities{
        entities = {a},
        destination_offset = {0, 4},
        destination_surface = surface,
        destination_force = "player"
    }
    local clones = surface.find_entities_filtered{
        name = constants.entity_name,
        area = {{-1, 2.5}, {1, 5.5}}
    }
    for _, candidate in pairs(clones) do
        if candidate ~= a and candidate.position.y > 2 then cloned = candidate end
    end
    check(cloned and cloned.valid, "entity clone exists")
    if cloned then
        entities[#entities + 1] = cloned
        assert_power(cloned, 777e6, "clone inherits power")
    end

    -- Blueprint API tags and build path.
    local bp = player.blueprints[1]
    if not bp then
        local inv = player.get_inventory(defines.inventory.character_main)
        for i = 1, #inv do
            local stack = inv[i]
            if stack and stack.valid_for_read and stack.is_blueprint then
                player.cursor_stack.set_stack(stack)
                bp = player.cursor_record
                if bp and bp.valid then break end
            end
        end
    end
    if bp and bp.valid then
        local mapping = bp.create_blueprint{
            surface = surface,
            force = "player",
            area = {{-1, -1}, {1, 1}},
            include_entities = true,
            include_tiles = false
        }
        for index, source in pairs(mapping or {}) do
            if source == a then
                check(bp.get_blueprint_entity_tag(index, constants.tag) == 777e6,
                    "blueprint stores per-entity watts")
            end
        end
        local blueprint_entities = bp.get_blueprint_entities() or {}
        local found_tag = false
        for _, entity_data in ipairs(blueprint_entities) do
            if entity_data.name == constants.entity_name then
                found_tag = found_tag or (entity_data.tags and entity_data.tags[constants.tag] == 777e6)
            end
        end
        check(found_tag, "blueprint serialised tags contain watts")
    else
        log("No blueprint record available; mapping event path tested separately")
    end

    -- Ghost tags survive construction.
    local ghost = surface.create_entity{
        name = "entity-ghost",
        inner_name = constants.entity_name,
        position = {12, 0},
        force = "player",
        tags = {[constants.tag] = 42e6}
    }
    check(ghost and ghost.valid, "ghost with watt tag exists")
    if ghost then
        local revived, entity = ghost.revive{raise_revive = true}
        check(revived and entity and entity.valid, "ghost revives")
        if entity and entity.valid then
            entities[#entities + 1] = entity
            assert_power(entity, 42e6, "ghost tag power")
        end
    end

    -- Deliberately attempt an out-of-range native override after all other
    -- assertions. The periodic watchdog must restore the stored 777 MW.
    a.power_usage = 9e15 / 60
    save_path = "/tmp/factorio-loadtest/integration-save.zip"
    game.auto_save("integration-save")
    phase = 1
    phase_tick = game.tick
    log("PHASE1 complete checks=" .. checks .. " failures=" .. #failures)
end

local function check_network_flow()
    local a = entities[1]
    if not (a and a.valid and a.is_connected_to_electric_network()) then
        check(false, "machine connected to test grid")
        return
    end
    local flow = a.electric_network.parent_network.flow_last_tick
    check(flow ~= nil, "network flow data available")
    if flow then
        local demand_w = flow.maximum_consumption * 60
        local connected_loads = surface.find_entities_filtered{name = constants.entity_name}
        local expected = 0
        for _, load in ipairs(connected_loads) do
            if load.valid and load.is_connected_to_electric_network() then
                expected = expected + power.from_engine(load.power_usage)
            end
        end
        log(string.format("FLOW_TEST demand_W=%.0f expected_W=%.0f production_W=%.0f satisfaction=%.3f secondary_usage=%.3f loads=%d",
            demand_w, expected, flow.maximum_production * 60, flow.consumption_satisfaction,
            flow.secondary_demand_usage or -1, #connected_loads))
        for _, load in ipairs(connected_loads) do
            if load.valid then
                log(string.format("LOAD unit=%d W=%.0f connected=%s energy=%.0f/%d status=%s",
                    load.unit_number, power.from_engine(load.power_usage),
                    tostring(load.is_connected_to_electric_network()), load.energy,
                    load.electric_buffer_size or 0, tostring(load.status)))
            end
        end
        check(math.abs(demand_w - expected) < math.max(1e6, expected * 0.02),
            "actual grid demand equals connected machine settings")
        check(flow.consumption_satisfaction > 0.99, "test grid satisfies requested demand")
    end
end

function T.update()
    if phase == 1 and game.tick >= phase_tick + 180 then
        -- Watchdog should have clamped the deliberately overwritten value.
        local a = entities[1]
        if a and a.valid then
            near(power.from_engine(a.power_usage), 1e12, "watchdog clamps out-of-range power", 0.05)
        end
        check_network_flow()
        game.auto_save("integration-final")
        T.finish(#failures == 0)
    end
end

function T.finish(passed)
    log(string.format("RUNTIME_RESULT checks=%d failures=%d passed=%s", checks, #failures, tostring(passed and #failures == 0)))
    for _, failure in ipairs(failures) do log("FAILED: " .. failure) end
    script.finish_test(passed and #failures == 0)
end

return T
