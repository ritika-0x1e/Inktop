-- The look of every Inktop window, from docs/ui.md. Sizes are for a screen 1072 wide and are scaled from the real one.
return {
    screen_width = 1072,
    margin = 56,
    font = "Amazon Ember, sans-serif",
    mono = "Kindle MonospaceSymbol, monospace",         -- commands and codes
    title = 64, text = 36, small = 32,      -- text sizes; the title is bold
    gap = 32,                               -- between two parts of a page
    row = 84,                               -- height of a status row
    settle = 500,                           -- ms without taps after buttons were replaced
    line = 3, corner = 18,                  -- borders
    bar = 104,                              -- bottom bar
    bar_button = 300,                       -- width of a button that is alone in it
    hold = 700, moved = 30,                 -- a long press in ms; a finger that moved further cancels it
    swipe = 140,                            -- a finger that went this far to the side turns the page
    foot = 102, foot_text = 34,             -- the bottom bar of every page but Remote's: plain words over a line
    head = 130,                             -- where the line below a page's title stands
    home = { w = 100, h = 90, icon = 64, gap = 16 },    -- the Home button at the right end of the title line: its tap area, its drawing, and what is free before it
    popup_border = 8,
    popup_width = 960,
    -- Colours by role, 0 black to 1 white. Screens always use "light": in dark mode the Kindle's display turns round everything on the screen,
    -- and drawing with "dark" would turn it back. "dark" is for a drawing that goes into a picture file, see ui.to_file: that holds what the eye should see.
    light = { page = 1, text = 0, border = 0, main = 0, main_text = 1, faint = 0.6 },
    dark = { page = 0, text = 1, border = 1, main = 1, main_text = 0, faint = 0.4 },     -- faint: lines between rows
}
