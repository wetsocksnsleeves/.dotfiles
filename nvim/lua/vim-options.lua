vim.g.mapleader = " "

vim.o.termguicolors = true
vim.o.expandtab = true
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.autoindent = true
vim.o.colorcolumn = "80"
vim.o.number = true
vim.o.relativenumber = true

vim.o.spell = true
vim.o.spelllang = "en_us"
vim.o.scrolloff = 8
vim.o.splitright = true
vim.o.showmode = false

vim.diagnostic.config({ update_in_insert = true })

------ REMAPS ------
local map = vim.keymap.set

-- Quick python run
map("n", "<F5>", "<Cmd>!python3 %<CR>", { desc = "Run file with python3" })

-- Quick script permissions
map("n", "<leader>fx", "<Cmd>!chmod +x %<CR>", { desc = "Executable" })

-- Move through wrapped lines like normal
map("n", "k", function()
    return vim.v.count == 0 and "gk" or "k"
end, { expr = true })

map("n", "j", function()
    return vim.v.count == 0 and "gj" or "j"
end, { expr = true })

-- Copy pasta
-- Visual-mode P already replaces the selection without yanking it.
map("x", "<leader>p", "P", { desc = "Paste without reset" })
-- <leader>yy and <leader>dd fall out of these: <leader>y + y = "+yy.
map({ "n", "x" }, "<leader>y", '"+y', { desc = "Yank to clipboard" })
map({ "n", "x" }, "<leader>d", '"_d', { desc = "Delete to void" })

-- Find and replace + Un-highlight
map("n", "<leader>fr", ":%s//g<Left><Left>", { desc = "Find and replace" })
map("n", "<leader>nh", "<Cmd>nohlsearch<CR>", { desc = "Un-highlight" })

-- Line movement with indent
map("x", "J", ":m '>+1<CR>gv=gv", { silent = true, desc = "Move selection down" })
map("x", "K", ":m '<-2<CR>gv=gv", { silent = true, desc = "Move selection up" })

-- Keep cursor in middle while search
map("n", "n", "nzzzv")
map("n", "N", "Nzzzv")

-- Keep cursor in middle while jumping by half a page
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")

-- <C-c> to Esc (plain <C-c> skips InsertLeave autocmds)
map({ "i", "x" }, "<C-c>", "<Esc>")


-- Quality of life
map("n", "<leader>gp", function()
    vim.fn.setreg("+", vim.fn.expand("%:p"))
end, { desc = "Copy file path" })
map("n", "<leader>gl", function()
    vim.fn.setreg("+", vim.fn.expand("%:p") .. ":" .. vim.fn.line("."))
end, { desc = "Copy file path and line" })
