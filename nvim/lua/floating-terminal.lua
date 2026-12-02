-- Toggleable floating terminal that keeps its shell between toggles.
local term_buf = nil
local term_win = nil

-- Centered floating window, 80% of the editor
local function window_config()
    local width = math.ceil(vim.o.columns * 0.8)
    local height = math.ceil(vim.o.lines * 0.8)

    return {
        style = "minimal",
        relative = "editor",
        width = width,
        height = height,
        row = math.ceil((vim.o.lines - height) / 2) - 1,
        col = math.ceil((vim.o.columns - width) / 2),
        border = "rounded",
        title = " Terminal ",
        title_pos = "center",
    }
end

local toggle

local function create_terminal()
    term_buf = vim.api.nvim_create_buf(false, true)
    term_win = vim.api.nvim_open_win(term_buf, true, window_config())
    vim.fn.jobstart(vim.o.shell, { term = true })
    vim.bo[term_buf].filetype = "terminal"

    vim.api.nvim_create_autocmd("BufDelete", {
        buffer = term_buf,
        once = true,
        callback = function()
            term_buf = nil
            term_win = nil
        end,
    })

    local opts = { buffer = term_buf, silent = true }
    vim.keymap.set("n", "<Esc>", "<Cmd>close<CR>", opts)
    vim.keymap.set("t", "<C-c>", toggle, opts)
    vim.keymap.set("t", "<leader>tt", toggle, opts)
end

toggle = function()
    if term_win and vim.api.nvim_win_is_valid(term_win) then
        vim.api.nvim_win_close(term_win, true)
        term_win = nil
        return
    end

    if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
        term_win = vim.api.nvim_open_win(term_buf, true, window_config())
    else
        create_terminal()
    end

    vim.cmd.startinsert()
end

vim.api.nvim_create_user_command("ToggleFloatTerminal", toggle, {})

vim.keymap.set("n", "<leader>tt", toggle, { desc = "Toggle floating terminal" })
