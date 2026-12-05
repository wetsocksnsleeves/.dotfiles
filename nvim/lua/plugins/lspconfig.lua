return {
    "neovim/nvim-lspconfig",
    vim.lsp.config("ruby_lsp", {
        cmd = { vim.fn.expand("~/.local/share/mise/shims/ruby-lsp") },
    }),
    vim.lsp.config("sorbet", {
        cmd = { vim.fn.expand("~/.local/share/mise/shims/srb"), "tc", "--lsp", "--disable-watchman" },
    }),
    vim.lsp.config("ts_ls", {
        cmd = {
            vim.fn.expand("~/.local/share/mise/installs/node/latest/bin/node"),
            vim.fn.expand("~/.local/share/mise/installs/node/latest/bin/typescript-language-server"),
            "--stdio",
        },
        -- Lets .ts files see the exports of imported .svelte components.
        init_options = {
            plugins = {
                {
                    name = "typescript-svelte-plugin",
                    location = vim.fn.expand("~/.local/share/mise/installs/node/latest/lib/node_modules/typescript-svelte-plugin"),
                },
            },
        },
    }),
    -- npm i -g svelte-language-server typescript-svelte-plugin (mise node)
    vim.lsp.config("svelte", {
        cmd = {
            vim.fn.expand("~/.local/share/mise/installs/node/latest/bin/node"),
            vim.fn.expand("~/.local/share/mise/installs/node/latest/bin/svelteserver"),
            "--stdio",
        },
    }),
    vim.lsp.config("rubocop", {
        enabled = false,
    }),
    vim.lsp.config("gopls", {
        cmd = { vim.fn.expand("~/.local/share/mise/shims/gopls") },
        settings = {
            gopls = {
                gofumpt = true,
                -- gopls filters completions on the server. Its default
                -- "Fuzzy" matcher treats a capital letter as the start of
                -- a word, so "FPri" matches nothing ("Fprintf" has no
                -- word break at "p").
                matcher = "CaseInsensitive",
            },
        },
    })
}
