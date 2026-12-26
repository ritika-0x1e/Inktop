-- The look of every Inktop window, from docs/ui.md. Sizes are for a screen 1072 wide and are scaled from the real one.
return {
    screen_width = 1072,
    margin = 56,
    font = "Amazon Ember, sans-serif",
    title = 64, text = 36, small = 32,      -- text sizes; the title is bold
    line = 3, corner = 18,                  -- borders
    bar = 104,                              -- bottom bar
    bar_button = 300,                       -- width of a button in it
    popup_border = 8,
    popup_width = 880,
    -- Colours by role, 0 black to 1 white. Only "light" is used so far: the Kindle seems to invert the whole screen by itself in
    -- dark mode, and then drawing with "dark" would turn it back. The first-window test checks that.
    light = { page = 1, text = 0, border = 0, main = 0, main_text = 1 },
    dark = { page = 0, text = 1, border = 1, main = 1, main_text = 0 },
}
