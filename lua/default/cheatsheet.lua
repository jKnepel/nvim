-- Searchable overview of keymaps and useful commands, built from the live keymaps
-- so it stays in sync with the config. Every keymap with a `desc` shows up.
local M = {}

-- Neovim's own defaults describe themselves as code; give them readable text
local nicer_desc = {
    ["vim.lsp.buf.rename()"] = "LSP: rename symbol project-wide (:wa to save all files)",
    ["vim.lsp.buf.code_action()"] = "LSP: code action",
    ["vim.lsp.buf.type_definition()"] = "LSP: go to type definition",
    ["vim.lsp.buf.document_symbol()"] = "LSP: list symbols in current file",
    ["vim.lsp.buf.implementation()"] = "LSP: list implementations",
    ["vim.lsp.buf.references()"] = "LSP: list references",
    ["vim.lsp.codelens.run()"] = "LSP: run code lens",
    ["vim.lsp.buf.signature_help()"] = "LSP: signature help",
    ["vim.snippet.jump if active, otherwise <Tab>"] = "Snippet: jump to next field",
    ["vim.snippet.jump if active, otherwise <S-Tab>"] = "Snippet: jump to previous field",
}

-- Commands worth remembering; only listed when the command exists
local commands = {
    { "Lazy", "Plugin manager: update, sync and inspect plugins" },
    { "Mason", "Install and manage LSP servers, formatters and debuggers" },
    { "checkhealth", "Diagnose problems with Neovim and plugins" },
    { "ConformInfo", "Show which formatters run for the current file" },
    { "Telescope", "Open any Telescope picker by name" },
    { "Trouble", "Show diagnostics, references or quickfix in a panel" },
    { "LazyGit", "Open lazygit" },
    { "DiffviewOpen", "Diff working tree (or a given revision) in a new tab" },
    { "DiffviewFileHistory", "Git history of the repo, or of a file with %" },
    { "DiffviewClose", "Close diffview" },
    { "SessionSave", "Save the session for the current directory" },
    { "SessionRestore", "Restore the session for the current directory" },
    { "SessionSearch", "Pick a saved session to open" },
    { "SessionDelete", "Delete a saved session" },
    { "Fresh", "Delete the session for the current directory" },
    { "UndotreeToggle", "Toggle the undo history tree" },
    { "Neotest", "Run and inspect tests (run, summary, output)" },
    { "ClaudeCode", "Toggle the Claude Code terminal" },
    { "CloakToggle", "Show or hide secrets in .env files" },
    { "Inspect", "Show highlight groups under the cursor" },
    { "InspectTree", "Show the treesitter syntax tree of the buffer" },
    { "TSUpdate", "Update treesitter parsers" },
    { "Open", "Open a file or URL with the system handler" },
    { "wa", "Write all changed buffers (e.g. after an LSP rename)" },
}

local modes = { "n", "i", "x", "s", "o", "t" }

-- Neovim's [x / ]x defaults are described as bare ex commands (":bnext");
-- describe them from the key instead
local bracket_targets = {
    b = "buffer",
    q = "quickfix item",
    l = "location list item",
    a = "argument list file",
    t = "tag match",
    ["<C-Q>"] = "quickfix file",
    ["<C-L>"] = "location list file",
    ["<C-T>"] = "preview tag match",
}

local function describe(map)
    if not map.desc then
        return nil
    end
    if nicer_desc[map.desc] then
        return nicer_desc[map.desc]
    end
    local bracket, rest = map.lhs:match("^([%[%]])(.+)$")
    if bracket and map.desc:match("^:%a+$") then
        local target = bracket_targets[rest] or bracket_targets[rest:lower()]
        if target then
            local edge = rest:match("^%u$") ~= nil
            local word = bracket == "[" and (edge and "First" or "Previous") or (edge and "Last" or "Next")
            return word .. " " .. target .. " (" .. map.desc .. ")"
        end
    end
    return map.desc
end

local function display_lhs(lhs)
    local leader = vim.g.mapleader or "\\"
    if lhs:sub(1, #leader) == leader then
        lhs = "<leader>" .. lhs:sub(#leader + 1)
    end
    return (lhs:gsub(" ", "<Space>"))
end

local function collect_keymaps(bufnr)
    -- (mode, lhs) -> map; buffer-local maps override global ones
    local by_mode_lhs = {}
    for _, mode in ipairs(modes) do
        for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
            by_mode_lhs[mode .. map.lhs] = { mode = mode, map = map }
        end
        for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, mode)) do
            by_mode_lhs[mode .. map.lhs] = { mode = mode, map = map }
        end
    end

    -- merge the same key + description across modes into one entry
    local merged, order = {}, {}
    for _, item in pairs(by_mode_lhs) do
        local map = item.map
        local desc = describe(map)
        if desc and not desc:match("^:help ") and not map.lhs:match("<Plug>") then
            local key = map.lhs .. "\0" .. desc
            if not merged[key] then
                merged[key] = { lhs = display_lhs(map.lhs), desc = desc, modes = {} }
                table.insert(order, key)
            end
            merged[key].modes[item.mode] = true
        end
    end

    local entries = {}
    for _, key in ipairs(order) do
        local e = merged[key]
        local labels = {}
        for _, mode in ipairs(modes) do
            if e.modes[mode] then
                -- x + s together is what `v` means
                if mode == "x" and e.modes.s then
                    table.insert(labels, "v")
                elseif not (mode == "s" and e.modes.x) then
                    table.insert(labels, mode)
                end
            end
        end
        table.insert(entries, {
            kind = "map",
            label = table.concat(labels, " "),
            key = e.lhs,
            desc = e.desc,
            normal = e.modes.n,
        })
    end

    table.sort(entries, function(a, b)
        if a.desc:lower() ~= b.desc:lower() then
            return a.desc:lower() < b.desc:lower()
        end
        return a.key < b.key
    end)
    return entries
end

local function collect_commands()
    local entries = {}
    for _, cmd in ipairs(commands) do
        if vim.fn.exists(":" .. cmd[1]) ~= 0 then
            table.insert(entries, { kind = "cmd", label = "cmd", key = ":" .. cmd[1], desc = cmd[2], name = cmd[1] })
        end
    end
    return entries
end

function M.open()
    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")
    local entry_display = require("telescope.pickers.entry_display")

    local results = collect_keymaps(vim.api.nvim_get_current_buf())
    vim.list_extend(results, collect_commands())

    local key_width = 0
    for _, r in ipairs(results) do
        key_width = math.max(key_width, vim.fn.strdisplaywidth(r.key))
    end

    local displayer = entry_display.create({
        separator = "  ",
        items = { { width = 5 }, { width = math.min(key_width, 22) }, { remaining = true } },
    })

    pickers
        .new({}, {
            prompt_title = "Keymaps & Commands",
            finder = finders.new_table({
                results = results,
                entry_maker = function(r)
                    return {
                        value = r,
                        ordinal = r.key .. " " .. r.desc .. " " .. r.label,
                        display = function()
                            return displayer({
                                { r.label, "Comment" },
                                { r.key, "Identifier" },
                                r.desc,
                            })
                        end,
                    }
                end,
            }),
            sorter = conf.generic_sorter({}),
            previewer = false,
            sorting_strategy = "ascending",
            layout_config = { prompt_position = "top", width = 0.6, height = 0.7 },
            attach_mappings = function(prompt_bufnr)
                actions.select_default:replace(function()
                    local selection = action_state.get_selected_entry()
                    actions.close(prompt_bufnr)
                    if not selection then
                        return
                    end
                    local r = selection.value
                    if r.kind == "cmd" then
                        -- put the command on the command line so arguments can be added
                        vim.api.nvim_feedkeys(":" .. r.name .. " ", "n", false)
                    elseif r.normal then
                        local keys = r.key:gsub("^<leader>", vim.g.mapleader or "\\")
                        vim.api.nvim_feedkeys(vim.keycode(keys), "m", false)
                    end
                end)
                return true
            end,
        })
        :find()
end

return M
