-- Markdown list helpers. bullets.vim (configured in init.lua) already handles:
--   <Enter>/o  continue the list marker
--   <leader>x  toggle [ ] <-> [x]  (nested: checks children, updates parents)
--   <C-t>/<C-d> (and Tab/S-Tab in insert) indent/dedent
-- This file only adds what bullets.vim lacks: adding/removing the checkbox itself.

-- Neovim's built-in ftplugin/markdown.vim forces tabstop/shiftwidth to 4.
-- Markdown nests at 2 spaces per level, and 4 spaces under a non-list line is
-- an indented code block, so a 4-space list silently stops being a list.
-- This file loads after the built-in, so these win.
vim.opt_local.tabstop = 2
vim.opt_local.shiftwidth = 2
vim.opt_local.expandtab = true

-- Tab/S-Tab on a numbered item: shift it one level and pick the marker from
-- the indent depth: 1. -> a. -> i. -> "-". bullets.vim picks the marker from
-- the item above instead, so pressing Tab twice on one line stayed "a.".
-- If an item already sits above at the new depth, copy its marker instead,
-- for "-" items too. Then renumber, so the new item counts from its
-- siblings. Plain text just shifts, like <C-t>/<C-d>.
local depth_marker = { "1", "a", "i" }

-- The marker of the item above at this indent ("1.", "a)", "-"), if any.
-- Skips deeper lines and blanks; stops at a shallower line.
local function sibling_marker(row, ind)
  for r = row - 1, 1, -1 do
    local t = vim.fn.getline(r)
    if t:match("%S") then
      local lead = #t:match("^%s*")
      if lead < ind then return nil end
      if lead == ind then
        return t:match("^%s*(%w+[.)]) ") or t:match("^%s*([-*+]) ")
      end
    end
  end
end

local function shift_item(dir)
  local text = vim.fn.getline(".")
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local sw = vim.fn.shiftwidth()
  local ind, closure, rest = text:match("^(%s*)%w+([.)]) (.*)$")
  local bind, bullet, brest = text:match("^(%s*)([-*+]) (.*)$")
  if ind or bind then
    -- A list item: shift it, then take the marker of the item above at the
    -- new depth, so "- x" dedented next to "1. y" becomes "2. x".
    ind = ind or bind
    rest = rest or brest
    if dir < 0 and #ind == 0 then return end
    local new_ind = math.max(0, #ind + dir * sw)
    local head = sibling_marker(row, new_ind)
    if not head then
      if bullet then
        head = bullet
      else
        local marker = depth_marker[math.floor(new_ind / sw) + 1]
        head = marker and (marker .. closure) or "-"
      end
    end
    vim.fn.setline(row, string.rep(" ", new_ind) .. head .. " " .. rest)
    if head:match("%w") then vim.cmd("silent! RenumberList") end
  else
    local lead = text:match("^%s*")
    local body = text:sub(#lead + 1)
    vim.fn.setline(row, string.rep(" ", math.max(0, #lead + dir * sw)) .. body)
  end
  local now = vim.fn.getline(row)
  vim.api.nvim_win_set_cursor(0, { row, math.max(0, col + #now - #text) })
end

vim.keymap.set("i", "<Tab>", function() shift_item(1) end, { buffer = true, desc = "indent list item" })
vim.keymap.set("i", "<S-Tab>", function() shift_item(-1) end, { buffer = true, desc = "dedent list item" })

-- bullets.vim only renumbers through its own keys (o, Enter, Tab, >>).
-- After any other edit next to a numbered item (dd, x, p, visual d...),
-- renumber the list. undojoin folds it into that edit, so one `u` undoes
-- both. Skip undo/redo, or `u` would renumber again and fight you.
vim.api.nvim_create_autocmd("TextChanged", {
  buffer = 0,
  callback = function()
    local ut = vim.fn.undotree()
    if ut.seq_cur ~= ut.seq_last then return end
    local l = vim.fn.line(".")
    local function numbered(n) return vim.fn.getline(n):match("^%s*%d+[.)] ") end
    if not (numbered(l) or numbered(l - 1) or numbered(l + 1)) then return end
    local view = vim.fn.winsaveview()
    pcall(vim.cmd, "undojoin")
    vim.cmd("silent! RenumberList")
    vim.fn.winrestview(view)
  end,
})

-- <leader>X: "- item" <-> "- [ ] item"  (removes [x] too)
local function checkbox_add_remove(lnum)
  local line = vim.fn.getline(lnum)
  local new
  if line:match("^%s*[-*+] %[.%] ") then
    new = line:gsub("%[.%] ", "", 1)
  elseif line:match("^%s*[-*+] ") then
    new = line:gsub("^(%s*[-*+] )", "%1[ ] ", 1)
  end
  if new then vim.fn.setline(lnum, new) end
end

vim.keymap.set("n", "<leader>X", function()
  checkbox_add_remove(vim.fn.line("."))
end, { buffer = true, desc = "add/remove checkbox" })

vim.keymap.set("x", "<leader>X", function()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then first, last = last, first end
  for lnum = first, last do
    checkbox_add_remove(lnum)
  end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
end, { buffer = true, desc = "add/remove checkboxes" })
