-- File explorer: a tree with git status, a preview beside it
-- when the editor is wide enough, and file operations
-- (a add, d delete, r rename, c copy, m move, y/p yank and paste, P toggle preview).

-- below this width the tree and the preview would both be too cramped
local MIN_COLUMNS_FOR_PREVIEW = 120

local function open_explorer()
    -- snacks keeps one explorer at a time and would just close an open one
    for _, existing in ipairs(Snacks.picker.get({ source = "explorer" })) do
        existing:close()
    end

    Snacks.picker.explorer({
        -- a function replaces the source's full-screen layout instead of merging into it
        layout = function()
            return {
                preset = "default",
                preview = vim.o.columns >= MIN_COLUMNS_FOR_PREVIEW,
            }
        end,
    })
end

-- git reports a directory as ignored only when a rule matches the directory itself
-- (`build/`); one that merely holds nothing but ignored entries (`*.log`, `cache/*`)
-- would stay in the normal color, so mark those ignored too after each git update
local function mark_fully_ignored_dirs()
    local git = require("snacks.explorer.git")
    local Tree = require("snacks.explorer.tree")
    local update = git._update
    local marked_before = {} ---@type table<string, table<string, true>> per cwd

    git._update = function(cwd, results)
        local changed = update(cwd, results)
        local top = Tree:find(cwd)

        -- every directory above an ignored entry, up to (not including) the cwd
        local ignored, candidates = {}, {}
        Tree:walk(top, function(node)
            if node.ignored then
                ignored[node.path] = true
                local dir = node.parent
                while dir and dir ~= top and not candidates[dir.path] do
                    candidates[dir.path] = dir
                    dir = dir.parent
                end
            end
        end, { all = true })

        -- deepest first, so a directory holding only fully ignored subdirectories counts too
        local paths = vim.tbl_keys(candidates)
        table.sort(paths, function(a, b)
            return #a > #b
        end)
        local marked = {}
        for _, path in ipairs(paths) do
            local any, all_ignored = false, true
            for name in vim.fs.dir(path) do
                any = true
                if not ignored[path .. "/" .. name] then
                    all_ignored = false
                    break
                end
            end
            if any and all_ignored then
                candidates[path].ignored = true
                ignored[path] = true
                marked[path] = true
            end
        end

        -- snacks only redraws when its own update changed something
        local before = marked_before[cwd] or {}
        marked_before[cwd] = marked
        return changed or not vim.deep_equal(before, marked)
    end
end

return {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    config = function(_, opts)
        require("snacks").setup(opts)
        mark_fully_ignored_dirs()
    end,
    opts = {
        -- opening a directory (`nvim .`, `:e some/dir`) shows the explorer instead of netrw
        explorer = { replace_netrw = true },
        picker = {
            sources = {
                -- full screen like netrw, and gone once a file is opened (also for <C-p>)
                explorer = {
                    auto_close = true,
                    -- show dotfiles (H toggles) and gitignored files like .env (I toggles)
                    hidden = true,
                    ignored = true,
                    -- color folders by the git state of their contents, also when expanded
                    git_status_open = true,
                    jump = { close = true },
                    layout = {
                        preview = false,
                        fullscreen = true,
                        layout = {
                            box = "vertical",
                            border = "none",
                            { win = "input", height = 1, border = "bottom", title = "{title} {live} {flags}" },
                            { win = "list", border = "none" },
                        },
                    },
                },
            },
            icons = {
                -- plain characters, as this config has no Nerd Font icons
                files = {
                    dir = "▸ ",
                    dir_open = "▾ ",
                    file = "  ",
                },
                git = {
                    staged = "S",
                    added = "A",
                    deleted = "D",
                    ignored = "!",
                    modified = "M",
                    renamed = "R",
                    unmerged = "U",
                    untracked = "?",
                },
            },
        },
    },
    keys = {
        { "<C-p>", open_explorer, desc = "File explorer" },
    },
}
