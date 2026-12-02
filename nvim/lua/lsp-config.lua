-- vim.lsp.set_log_level 'debug'

-- Load LSP server configs before enabling (cmd overrides, etc.)
require("plugins.lspconfig")

-- Using nvim-lspconfig for default lsp configurations
vim.lsp.enable({
    "lua_ls",
    "ts_ls",
    "svelte",
    "tailwindcss",
    "pyright",
    "clangd",
    "ruby_lsp",
    "sorbet",
    "tinymist",
    "harper_ls",
    "hls",
    "gopls"
})

local severity = vim.diagnostic.severity

vim.diagnostic.config({
    signs = {
        text = {
            [severity.ERROR] = "󰅜 ",
            [severity.WARN] = " ",
            [severity.HINT] = "󰠠 ",
            [severity.INFO] = " ",
        }
    }
})

-- Key bindings
-- Nvim already maps these in LSP buffers: K (hover), grn (rename),
-- gra (code action), grr (references), gri (implementation),
-- grt (type definition), gO (document symbols), <C-s> in insert (signature).
-- The ones below are extra aliases, set per buffer so they only exist where
-- an LSP client is attached.
vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("user_lsp_keymaps", { clear = true }),
    callback = function(ev)
        local function map(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, desc = desc })
        end

        map("n", "<leader>gr", "<Cmd>Telescope lsp_references<CR>", "Find references")
        map("n", "<leader>gk", "<Cmd>Telescope lsp_implementations<CR>", "Find implementations")
        map("n", "<leader>gd", "<Cmd>Telescope lsp_definitions<CR>", "Find definitions")
        map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
        map("n", "<leader>rn", vim.lsp.buf.rename, "Rename")
    end,
})
