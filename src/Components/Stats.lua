local UI = require(script.Parent.Parent.Core.UI)
local Stats = {}
local function display(value)
    if type(value) ~= 'number' then return tostring(value) end
    local text = tostring(math.floor(math.abs(value))):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (value < 0 and '-' or '') .. text
end
function Stats.Create(page, entries)
    local section = page:Section({Name = 'Overview', Wide = true})
    section.Header.Visible = false
    local card = UI.Card(page.Window, section.Root, 'Statistics')
    local metrics = {}
    for index, entry in ipairs(entries) do
        assert(type(entry.Id) == 'string' and not metrics[entry.Id], 'Metric Id must be unique')
        local root = UI.Frame(page.Window, card, 'Metric_' .. entry.Id, 'Card'); root.BackgroundTransparency = 1
        local metric = {Root = root, Value = entry.Value or 0}
        metric.Label = UI.Text(page.Window, root, entry.Label or entry.Id, 15, 'Muted')
        metric.Text = UI.Text(page.Window, root, display(metric.Value), 38, 'Text', 'Bold')
        function metric:Set(value) self.Value = value; self.Text.Text = entry.Format and entry.Format(value) or display(value) end
        metric.Index = index; metric:Set(metric.Value); metrics[entry.Id] = metric
    end
    function section:Layout(width)
        local columns = width < 540 and 2 or math.min(4, math.max(1, #entries))
        local rows = math.ceil(#entries / columns)
        UI.Place(card, 0, 0, width, rows * 118)
        for _, metric in pairs(metrics) do
            local x, y = (metric.Index - 1) % columns * width / columns, math.floor((metric.Index - 1) / columns) * 118
            UI.Place(metric.Root, x + 24, y + 22, width / columns - 48, 80)
            UI.Place(metric.Label, 0, 0, width / columns - 48, 24); UI.Place(metric.Text, 0, 30, width / columns - 48, 48)
        end
        return rows * 118
    end
    return metrics, section
end
return Stats
