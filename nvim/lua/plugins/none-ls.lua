return {
    "nvimtools/none-ls.nvim",
    config = function()
        local null_ls = require("null-ls")

        null_ls.setup({
            sources = {
                -- General purpose
                -- npm i -g prettier prettier-plugin-svelte (mise node)
                null_ls.builtins.formatting.prettier.with({
                    command = vim.fn.expand("~/.local/share/mise/shims/prettier"),
                    prefer_local = "node_modules/.bin",
                    extra_args = function(params)
                        local args = {
                            "--plugin=" .. vim.fn.expand(
                                "~/.local/share/mise/installs/node/latest/lib/node_modules/prettier-plugin-svelte/plugin.js"
                            ),
                        }
                        -- 4-space defaults only where the project has no
                        -- prettier config; CLI flags would override it.
                        local config = vim.fs.find({
                            ".prettierrc", ".prettierrc.json", ".prettierrc.yaml", ".prettierrc.yml",
                            ".prettierrc.js", ".prettierrc.cjs", ".prettierrc.mjs", ".prettierrc.toml",
                            "prettier.config.js", "prettier.config.cjs", "prettier.config.mjs",
                        }, { upward = true, path = vim.fs.dirname(params.bufname) })[1]
                        if not config then
                            vim.list_extend(args, { "--use-tabs=false", "--tab-width=4" })
                        end
                        return args
                    end,
                }),
                -- C
                null_ls.builtins.formatting.clang_format,
                -- Python
                null_ls.builtins.formatting.black.with({
                    extra_args = { "--line-length", "79" },
                }),
                null_ls.builtins.diagnostics.pylint.with({
                }),
                -- Go - gopls handles formatting (gofumpt), goimports fixes imports
                null_ls.builtins.formatting.goimports.with({
                    command = vim.fn.expand("~/.local/share/mise/shims/goimports"),
                }),
                null_ls.builtins.diagnostics.golangci_lint.with({
                    command = vim.fn.expand("~/.local/share/mise/shims/golangci-lint"),
                }),
            },
            autostart = true,
        })

        -- Key binds
        vim.keymap.set("n", "<leader>gf", function()
            print("File formatted")
            vim.lsp.buf.format()
        end, { desc = "Format file" })

        -- Format on write
        -- vim.api.nvim_create_autocmd("BufWritePre", {
        --     callback = function()
        --         vim.lsp.buf.format()
        --     end,
        -- })
    end,
}
