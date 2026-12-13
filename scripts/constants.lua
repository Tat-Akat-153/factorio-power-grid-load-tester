local constants = {
    mod_name = "power-grid-load-tester",
    entity_name = "power-grid-load-tester",
    technology_name = "power-grid-load-tester",
    tag = "grid_load_w",
    version = 1,
    min_w = 0,
    max_w = 1e12,
    default_w = 10e6,
    tick_rate = 15,
    gui = {
        relative_root = "pgl-relative-root",
        relative_frame = "pgl-relative-frame",
        dialog = "pgl-dialog",
        power_input = "pgl-power-input",
        slider = "pgl-power-slider",
        value_label = "pgl-value-label",
        status_label = "pgl-status-label",
        network_label = "pgl-network-label",
        apply = "pgl-apply",
        close = "pgl-close",
        zero = "pgl-zero",
        max = "pgl-max",
        copy = "pgl-copy",
        paste = "pgl-paste",
        preset_prefix = "pgl-preset-",
        unit_prefix = "pgl-unit-"
    },
    presets = {
        {power = 0, suffix = "0", caption = {"gui-power-grid-load-tester.preset-zero"}, tooltip = {"gui-power-grid-load-tester.preset-zero-tooltip"}},
        {power = 1e6, suffix = "1mw", caption = "1 MW", tooltip = {"gui-power-grid-load-tester.set-power", "1 MW"}},
        {power = 10e6, suffix = "10mw", caption = "10 MW", tooltip = {"gui-power-grid-load-tester.set-power", "10 MW"}},
        {power = 100e6, suffix = "100mw", caption = "100 MW", tooltip = {"gui-power-grid-load-tester.set-power", "100 MW"}},
        {power = 1e9, suffix = "1gw", caption = "1 GW", tooltip = {"gui-power-grid-load-tester.set-power", "1 GW"}},
        {power = 10e9, suffix = "10gw", caption = "10 GW", tooltip = {"gui-power-grid-load-tester.set-power", "10 GW"}},
        {power = 100e9, suffix = "100gw", caption = "100 GW", tooltip = {"gui-power-grid-load-tester.set-power", "100 GW"}},
        {power = 1e12, suffix = "1tw", caption = "1 TW", tooltip = {"gui-power-grid-load-tester.set-power", "1 TW"}}
    }
}

return constants
