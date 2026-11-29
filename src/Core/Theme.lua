-- The monochrome Sweet Bounty design, expressed as reusable tokens.
local Theme = {}
Theme.Default = {
    Shell = Color3.fromRGB(0, 0, 0), Sidebar = Color3.fromRGB(0, 0, 0),
    Card = Color3.fromRGB(0, 0, 0), Raised = Color3.fromRGB(8, 8, 8),
    Border = Color3.fromRGB(32, 32, 32), Selection = Color3.fromRGB(18, 18, 18),
    Text = Color3.fromRGB(245, 245, 245), Muted = Color3.fromRGB(164, 164, 164),
    Soft = Color3.fromRGB(106, 106, 106), Accent = Color3.fromRGB(220, 220, 220),
    Ink = Color3.fromRGB(12, 12, 12), Success = Color3.fromRGB(137, 205, 164),
    Danger = Color3.fromRGB(235, 137, 146),
}
function Theme.Resolve(overrides)
    local result = table.clone(Theme.Default)
    for key, value in pairs(overrides or {}) do
        assert(result[key] ~= nil and typeof(value) == 'Color3', 'Unknown theme color: ' .. tostring(key))
        result[key] = value
    end
    return result
end
return Theme
