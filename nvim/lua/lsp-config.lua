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
    "copilot",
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
vim.keymap.set("n", "K", vim.lsp.buf.hover)
vim.keymap.set("n", "<leader>gr", "<CMD>Telescope lsp_references<CR>", { remap = true, desc = "Find references" })
vim.keymap.set("n", "<leader>gk", "<CMD>Telescope lsp_implementations<CR>", { remap = true, desc = "Find implementaions" })
vim.keymap.set("n", "<leader>gd", "<CMD>Telescope lsp_definitions<CR>", { remap = true, desc = "Find definitions"})
vim.keymap.set({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, opts)
vim.keymap.set("n", "<space>rn", vim.lsp.buf.rename, {desc = "Rename"})
