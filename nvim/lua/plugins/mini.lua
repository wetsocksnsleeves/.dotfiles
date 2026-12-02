return {
    'nvim-mini/mini.nvim',
    version = '*',
    config = function()
        local surround = require('mini.surround')
        surround.setup(
            {
                mappings = {
                    add = 'ys', -- Add surrounding in Normal and Visual modes (vim-surround style)
                    delete = 'ds', -- Delete surrounding (vim-surround style)
                    -- Off: yf/yF/yh shadowed yank-to-char (yf,) and yank-left.
                    find = '',
                    find_left = '',
                    highlight = '',
                    replace = 'cs', -- Replace surrounding (vim-surround style)

                    suffix_last = 'l', -- Suffix to search with "prev" method
                    suffix_next = 'n', -- Suffix to search with "next" method
                },

            }
        )
    end
}
