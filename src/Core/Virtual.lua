-- Pure range calculation shared by catalogs and long dropdowns.
local Virtual = {}
function Virtual.Range(count, offset, viewport, rowHeight, overscan)
    rowHeight = math.max(1, rowHeight)
    overscan = overscan or 2
    if count == 0 then return 1, 0, 0 end
    local capacity = math.min(count, math.ceil(math.max(0, viewport) / rowHeight) + overscan * 2)
    local first = math.max(1, math.floor(math.max(0, offset) / rowHeight) + 1 - overscan)
    first = math.min(first, math.max(1, count - capacity + 1))
    return first, first + capacity - 1, capacity
end
return Virtual
