-- The pages of the Gallery: where each heading and each picture stands. No window here.
-- order: the pictures, each with its group and heading, those of a group together. o: top, bottom (without page buttons), buttons (how much room those take), side (how wide a picture
-- is), high (as high at most), heading (how high a heading is), line and gap (between rows and between columns), left, across (how many in a row)
-- Three rows always fit, also when each has a heading of its own: every page but the last has three. The height is the same on all pages, and in Date and Folder.
-- Returns the pages: lists of { heading, y } and { photo, x, y }, each with first, the number of its first picture; and high.
local ROWS = 3
return function(order, o)
    local high = math.max(1, math.min(o.high, math.floor((o.bottom - o.buttons - o.top - ROWS * o.heading - (ROWS - 1) * o.line) / ROWS)))
    local out = { high = high }
    local y, rows, n = nil, 0, 1
    while n <= #order do
        local group, first = order[n].group, true
        while n <= #order and order[n].group == group do
            if not y or rows == ROWS then out[#out + 1] = { first = n }; y, rows, first = o.top, 0, true end
            local on = out[#out]
            if first then on[#on + 1] = { heading = order[n].heading, y = y }; y = y + o.heading; first = false end
            for column = 0, o.across - 1 do
                if n <= #order and order[n].group == group then
                    on[#on + 1] = { photo = order[n], x = o.left + column * (o.side + o.gap), y = y }
                    n = n + 1
                end
            end
            y, rows = y + high + o.line, rows + 1
        end
    end
    return out
end
