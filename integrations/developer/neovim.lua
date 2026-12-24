-- Aranea start screen for Neovim: the spider over LazyVim's own menu, in
-- mint and violet. The colour scheme itself comes from Omarchy's theme.lua.
-- It only acts while Aranea is the active theme, so other themes keep
-- LazyVim's screen.

-- Whether Omarchy's active theme is Aranea.
local function aranea_active()
	local state = vim.env.XDG_STATE_HOME or (vim.env.HOME .. "/.local/state")
	local file = io.open(state .. "/omarchy/current/theme.name", "r")
	if not file then
		return false
	end
	local name = file:read("*l") or ""
	file:close()
	return name:lower() == "aranea"
end

local spider = [[
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣤⠂⠀⠀⠀⠀⠀⠀⠀⠀⠐⣤⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⣶⣿⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⣿⣶⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⢠⠀⠀⠀⣿⣿⡇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⣿⣿⠀⠀⠀⡄⠀⠀⠀⠀⠀
⠀⠀⠀⠀⢀⡏⠀⠀⢰⣿⣿⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⣿⣿⡆⠀⠀⢹⡀⠀⠀⠀⠀
⠀⠀⠀⠀⣼⣷⠀⠀⢸⣿⣿⡄⠀⠀⠀⠀⣴⣷⣾⣦⠀⠀⠀⠀⢠⣿⣿⡇⠀⠀⣾⣧⠀⠀⠀⠀
⠀⠀⠀⢰⣿⣿⣇⠀⠀⠙⢿⣿⣄⠀⢀⣾⣿⣿⣿⣿⣷⡀⠀⣠⣿⡿⠋⠀⠀⣸⣿⣿⡆⠀⠀⠀
⠀⠀⠀⠀⠙⢿⣿⣿⣦⣄⡀⠙⢿⠆⣾⣿⣿⠇⠸⣿⣿⣷⠰⡿⠋⢀⣠⣴⣿⣿⡿⠋⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠈⠉⠛⠻⠿⣶⡄⣸⣿⣿⠏⠀⠀⠹⣿⣿⣇⢠⣶⠿⠟⠛⠉⠁⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⣀⣴⣶⣶⣶⣿⡿⠿⠀⣿⣿⠏⢀⣾⣷⡀⠹⣿⣿⠀⠿⢿⣿⣶⣶⣶⣦⣀⠀⠀⠀⠀
⠀⠀⢠⣾⣿⡿⠛⠉⢁⣠⣴⡶⠸⠟⣋⣤⣤⣤⣤⣤⣤⣙⠻⠇⢶⣦⣄⡈⠉⠛⢿⣿⣷⡄⠀⠀
⠀⠀⠘⣿⣿⠀⠀⣾⣿⡟⠁⠀⢀⣾⣿⣿⣿⣿⣿⣿⣿⣿⣷⡀⠀⠈⢻⣿⣷⠀⠀⣿⣿⠃⠀⠀
⠀⠀⠀⢹⣿⠀⠀⣿⣿⡇⠀⠀⠀⠻⣿⣿⣿⣿⣿⣿⣿⣿⠟⠀⠀⠀⢸⣿⣿⠀⠀⣿⡏⠀⠀⠀
⠀⠀⠀⠀⢿⠀⠀⢿⣿⣧⠀⠀⠀⠀⠙⣿⣿⣿⣿⣿⣿⠋⠀⠀⠀⠀⣼⣿⡿⠀⠀⡿⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠻⣿⣦⠀⠀⠀⠀⠈⢿⣿⣿⡿⠁⠀⠀⠀⠀⣴⣿⠟⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢿⣧⠀⠀⠀⠀⠀⠻⠟⠀⠀⠀⠀⠀⣼⡿⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠹⡧⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢼⠏⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

A  R  A  N  E  A]]

-- Start screen colours, by highlight group.
local colours = {
	SnacksDashboardHeader = "#3bff9e",
	SnacksDashboardIcon = "#3bff9e",
	SnacksDashboardDesc = "#edf3f6",
	SnacksDashboardKey = "#9b84ff",
	SnacksDashboardFooter = "#8b96a6",
	SnacksDashboardSpecial = "#3bff9e",
}

local function paint()
	if not aranea_active() then
		return
	end
	for group, colour in pairs(colours) do
		vim.api.nvim_set_hl(0, group, { fg = colour })
	end
end

return {
	{
		"folke/snacks.nvim",
		optional = true,
		init = function()
			vim.api.nvim_create_autocmd("ColorScheme", {
				group = vim.api.nvim_create_augroup("aranea_dashboard", { clear = true }),
				callback = paint,
			})
		end,
		opts = function(_, opts)
			if not aranea_active() then
				return
			end
			opts.dashboard = opts.dashboard or {}
			opts.dashboard.preset = opts.dashboard.preset or {}
			opts.dashboard.preset.header = spider
			paint()
		end,
	},
}
