local constants = require("scripts.constants")
local hit_effects = require("__base__.prototypes.entity.hit-effects")
local sounds = require("__base__.prototypes.entity.sounds")
local item_sounds = require("__base__.prototypes.item_sounds")

local entity_name = constants.entity_name
local icon = "__power-grid-load-tester__/graphics/icons/power-grid-load-tester.png"
local entity_graphics = "__power-grid-load-tester__/graphics/entity/"

local function animation_layer(filename, width, height, frame_count, extra)
    local layer = {
        filename = entity_graphics .. filename,
        priority = "high",
        width = width,
        height = height,
        frame_count = frame_count or 1,
        line_length = frame_count or 1,
        animation_speed = 0.35,
        shift = {0, -0.08},
        scale = 0.72
    }
    if extra then
        for key, value in pairs(extra) do
            layer[key] = value
        end
    end
    return layer
end

local machine_animation = {
    layers = {
        animation_layer("load-tester-shadow.png", 512, 448, 1, {
            shift = {0.18, 0.18},
            scale = 0.36,
            draw_as_shadow = true,
            repeat_count = 8
        }),
        animation_layer("load-tester-base.png", 512, 448, 1, {
            scale = 0.36,
            repeat_count = 8
        }),
        animation_layer("load-tester-animation.png", 256, 224, 8),
        animation_layer("load-tester-glow.png", 256, 224, 8, {
            draw_as_glow = true,
            blend_mode = "additive"
        })
    }
}

data:extend({
    {
        type = "item",
        name = entity_name,
        icon = icon,
        icon_size = 64,
        subgroup = "energy",
        order = "z[load-tester]-a[power-grid-load-tester]",
        stack_size = 50,
        place_result = entity_name,
        inventory_move_sound = item_sounds.electric_large_inventory_move,
        pick_sound = item_sounds.electric_large_inventory_pickup,
        drop_sound = item_sounds.electric_large_inventory_move
    },
    {
        type = "recipe",
        name = entity_name,
        enabled = false,
        energy_required = 5,
        ingredients = {
            {type = "item", name = "steel-plate", amount = 12},
            {type = "item", name = "advanced-circuit", amount = 8},
            {type = "item", name = "copper-cable", amount = 16},
            {type = "item", name = "electric-engine-unit", amount = 2}
        },
        results = {{type = "item", name = entity_name, amount = 1}},
        requester_paste_multiplier = 5
    },
    {
        type = "technology",
        name = constants.technology_name,
        icon = "__power-grid-load-tester__/graphics/technology/power-grid-load-tester.png",
        icon_size = 256,
        effects = {
            {type = "unlock-recipe", recipe = entity_name}
        },
        prerequisites = {"electric-energy-distribution-1", "advanced-circuit", "electric-engine"},
        unit = {
            count = 150,
            time = 30,
            ingredients = {
                {"automation-science-pack", 1},
                {"logistic-science-pack", 1}
            }
        },
        order = "c-e-z"
    },
    {
        type = "electric-energy-interface",
        name = entity_name,
        icon = icon,
        icon_size = 64,
        flags = {"placeable-neutral", "placeable-player", "player-creation", "get-by-unit-number"},
        minable = {mining_time = 0.35, result = entity_name},
        max_health = 350,
        corpse = entity_name .. "-remnants",
        dying_explosion = "electric-furnace-explosion",
        damaged_trigger_effect = hit_effects.entity(),
        resistances = {
            {type = "fire", percent = 70},
            {type = "electric", percent = 60}
        },
        collision_box = {{-0.85, -0.85}, {0.85, 0.85}},
        selection_box = {{-1, -1}, {1, 1}},
        drawing_box_vertical_extension = 0.35,
        map_color = {r = 0.20, g = 0.68, b = 0.72},
        impact_category = "metal",
        open_sound = sounds.electric_large_open,
        close_sound = sounds.electric_large_close,
        working_sound = {
            sound = {
                filename = "__base__/sound/electric-furnace.ogg",
                volume = 0.55,
                modifiers = volume_multiplier("main-menu", 2.8),
                advanced_volume_control = {attenuation = "exponential"},
                audible_distance_modifier = 0.55
            },
            match_volume_to_activity = true,
            activity_to_volume_modifiers = {
                offset = 0,
                inverted = false,
                multiplier = 0.85,
                minimum = 0
            },
            max_sounds_per_prototype = 3,
            fade_in_ticks = 8,
            fade_out_ticks = 20
        },
        energy_source = {
            type = "electric",
            usage_priority = "secondary-input",
            buffer_capacity = "20GJ",
            input_flow_limit = "1.001TW",
            output_flow_limit = "0W",
            drain = "0W",
            emissions_per_minute = {},
            render_no_power_icon = true,
            render_no_network_icon = true
        },
        energy_production = "0W",
        energy_usage = "0W",
        gui_mode = "all",
        continuous_animation = false,
        animation = machine_animation,
        integration_patch = nil,
        water_reflection = nil,
        allow_copy_paste = true
    },
    {
        type = "corpse",
        name = entity_name .. "-remnants",
        icon = icon,
        icon_size = 64,
        flags = {"placeable-neutral", "not-on-map"},
        hidden_in_factoriopedia = true,
        subgroup = "energy-remnants",
        order = "z[load-tester]",
        selection_box = {{-1, -1}, {1, 1}},
        tile_width = 2,
        tile_height = 2,
        selectable_in_game = false,
        time_before_removed = 60 * 60 * 15,
        expires = false,
        final_render_layer = "remnants",
        remove_on_tile_placement = false,
        animation = {
            filename = entity_graphics .. "load-tester-remnants.png",
            line_length = 1,
            width = 256,
            height = 224,
            direction_count = 1,
            shift = {0, -0.08},
            scale = 0.65
        }
    }
})
