local constants = require("scripts.constants")
local power = require("scripts.power")

local gui = {}
local NAME = constants.gui

local function is_machine(entity)
    return entity and entity.valid and entity.name == constants.entity_name
end

local function can_edit(player)
    if not player or not player.valid then
        return false
    end
    local group = player.permission_group
    if not group then
        return true
    end
    return group.allows_action(defines.input_action.set_entity_energy_property)
end

local function close_dialog(player)
    local screen = player.gui.screen
    local old = screen[NAME.dialog]
    if old and old.valid then
        old.destroy()
    end
    local relative = player.gui.relative
    local root = relative[NAME.relative_root]
    if root and root.valid then
        root.destroy()
    end
end

function gui.close(player)
    close_dialog(player)
end

local function style_button(button, caption, tooltip, action, enabled)
    button.caption = caption
    button.tooltip = tooltip
    button.tags = {pgl_action = action}
    button.enabled = enabled ~= false
    return button
end

local function add_titlebar(frame, player)
    local flow = frame.add{type = "flow", direction = "horizontal"}
    flow.drag_target = frame
    local title = flow.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.window-title"},
        style = "frame_title"
    }
    title.drag_target = frame
    local spacer = flow.add{type = "empty-widget", style = "draggable_space_header"}
    spacer.style.horizontally_stretchable = true
    spacer.style.height = 24
    spacer.drag_target = frame
    local close = flow.add{
        type = "sprite-button",
        name = NAME.close,
        style = "frame_action_button",
        sprite = "utility/close",
        hovered_sprite = "utility/close_black",
        clicked_sprite = "utility/close_black",
        tooltip = {"gui.close-instruction"},
        tags = {pgl_action = "close"}
    }
    close.enabled = true
end

local function build_dialog(player, entity, records)
    close_dialog(player)
    local screen = player.gui.screen
    local frame = screen.add{
        type = "frame",
        name = NAME.dialog,
        direction = "vertical"
    }
    frame.style.width = 456
    add_titlebar(frame, player)

    local body = frame.add{type = "flow", direction = "vertical"}
    body.style.padding = 8
    body.style.vertical_spacing = 8

    local top = body.add{type = "flow", direction = "horizontal"}
    top.style.horizontal_spacing = 12
    local preview_frame = top.add{type = "frame", style = "inside_shallow_frame"}
    preview_frame.style.width = 164
    preview_frame.style.height = 142
    local preview = preview_frame.add{type = "entity-preview"}
    preview.style.width = 156
    preview.style.height = 134
    preview.entity = entity

    local summary = top.add{type = "flow", direction = "vertical"}
    summary.style.vertically_stretchable = true
    summary.style.vertical_spacing = 5
    local heading = summary.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.load-bank"},
        style = "heading_2_label"
    }
    heading.style.font_color = {0.42, 0.91, 0.93}
    summary.add{
        type = "label",
        name = NAME.value_label,
        style = "heading_2_label"
    }
    summary.add{
        type = "label",
        name = NAME.status_label
    }
    summary.add{
        type = "label",
        name = NAME.network_label
    }
    local description = summary.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.description"},
        style = "label"
    }
    description.style.single_line = false
    description.style.width = 244

    body.add{type = "line"}

    local entry_row = body.add{type = "flow", direction = "horizontal"}
    entry_row.style.vertical_align = "center"
    entry_row.style.horizontal_spacing = 8
    local entry_label = entry_row.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.power-input"}
    }
    entry_label.style.width = 92
    local input = entry_row.add{
        type = "textfield",
        name = NAME.power_input,
        style = "long_number_textfield",
        tooltip = {"gui-power-grid-load-tester.input-tooltip"}
    }
    input.style.width = 190
    input.numeric = false
    input.allow_decimal = true
    input.allow_negative = false
    local apply = entry_row.add{
        type = "button",
        name = NAME.apply,
        style = "confirm_button",
        caption = {"gui-power-grid-load-tester.apply"},
        tooltip = {"gui-power-grid-load-tester.apply-tooltip"},
        tags = {pgl_action = "apply"}
    }
    apply.style.width = 86

    local slider_row = body.add{type = "flow", direction = "horizontal"}
    slider_row.style.vertical_align = "center"
    slider_row.style.horizontal_spacing = 8
    local min_label = slider_row.add{type = "label", caption = "0"}
    min_label.style.width = 16
    local slider = slider_row.add{
        type = "slider",
        name = NAME.slider,
        minimum_value = 0,
        maximum_value = 1,
        value_step = 0.0001,
        style = "notched_slider"
    }
    slider.style.horizontally_stretchable = true
    slider.style.width = 316
    local max_label = slider_row.add{type = "label", caption = "1 TW"}
    max_label.style.width = 38

    local scale_row = body.add{type = "flow", direction = "horizontal"}
    scale_row.style.horizontal_spacing = 4
    for _, unit in ipairs({"W", "kW", "MW", "GW", "TW"}) do
        local button = scale_row.add{
            type = "button",
            name = NAME.unit_prefix .. unit,
            caption = unit,
            tooltip = {"gui-power-grid-load-tester.unit-tooltip", unit},
            style = "button",
            tags = {pgl_action = "unit", unit = unit}
        }
        button.style.width = 72
        button.style.height = 26
        button.style.font = "default-small"
    end

    body.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.presets"},
        style = "caption_label"
    }
    local presets = body.add{type = "table", column_count = 4}
    presets.style.horizontal_spacing = 6
    presets.style.vertical_spacing = 6
    for _, preset in ipairs(constants.presets) do
        local button = presets.add{
            type = "button",
            name = NAME.preset_prefix .. preset.suffix,
            caption = preset.caption,
            tooltip = preset.tooltip,
            tags = {pgl_action = "preset", power = preset.power}
        }
        button.style.width = 100
        button.style.height = 30
        button.style.font = "default-small"
    end

    body.add{type = "line"}
    local footer = body.add{type = "flow", direction = "horizontal"}
    footer.style.horizontal_spacing = 6
    local copy = footer.add{
        type = "button",
        name = NAME.copy,
        caption = {"gui-power-grid-load-tester.copy"},
        tooltip = {"gui-power-grid-load-tester.copy-tooltip"},
        tags = {pgl_action = "copy"}
    }
    copy.style.width = 104
    local paste = footer.add{
        type = "button",
        name = NAME.paste,
        caption = {"gui-power-grid-load-tester.paste"},
        tooltip = {"gui-power-grid-load-tester.paste-tooltip"},
        tags = {pgl_action = "paste"}
    }
    paste.style.width = 104
    local stop = footer.add{
        type = "button",
        name = NAME.zero,
        caption = {"gui-power-grid-load-tester.stop"},
        tooltip = {"gui-power-grid-load-tester.stop-tooltip"},
        style = "red_button",
        tags = {pgl_action = "zero"}
    }
    stop.style.width = 104
    local maximum = footer.add{
        type = "button",
        name = NAME.max,
        caption = {"gui-power-grid-load-tester.full-load"},
        tooltip = {"gui-power-grid-load-tester.max-tooltip"},
        tags = {pgl_action = "max"}
    }
    maximum.style.width = 104

    local note = body.add{
        type = "label",
        caption = {"gui-power-grid-load-tester.range-note"},
        style = "label"
    }
    note.style.single_line = false

    local state = {
        entity = entity,
        records = records,
        player = player,
        input = input,
        slider = slider,
        value_label = body[NAME.value_label],
        status_label = body[NAME.status_label],
        network_label = body[NAME.network_label]
    }
    frame.tags = {pgl_dialog = true}
    gui.refresh(player, entity, records, true)
    frame.force_auto_center()
    -- Store the entity directly on the dialog so opening/closing the native
    -- entity panel cannot lose the editing target.
    frame.tags = {pgl_dialog = true, pgl_unit = entity.unit_number}
    player.opened = frame
    return state
end

function gui.ensure_relative(player, entity, records)
    local relative = player.gui.relative
    local root = relative[NAME.relative_root]
    if not root or not root.valid then
        root = relative.add{
            type = "flow",
            name = NAME.relative_root,
            direction = "vertical",
            anchor = {
                gui = defines.relative_gui_type.electric_energy_interface_gui,
                position = defines.relative_gui_position.bottom,
                name = constants.entity_name
            }
        }
        root.style.horizontal_align = "center"
        local button = root.add{
            type = "button",
            name = "pgl-open-relative",
            caption = {"gui-power-grid-load-tester.configure"},
            tooltip = {"gui-power-grid-load-tester.configure-tooltip"},
            style = "confirm_button",
            tags = {pgl_action = "open"}
        }
        button.style.minimal_width = 180
    end
    root.visible = is_machine(entity)
    return root
end

function gui.open(player, entity, records)
    if not is_machine(entity) then
        return
    end
    gui.ensure_relative(player, entity, records)
    return build_dialog(player, entity, records)
end

function gui.refresh(player, entity, records, update_input)
    local frame = player.gui.screen[NAME.dialog]
    if not frame or not frame.valid then
        return
    end
    if not is_machine(entity) then
        close_dialog(player)
        return
    end
    local watts = power.get(entity, records)
    local content = frame
    local input
    local slider
    local value_label
    local status_label
    local network_label

    local function find(element, name)
        if element.name == name then
            return element
        end
        for _, child in pairs(element.children) do
            local found = find(child, name)
            if found then
                return found
            end
        end
    end

    input = find(frame, NAME.power_input)
    slider = find(frame, NAME.slider)
    value_label = find(frame, NAME.value_label)
    status_label = find(frame, NAME.status_label)
    network_label = find(frame, NAME.network_label)
    if not input or not slider or not value_label then
        return
    end

    value_label.caption = power.format(watts, true)
    if update_input then
        input.text = power.format_input(watts)
    end
    slider.slider_value = power.to_slider(watts)
    local editable = can_edit(player)
    input.enabled = editable
    slider.enabled = editable
    for _, name in ipairs({NAME.apply, NAME.zero, NAME.max, NAME.copy, NAME.paste}) do
        local control = find(frame, name)
        if control then
            control.enabled = editable or name == NAME.copy
        end
    end
    for _, child in pairs(frame.children) do
        -- Tags carry the action on every preset and unit button.
    end
    local function set_actions(element)
        if element.tags and element.tags.pgl_action then
            local action = element.tags.pgl_action
            if action == "preset" or action == "unit" or action == "zero" or action == "max" or action == "apply" or action == "paste" then
                element.enabled = editable
            end
        end
        for _, child in pairs(element.children) do
            set_actions(child)
        end
    end
    set_actions(frame)

    if watts == 0 then
        status_label.caption = {"gui-power-grid-load-tester.status-idle"}
        status_label.style.font_color = {0.68, 0.73, 0.73}
    elseif entity.status == defines.entity_status.low_power then
        status_label.caption = {"gui-power-grid-load-tester.status-brownout"}
        status_label.style.font_color = {1, 0.63, 0.18}
    elseif entity.status == defines.entity_status.no_power then
        status_label.caption = {"gui-power-grid-load-tester.status-no-power"}
        status_label.style.font_color = {0.95, 0.32, 0.25}
    elseif not entity.is_connected_to_electric_network() then
        status_label.caption = {"gui-power-grid-load-tester.status-disconnected"}
        status_label.style.font_color = {0.95, 0.65, 0.25}
    else
        status_label.caption = {"gui-power-grid-load-tester.status-consuming", power.format(watts, true)}
        status_label.style.font_color = {0.40, 0.91, 0.55}
    end
    network_label.caption = power.network_text(entity)
end

function gui.opened_entity(player)
    local frame = player.gui.screen[NAME.dialog]
    if not frame or not frame.valid then
        return nil
    end
    local unit_number = frame.tags and frame.tags.pgl_unit
    if unit_number then
        local entity = game.get_entity_by_unit_number(unit_number)
        if is_machine(entity) then
            return entity
        end
    end
    local function find(element)
        if element.type == "entity-preview" and element.entity then
            return element.entity
        end
        for _, child in pairs(element.children) do
            local result = find(child)
            if result then
                return result
            end
        end
    end
    return find(frame)
end

function gui.show_error(player, message)
    local frame = player.gui.screen[NAME.dialog]
    if frame and frame.valid then
        local input
        local function find(element)
            if element.name == NAME.power_input then
                return element
            end
            for _, child in pairs(element.children) do
                local result = find(child)
                if result then return result end
            end
        end
        input = find(frame)
        if input then
            input.style = "invalid_value_textfield"
            input.tooltip = message
        end
    end
    player.create_local_flying_text{
        text = message,
        create_at_cursor = true,
        color = {1, 0.45, 0.25}
    }
end

function gui.clear_error(player)
    local frame = player.gui.screen[NAME.dialog]
    if not frame or not frame.valid then return end
    local function find(element)
        if element.name == NAME.power_input then return element end
        for _, child in pairs(element.children) do
            local result = find(child)
            if result then return result end
        end
    end
    local input = find(frame)
    if input then
        input.style = "long_number_textfield"
        input.tooltip = {"gui-power-grid-load-tester.input-tooltip"}
    end
end

gui.NAME = NAME
gui.is_machine = is_machine
gui.can_edit = can_edit
gui.close_dialog = close_dialog

return gui
