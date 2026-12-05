-- Inline ghost-text completion from a local Ollama model.
-- Needs `ollama serve` running and `ollama pull qwen2.5-coder:3b-base`.
-- To turn it off on one machine: touch ~/.local/share/nvim/no-ai-completion
return {
    {
        'milanglacier/minuet-ai.nvim',
        dependencies = { 'nvim-lua/plenary.nvim' },
        cond = vim.fn.filereadable(vim.fn.stdpath('data') .. '/no-ai-completion') == 0,
        event = 'InsertEnter',
        config = function()
            require('minuet').setup({
                provider = 'openai_fim_compatible',
                -- One suggestion at a time keeps a local 3B model responsive.
                n_completions = 1,
                -- Characters of surrounding buffer sent as prefix + suffix.
                context_window = 2048,
                request_timeout = 5,
                provider_options = {
                    openai_fim_compatible = {
                        name = 'Ollama',
                        end_point = 'http://localhost:11434/v1/completions',
                        -- Ollama ignores the key, but minuet needs a non-empty one.
                        api_key = function() return 'ollama' end,
                        model = 'qwen2.5-coder:3b-base',
                        optional = {
                            max_tokens = 96,
                            top_p = 0.9,
                        },
                    },
                },
                virtualtext = {
                    auto_trigger_ft = { '*' },
                    keymap = {
                        -- Tab belongs to blink.cmp, so accept with <C-y>.
                        accept = '<C-y>',
                        accept_line = '<A-l>',
                        next = '<A-]>',
                        prev = '<A-[>',
                        dismiss = '<A-e>',
                    },
                },
            })
        end,
    },
}
