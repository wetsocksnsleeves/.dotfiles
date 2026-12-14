return {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    ---@type snacks.Config
    opts = {
        bigfile = { enabled = true },
        indent = { enabled = true },
        input = { enabled = true },
        -- Using telescope for this
        -- picker = { enabled = true },
        notifier = { enabled = true },
        quickfile = { enabled = true },
        scope = { enabled = true },
        -- scroll = { enabled = true },
        -- Floating terminal. Double <Esc> leaves terminal mode so the output
        -- can be selected and yanked; `q` in normal mode hides the window.
        terminal = {
            win = {
                position = "float",
                border = "rounded",
                width = 0.8,
                height = 0.8,
                title = " Terminal ",
                title_pos = "center",
            },
        },
        words = { enabled = true }
    },
    keys = {
        { "<leader>tt", function() Snacks.terminal.toggle() end, desc = "Toggle floating terminal" },
        { "<C-/>", function() Snacks.terminal.toggle() end, mode = { "n", "t" }, desc = "Toggle floating terminal" },
        -- Some terminals send <C-/> as <C-_>
        { "<C-_>", function() Snacks.terminal.toggle() end, mode = { "n", "t" }, desc = "which_key_ignore" },
    },
}
