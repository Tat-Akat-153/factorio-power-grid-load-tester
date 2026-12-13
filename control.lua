local constants = require("scripts.constants")
local power = require("scripts.power")
local gui = require("scripts.gui")

local ENTITY = constants.entity_name
local TAG = constants.tag

local state = {
    -- unit_number -> {watts=number, registration=uint64}
    machines = {},
    -- registration_number -> unit_number for on_object_destroyed cleanup.
    registrations = {},
    -- player_index -> watts used by the copy button.
    clipboard = {}
}

local function register(entity, watts)
    if not entity or not entity.valid or entity.name ~= ENTITY or not entity.unit_number then
        return
    end
    watts = power.clamp(watts) or constants.default_w
    local record = state.machines[entity.unit_number]
    local is_new = not record
    if is_new then
        local registration = script.register_on_object_destroyed(entity)
        record = {watts = watts, registration = registration}
        state.machines[entity.unit_number] = record
        state.registrations[registration] = entity.unit_number
    else
        record.watts = watts
    end
    power.apply(entity, watts)
    if is_new then
        -- Avoid a one-time capacitor inrush when first connected. This is not
        -- repeated on later GUI edits, so brownout recovery stays physical.
        entity.energy = entity.electric_buffer_size or 0
    end
    return record
end

local function remove(entity)
    if not entity or not entity.valid or not entity.unit_number then
        return
    end
    local record = state.machines[entity.unit_number]
    if record and record.registration then
        state.registrations[record.registration] = nil
    end
    state.machines[entity.unit_number] = nil
end

local function restore_all()
    for unit_number, record in pairs(state.machines) do
        local entity = game.get_entity_by_unit_number(unit_number)
        if entity and entity.valid and entity.name == ENTITY then
            power.apply(entity, record.watts)
        else
            local registration = record.registration
            if registration then
                state.registrations[registration] = nil
            end
            state.machines[unit_number] = nil
        end
    end
end

local function init_players()
    for _, player in pairs(game.players) do
        local root = player.gui.relative[gui.NAME.relative_root]
        if root and root.valid then
            root.destroy()
        end
        local dialog = player.gui.screen[gui.NAME.dialog]
        if dialog and dialog.valid then
            dialog.destroy()
        end
    end
end

-- Keep the serialised table as the single source of truth across save/load.
local function bind_state()
    storage.pgl_state = storage.pgl_state or {}
    storage.pgl_state.version = constants.version
    storage.pgl_state.machines = state.machines
    storage.pgl_state.registrations = state.registrations
    storage.pgl_state.clipboard = state.clipboard
end

script.on_init(function()
    state.machines = {}
    state.registrations = {}
    state.clipboard = {}
    bind_state()
    init_players()
end)

script.on_load(function()
    -- on_load must not write storage, including assigning an existing table.
    local saved = storage.pgl_state
    if saved then
        state.machines = saved.machines or {}
        state.registrations = saved.registrations or {}
        state.clipboard = saved.clipboard or {}
    end
end)

script.on_configuration_changed(function(data)
    storage.pgl_state = storage.pgl_state or {}
    local saved = storage.pgl_state
    state.machines = saved.machines or {}
    state.registrations = saved.registrations or {}
    state.clipboard = saved.clipboard or {}
    for _, force in pairs(game.forces) do
        if force.technologies[constants.technology_name] and force.technologies[constants.technology_name].researched then
            force.recipes[ENTITY].enabled = true
        end
    end
    restore_all()
    init_players()
end)

script.on_event(defines.events.on_tick, function(event)
    if event.tick % constants.tick_rate ~= 0 then
        return
    end
    bind_state()
    for unit_number, record in pairs(state.machines) do
        local entity = game.get_entity_by_unit_number(unit_number)
        if entity and entity.valid and entity.name == ENTITY then
            local actual = power.from_engine(entity.power_usage)
            if actual < -0.05 or actual > constants.max_w + 0.05 then
                record.watts = power.clamp(actual)
                power.apply(entity, record.watts)
                bind_state()
            elseif math.abs(actual - record.watts) > 0.05 then
                -- Another script changed a valid setting: adopt it so the GUI
                -- and saved state follow the real entity.
                record.watts = power.clamp(actual)
                bind_state()
            end
            entity.power_production = 0
        end
    end
    for _, player in pairs(game.connected_players) do
        local entity = gui.opened_entity(player)
        if entity and entity.valid then
            gui.refresh(player, entity, state.machines, false)
        end
    end
end)

local built_events = {
    defines.events.on_built_entity,
    defines.events.on_robot_built_entity,
    defines.events.script_raised_built,
    defines.events.script_raised_revive
}
if defines.events.on_space_platform_built_entity then
    built_events[#built_events + 1] = defines.events.on_space_platform_built_entity
end

for _, event_id in pairs(built_events) do
    script.on_event(event_id, function(event)
        local entity = event.entity
        if not entity or not entity.valid or entity.name ~= ENTITY then
            return
        end
        local tags = event.tags
        local watts = power.read_tags(tags)
        if watts == nil then
            watts = power.read_tags(entity.tags)
        end
        if watts == nil and event.player_index then
            watts = state.clipboard[event.player_index]
        end
        register(entity, watts or constants.default_w)
        bind_state()
    end)
end

script.on_event(defines.events.on_entity_cloned, function(event)
    if not event.destination or event.destination.name ~= ENTITY then
        return
    end
    local watts = power.get(event.source, state.machines)
    register(event.destination, watts)
end)

local function mined(event)
    local entity = event.entity
    if not entity or entity.name ~= ENTITY then return end
    local watts = power.get(entity, state.machines)

    -- Preserve the setting on the actual item stack when the engine exposes
    -- item tags in the mining event.
    local buffer = event.buffer
    if buffer and buffer.valid then
        for i = 1, #buffer do
            local stack = buffer[i]
            if stack and stack.valid_for_read and stack.name == ENTITY then
                local tags = stack.tags
                if type(tags) ~= "table" then tags = {} end
                tags[TAG] = watts
                pcall(function() stack.tags = tags end)
            end
        end
    end

    remove(entity)
    bind_state()
end
script.on_event(defines.events.on_player_mined_entity, mined)
script.on_event(defines.events.on_robot_mined_entity, mined)
script.on_event(defines.events.on_entity_died, mined)

script.on_event(defines.events.on_object_destroyed, function(event)
    local unit_number = state.registrations[event.registration_number]
    if unit_number then
        state.machines[unit_number] = nil
        state.registrations[event.registration_number] = nil
    end
end)

local function tag_blueprint(record, entities)
    if not record or not record.valid or type(entities) ~= "table" then
        return 0
    end
    local tagged = 0
    for index, entity in pairs(entities) do
        if entity and entity.valid and entity.name == ENTITY then
            local watts = power.get(entity, state.machines)
            record.set_blueprint_entity_tag(index, TAG, watts)
            tagged = tagged + 1
        end
    end
    return tagged
end

script.on_event(defines.events.on_player_setup_blueprint, function(event)
    local mapping = event.mapping
    local record = event.record
    if not record or not record.valid then
        local player = game.players[event.player_index]
        local ok, cursor_record = pcall(function() return player and player.cursor_record end)
        if ok and cursor_record and cursor_record.valid then
            record = cursor_record
        end
    end
    if not mapping or not record or not record.valid then
        return
    end
    local ok, entities = pcall(function() return mapping.get() end)
    if not ok or type(entities) ~= "table" then
        return
    end
    tag_blueprint(record, entities)
end)

local function handle_settings_pasted(event)
    local source, destination = event.source, event.destination
    if not source or not destination or not source.valid or not destination.valid then
        return
    end
    if destination.name ~= ENTITY then
        return
    end
    local watts
    if source.name == ENTITY then
        watts = power.get(source, state.machines)
    else
        watts = power.read_tags(source.tags)
    end
    if watts ~= nil then
        register(destination, watts)
        for _, player in pairs(game.connected_players) do
            if gui.opened_entity(player) == destination then
                gui.refresh(player, destination, state.machines, true)
            end
        end
        bind_state()
    end
end
script.on_event(defines.events.on_entity_settings_pasted, handle_settings_pasted)

script.on_event(defines.events.on_blueprint_settings_pasted, function(event)
    local entity = event.entity
    if not entity or not entity.valid or entity.name ~= ENTITY then
        return
    end
    local watts = power.read_tags(event.tags)
    if watts ~= nil then
        register(entity, watts)
    end
end)

script.on_event(defines.events.on_gui_opened, function(event)
    local player = game.players[event.player_index]
    if not player or not player.valid then
        return
    end
    if event.element and event.element.valid and event.element.name == gui.NAME.dialog then
        return
    end
    local entity = event.entity
    if entity and entity.valid and entity.name == ENTITY then
        gui.ensure_relative(player, entity, state.machines)
        gui.open(player, entity, state.machines)
    else
        local root = player.gui.relative[gui.NAME.relative_root]
        if root and root.valid then
            root.visible = false
        end
        local dialog = player.gui.screen[gui.NAME.dialog]
        if dialog and dialog.valid then
            dialog.destroy()
        end
    end
end)

script.on_event(defines.events.on_gui_closed, function(event)
    local player = game.players[event.player_index]
    if not player then return end
    if event.element and event.element.valid and event.element.name == gui.NAME.dialog then
        event.element.destroy()
        return
    end
    -- The custom dialog owns its own close lifecycle. The native entity
    -- panel closing as player.opened changes must not destroy it unexpectedly.
end)

local function set_for_player(player, entity, watts, update_input)
    if not gui.can_edit(player) then
        player.print({"gui-power-grid-load-tester.no-permission"})
        return false
    end
    watts = power.clamp(watts)
    if watts == nil then
        return false
    end
    register(entity, watts)
    gui.clear_error(player)
    gui.refresh(player, entity, state.machines, update_input ~= false)
    return true
end

local function handle_gui_click(event)
    local element = event.element
    if not element or not element.valid then
        return
    end
    local tags = element.tags
    local action = tags and tags.pgl_action
    if not action and element.name == "pgl-open-relative" then
        action = "open"
    end
    if not action then
        return
    end
    local player = game.players[event.player_index]
    local entity = gui.opened_entity(player)
    if action == "open" then
        local root = player.gui.relative[gui.NAME.relative_root]
        if root and root.valid then
            -- The native event does not expose the entity here; use player.selected.
            entity = player.selected
            if not entity or entity.name ~= ENTITY then
                local opened = player.opened
                if opened and opened.valid and opened.object_name == "LuaEntity" then
                    entity = opened
                end
            end
        end
        if entity and entity.name == ENTITY then
            gui.open(player, entity, state.machines)
        end
        return
    end
    if not entity or not entity.valid then
        return
    end
    if action == "close" then
        gui.close(player)
        return
    elseif action == "apply" then
        local input
        local function find(e)
            if e.name == gui.NAME.power_input then return e end
            for _, child in pairs(e.children) do
                local result = find(child)
                if result then return result end
            end
        end
        local frame = player.gui.screen[gui.NAME.dialog]
        input = frame and find(frame)
        local watts = input and power.parse(input.text)
        if watts == nil then
            gui.show_error(player, {"gui-power-grid-load-tester.invalid-power"})
            return
        end
        set_for_player(player, entity, watts, true)
    elseif action == "preset" then
        set_for_player(player, entity, tags.power, true)
    elseif action == "unit" then
        local input
        local function find(e)
            if e.name == gui.NAME.power_input then return e end
            for _, child in pairs(e.children) do
                local result = find(child)
                if result then return result end
            end
        end
        local frame = player.gui.screen[gui.NAME.dialog]
        input = frame and find(frame)
        if not input then return end
        local current = power.parse(input.text) or power.get(entity, state.machines)
        local multipliers = {W = 1, kW = 1e3, MW = 1e6, GW = 1e9, TW = 1e12}
        local value = current / multipliers[tags.unit]
        local text = string.format("%.6f", value):gsub("0+$", ""):gsub("%.$", "")
        input.text = text .. tags.unit
        input.focus()
    elseif action == "zero" then
        set_for_player(player, entity, 0, true)
    elseif action == "max" then
        set_for_player(player, entity, constants.max_w, true)
    elseif action == "copy" then
        state.clipboard[player.index] = power.get(entity, state.machines)
        player.create_local_flying_text{
            text = {"gui-power-grid-load-tester.copied", power.format(state.clipboard[player.index], true)},
            create_at_cursor = true
        }
    elseif action == "paste" then
        local watts = state.clipboard[player.index]
        if watts == nil then
            player.print({"gui-power-grid-load-tester.clipboard-empty"})
        else
            set_for_player(player, entity, watts, true)
        end
    end
    bind_state()
end

script.on_event(defines.events.on_gui_click, handle_gui_click)

script.on_event(defines.events.on_gui_value_changed, function(event)
    local element = event.element
    if not element or not element.valid or element.name ~= gui.NAME.slider then
        return
    end
    local player = game.players[event.player_index]
    local entity = gui.opened_entity(player)
    if entity then
        local watts = power.from_slider(element.slider_value)
        set_for_player(player, entity, watts, true)
    end
end)

script.on_event(defines.events.on_gui_confirmed, function(event)
    local element = event.element
    if not element or not element.valid or element.name ~= gui.NAME.power_input then
        return
    end
    local player = game.players[event.player_index]
    local entity = gui.opened_entity(player)
    if not entity then return end
    local watts = power.parse(element.text)
    if watts == nil then
        gui.show_error(player, {"gui-power-grid-load-tester.invalid-power"})
    else
        set_for_player(player, entity, watts, true)
    end
end)

script.on_event(defines.events.on_player_changed_surface, function(event)
    local player = game.players[event.player_index]
    if player then
        local dialog = player.gui.screen[gui.NAME.dialog]
        if dialog and dialog.valid then dialog.destroy() end
    end
end)

-- Remote interface for integration and automated tests. Values are watts.
remote.add_interface("power_grid_load_tester", {
    get_power = function(unit_number)
        local entity = game.get_entity_by_unit_number(unit_number)
        return entity and entity.valid and power.get(entity, state.machines) or nil
    end,
    set_power = function(unit_number, watts)
        local entity = game.get_entity_by_unit_number(unit_number)
        if not entity or not entity.valid then return false end
        register(entity, watts)
        bind_state()
        return true
    end,
    format_power = power.format,
    parse_power = power.parse,
    max_power = function() return constants.max_w end,
    _test_click = handle_gui_click,
    _test_paste = handle_settings_pasted,
    _test_blueprint = function(record, entities)
        return tag_blueprint(record, entities)
    end,
    _test_open = function(player_index, entity)
        local player = game.players[player_index]
        gui.ensure_relative(player, entity, state.machines)
        gui.open(player, entity, state.machines)
    end,
    _test_value_changed = function(event)
        local element = event.element
        if element and element.valid and element.name == gui.NAME.slider then
            local player = game.players[event.player_index]
            local entity = gui.opened_entity(player)
            if entity then set_for_player(player, entity, power.from_slider(element.slider_value), true) end
        end
    end,
    _test_confirmed = function(event)
        local element = event.element
        if element and element.valid and element.name == gui.NAME.power_input then
            local player = game.players[event.player_index]
            local entity = gui.opened_entity(player)
            if entity then
                local watts = power.parse(element.text)
                if watts ~= nil then set_for_player(player, entity, watts, true) end
            end
        end
    end
})

