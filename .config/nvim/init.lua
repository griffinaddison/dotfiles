-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out,                            "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

--- Set up leader keys
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"                     -- todo: understand this
vim.opt.guifont = "JetBrainsMono Nerd Font:h14" -- Adjust the size (h14)

--- General settings

-- disable netrw file explorer in favor of nvim-tree
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- vim-smoothie linear scroll
vim.g.smoothie_exponential_factor = 1.0


vim.api.nvim_set_option("clipboard", "unnamedplus") -- Merge nvim and linux clipboards

-- In Rex on a remote box (hub), yanks go to the Mac clipboard over OSC 52.
-- Rex never answers OSC 52 reads, so nvim reads back its own last copy
-- instead of waiting for a reply that never comes.
-- `p`/`P` ask the Rex app to paste the Mac clipboard, the same as Cmd-V; nvim
-- takes a paste in Normal mode like a put. If the last thing copied was an
-- nvim yank (no focus change since), use the normal put so linewise yanks
-- (yy) still paste as lines.
if vim.env.TERM_PROGRAM == "rex" and vim.fn.has("mac") == 0 then
  local osc52 = require("vim.ui.clipboard.osc52")
  local last = { { "" }, "v" }
  local function copy(reg)
    local send = osc52.copy(reg)
    return function(lines, regtype)
      last = { lines, regtype }
      send(lines, regtype)
    end
  end
  local function paste() return last end
  vim.g.clipboard = {
    name = "rex-osc52",
    copy = { ["+"] = copy("+"), ["*"] = copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }

  if vim.fn.executable("rex") == 1 then
    local own_yank = false
    -- Several Macs can be connected. Paste from the app that has this pane's
    -- session open, newest connection first. Look it up on every paste, so
    -- switching Macs just works.
    local function find_client()
      local ok_w, me = pcall(vim.json.decode, vim.fn.system({ "rex", "whoami", "--json" }))
      local session = ok_w and type(me) == "table" and me.session_id or nil
      local ok, data = pcall(vim.json.decode, vim.fn.system({ "rex", "client", "ls", "--json" }))
      if not ok or type(data) ~= "table" then return nil end
      local best, best_rank
      for _, c in ipairs(data.clients or {}) do
        local info = c.info or {}
        if info.kind == "app" then
          local has = session and vim.tbl_contains(c.session_ids or {}, session) and 1 or 0
          local rank = has .. (c.connected_at or "")
          if not best_rank or rank > best_rank then best, best_rank = info.label or c.client_id, rank end
        end
      end
      return best
    end
    vim.api.nvim_create_autocmd("TextYankPost", { callback = function() own_yank = true end })
    vim.api.nvim_create_autocmd("FocusLost", { callback = function() own_yank = false end })
    local function rex_put(key)
      return function()
        if own_yank or vim.v.register ~= '"' and vim.v.register ~= "+" then
          return vim.api.nvim_feedkeys(vim.v.count1 .. key, "n", false)
        end
        local rex_client = find_client()
        if not rex_client then return vim.api.nvim_feedkeys(key, "n", false) end
        vim.fn.jobstart({ "rex", "do", "-C", rex_client, "pane.paste" })
      end
    end
    vim.keymap.set("n", "p", rex_put("p"), { desc = "Paste Mac clipboard via Rex" })
    vim.keymap.set("n", "P", rex_put("P"), { desc = "Paste Mac clipboard via Rex" })
  end
end
vim.opt.tabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true -- turn tab into space, to prevent different editors (and github) from screwing up spacing w/ different tab -> space ratio
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- Truecolor is required, not just cosmetic: snacks.image draws inline images
-- with kitty unicode placeholders, which carry the image id in each cell's
-- 24-bit foreground color. With termguicolors off nvim emits plain ANSI, the
-- id never arrives, and Ghostty reserves the space but paints nothing.
-- Set this back to false to inherit the terminal/tmux 16-color palette, at the
-- cost of inline images. A theme (bamboo, below) is optional either way.
vim.opt.termguicolors = true

-- -- Enable autoindent (match prev line indent) and smartindent (auto indent after : and stuff)
-- vim.opt.autoindent = true
-- vim.opt.smartindent = true

-- <leader><Tab><Tab> to show tabs
vim.opt.listchars = "tab:▷▷⋮"
vim.api.nvim_set_keymap('n', '<Leader><Tab><Tab>', ':set invlist<CR>', { noremap = true, silent = true })


-- :bnext, :bprev
vim.keymap.set('n', '[b', ':bprev<CR>', { noremap = true, silent = true })
vim.keymap.set('n', ']b', ':bnext<CR>', { noremap = true, silent = true })


-- vim.keymap.set("n", "<C-h>", "<C-w>h", { noremap = true, silent = true })
-- vim.keymap.set("n", "<C-j>", "<C-w>j", { noremap = true, silent = true })
-- vim.keymap.set("n", "<C-k>", "<C-w>k", { noremap = true, silent = true })
-- vim.keymap.set("n", "<C-l>", "<C-w>l", { noremap = true, silent = true })

---- smart-splits.nvim
-- recommended mappings
-- resizing splits
-- these keymaps will also accept a range,
-- for example `10<A-h>` will `resize_left` by `(10 * config.default_amount)`


-- tab and shift tab indents in insert mode for markdown
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    -- Tab/S-Tab in insert mode live in after/ftplugin/markdown.lua.
    -- auto indent: match prev line; smart indent: indent after : and stuff
    vim.opt_local.autoindent = true
    vim.opt_local.smartindent = true
  end,
})
vim.keymap.set("n", "<C-n>", ":NvimTreeToggle<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "<leader>e", ":NvimTreeFocus<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "<leader>f", ":Telescope find_files<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "<leader>g", ":Telescope live_grep<CR>", { noremap = true, silent = true })
vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, { noremap = true, silent = true })


vim.keymap.set("n", "<leader>h", ":ClangdSwitchSourceHeader<CR>",
  { noremap = true, silent = true, desc = "Switch between source and header" })
-- vim.keymap.set("n", "<leader>lr", ":LspRestart<CR>", { noremap = true, silent = true })

vim.keymap.set("n", "<leader>b", "<cmd>Telescope buffers<CR>", { noremap = true, silent = true })   -- List open buffers
vim.keymap.set("n", "<leader>rf", "<cmd>Telescope oldfiles<CR>", { noremap = true, silent = true }) -- List recent files

vim.keymap.set("n", "-", "<cmd>Oil<CR>", { noremap = true, silent = true, desc = "Open Oil file explorer" })

-- Toggle comment for the current line
vim.keymap.set("n", "<leader>/", "<cmd>lua require('Comment.api').toggle.linewise.current()<CR>",
  { noremap = true, silent = true })

-- Toggle comment for a visual selection
vim.keymap.set("v", "<leader>/", "<esc><cmd>lua require('Comment.api').toggle.linewise(vim.fn.visualmode())<CR>",
  { noremap = true, silent = true })

-- gitsigns stuff
vim.keymap.set("n", "<leader>sh", function() require("gitsigns").stage_hunk() end,
  { noremap = true, silent = true, desc = "Stage Hunk" })
vim.keymap.set("n", "<leader>ush", function() require("gitsigns").undo_stage_hunk() end,
  { noremap = true, silent = true, desc = "Undo Stage Hunk" })
vim.keymap.set("n", "<leader>rh", function() require("gitsigns").reset_hunk() end,
  { noremap = true, silent = true, desc = "Reset Hunk" })
vim.keymap.set("v", "<leader>sh", function() require("gitsigns").stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end,
  { noremap = true, silent = true, desc = "Stage Hunk (Visual)" })
vim.keymap.set("v", "<leader>ush",
  function() require("gitsigns").undo_stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end,
  { noremap = true, silent = true, desc = "Stage Hunk (Visual)" })
vim.keymap.set("v", "<leader>rh", function() require("gitsigns").reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end,
  { noremap = true, silent = true, desc = "Reset Hunk (Visual)" })
-- vim.keymap.set("n", "<leader>gsS", function() require("gitsigns").stage_buffer() end, { noremap = true, silent = true, desc = "Stage Buffer" })
-- vim.keymap.set("n", "<leader>ush", function() require("gitsigns").undo_stage_hunk() end, { noremap = true, silent = true, desc = "Undo Stage Hunk" })
-- vim.keymap.set("n", "<leader>gsR", function() require("gitsigns").reset_buffer() end, { noremap = true, silent = true, desc = "Reset Buffer" })
vim.keymap.set("n", "<leader>vh", function() require("gitsigns").preview_hunk_inline() end,
  { noremap = true, silent = true, desc = "Preview Hunk Inline" })
vim.keymap.set("n", "<leader>nh", function() require("gitsigns").next_hunk() end,
  { noremap = true, silent = true, desc = "Next Hunk" })
vim.keymap.set("n", "<leader>ph", function() require("gitsigns").prev_hunk() end,
  { noremap = true, silent = true, desc = "Prev Hunk" })
-- vim.keymap.set("n", "<leader>gsb", function() require("gitsigns").blame_line({ full = true }) end, { noremap = true, silent = true, desc = "Blame Line (Full)" })
vim.keymap.set("n", "<leader>tb", function() require("gitsigns").toggle_current_line_blame() end,
  { noremap = true, silent = true, desc = "Toggle Current Line Blame" })
-- vim.keymap.set("n", "<leader>gsd", function() require("gitsigns").diffthis() end, { noremap = true, silent = true, desc = "Diff This" })
-- vim.keymap.set("n", "<leader>gsD", function() require("gitsigns").diffthis("~") end, { noremap = true, silent = true, desc = "Diff This (~)" })

-- -- folding
-- vim.keymap.set("n", "zR", function() require("ufo").openAllFolds() end, { noremap = true, silent = true, desc = "Open All Folds" })
-- vim.keymap.set("n", "zM", function() require("ufo").closeAllFolds() end, { noremap = true, silent = true, desc = "Close All Folds" })
-- vim.keymap.set("n", "zr", function() require("ufo").openFoldsExceptKinds() end, { noremap = true, silent = true, desc = "Open Fold Levels" })
-- vim.keymap.set("n", "zm", function() require("ufo").closeFoldsWith() end, { noremap = true, silent = true, desc = "Close Fold Levels" })

vim.keymap.set("n", "<leader>td", function() require("gitsigns").toggle_deleted() end,
  { noremap = true, silent = true, desc = "Toggle Deleted" })

-- How much to 'conceal' formatting characters in, for example, .md files. 0, 1, or 2
vim.opt.conceallevel = 1


-- Cellular automation
vim.keymap.set("n", "<leader><leader><leader>", "<cmd>CellularAutomaton make_it_rain<CR>")


-- Tab and Shift-Tab for tab navigation in Normal mode
vim.keymap.set('n', '<leader><Tab>', ':tabnext<CR>', { desc = 'Go to next tab page' })
vim.keymap.set('n', '<leader><S-Tab>', ':tabprevious<CR>', { desc = 'Go to previous tab page' })


-- folding
vim.o.foldcolumn = "1"    -- Show fold column
vim.o.foldlevel = 99      -- Set a high fold level to keep folds open by default
vim.o.foldlevelstart = 99 -- Start with all folds open
vim.o.foldenable = true   -- Enable folding


-- Use docker ls for these file names:
vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
  pattern = { "*docker-compose.yaml", "*docker-compose.yml" },
  callback = function()
    vim.bo.filetype = "yaml.docker-compose"
  end,
})
vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
  pattern = { "Dockerfile*", "*/Dockerfile*" }, -- Covers Dockerfile, Dockerfile.dev, etc.
  callback = function()
    vim.bo.filetype = "dockerfile"
  end,
})



-- Vault syncing (jrnl, kb).
--
-- Commit and push on save, pull on open. Runs ~/.local/bin/git-sync, which
-- ships in this dotfiles repo. It replaces git-auto-sync, which had to be
-- installed separately on every machine — and often wasn't, so the sync failed
-- silently inside the jobstart callback.
local vaults = {
  { path = vim.fn.expand("~") .. "/jrnl" },
  { path = vim.fn.expand("~") .. "/kb" },
}

local VaultSync = vim.api.nvim_create_augroup("VaultSync", { clear = true })

local function sync(vault_path, name)
  local output = {}
  local function collect(_, data)
    for _, line in ipairs(data or {}) do
      if line ~= "" then table.insert(output, line) end
    end
  end
  vim.fn.jobstart({ "git-sync", vault_path }, {
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = collect,
    on_stderr = collect,
    on_exit = function(_, code)
      -- Only speak up when something needs attention. A notification on every
      -- save is noise when you're saving every few seconds.
      if code == 0 then return end
      vim.schedule(function()
        local msg = code == 3
            and (name .. ": conflicts need resolving by hand\n" .. table.concat(output, "\n"))
            or (name .. ": sync FAILED (exit " .. code .. ")\n" .. table.concat(output, "\n"))
        vim.notify(msg, vim.log.levels.ERROR, { title = "git-sync" })
      end)
    end,
  })
end

for _, vault in ipairs(vaults) do
  local name = vim.fn.fnamemodify(vault.path, ":t")

  -- sync on save
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = VaultSync,
    pattern = vault.path .. "/*",
    callback = function() sync(vault.path, name) end,
  })

  -- sync on open. async, unlike the old blocking git-auto-sync call — a pull
  -- on a repo with big PDFs shouldn't freeze :e. The checktime timer below
  -- reloads the buffer once the pull lands.
  vim.api.nvim_create_autocmd("BufReadPre", {
    group = VaultSync,
    pattern = vault.path .. "/*",
    callback = function() sync(vault.path, name) end,
  })
end

-- Note buffers: the two vaults, plus ~/todo.md. todo.md is a loose file, not in
-- any repo, because it lives on work laptops. It gets the editing options but
-- not the syncing.
--
-- Nothing here wraps. kb sets `*.md merge=union` in .gitattributes, so notes
-- there are written one sentence per line. Union merges line by line, so
-- sentence-per-line means two people editing different sentences of the same
-- paragraph merge cleanly instead of duplicating. Those lines are long, so they
-- run off the right edge. One screen line per sentence makes the sentence
-- breaks obvious. `:setl wrap` turns it back on for one buffer.
local note_patterns = { vim.fn.expand("~") .. "/todo.md" }
for _, vault in ipairs(vaults) do
  table.insert(note_patterns, vault.path .. "/*.md")
end

vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
  group = VaultSync,
  pattern = note_patterns,
  callback = function()
    vim.opt_local.swapfile = false
    vim.opt_local.undofile = true
    vim.opt_local.wrap = false
    vim.opt_local.linebreak = false
  end,
})

-- Reload buffers when a sync (or Obsidian, or another machine) rewrites a file
-- underneath us. Without this you sit on a stale buffer and the next :w
-- overwrites what was pulled.
--
-- A plain CursorHold autocmd would work, but its rate is `updatetime`, which is
-- global — turning it down to catch file changes fast also makes every other
-- CursorHold consumer (LSP hover, diagnostics, gitsigns) fire that often. A
-- timer keeps the fast polling scoped to vault buffers.
vim.opt.autoread = true

local function in_vault(bufname)
  for _, vault in ipairs(vaults) do
    if bufname:sub(1, #vault.path + 1) == vault.path .. "/" then return true end
  end
  return false
end

local function checktime_if_vault()
  -- checktime in cmdline mode or the cmdwin throws.
  if vim.fn.mode() ~= "c" and vim.fn.getcmdwintype() == "" then
    if in_vault(vim.api.nvim_buf_get_name(0)) then
      pcall(vim.cmd.checktime)
    end
  end
end

local checktime_timer = vim.uv.new_timer()
checktime_timer:start(1000, 1000, vim.schedule_wrap(checktime_if_vault))

-- Catch changes the moment you come back to the window, without waiting a tick.
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "TermLeave" }, {
  group = VaultSync,
  callback = checktime_if_vault,
})

-- Renaming a note in Obsidian leaves nvim holding a path that no longer exists.
-- autoread doesn't cover this: nvim keeps the buffer and :w writes the file back
-- out, so you end up with both names. That's how tech/roadmap.md came back after
-- being renamed to "initial roadmap.md".
--
-- If the file is gone and the buffer has nothing unsaved, the buffer holds
-- nothing the disk doesn't. Close it, no question asked. The checktime timer
-- above means this happens about a second after the rename.
vim.api.nvim_create_autocmd("FileChangedShell", {
  group = VaultSync,
  callback = function(a)
    if vim.v.fcs_reason ~= "deleted" or not in_vault(a.file) then return end
    vim.v.fcs_choice = ""
    if vim.bo[a.buf].modified then
      -- Unsaved work, so we can't just drop it. Warn without blocking; the
      -- BufWritePre guard below asks properly if you try to write.
      --
      -- Once per buffer. checktime keeps firing this event every second for as
      -- long as the file is missing, and a notification a second is unusable.
      if vim.b[a.buf].vault_warned_deleted then return end
      vim.b[a.buf].vault_warned_deleted = true
      vim.schedule(function()
        vim.notify(a.file .. "\nrenamed or deleted elsewhere, buffer has unsaved changes",
          vim.log.levels.WARN, { title = "vault" })
      end)
    else
      vim.schedule(function()
        pcall(vim.api.nvim_buf_delete, a.buf, { force = false })
        vim.notify(vim.fn.fnamemodify(a.file, ":t") .. ": closed, renamed elsewhere",
          vim.log.levels.INFO, { title = "vault" })
      end)
    end
  end,
})

-- The one case the rule above can't decide: the file is gone AND you have
-- unsaved edits. Writing resurrects a file someone deleted on purpose; not
-- writing throws away your work. Ask.
vim.api.nvim_create_autocmd("BufReadPost", {
  group = VaultSync,
  callback = function(a)
    if in_vault(a.file) then vim.b[a.buf].vault_existed = true end
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = VaultSync,
  callback = function(a)
    if not (vim.b[a.buf].vault_existed and in_vault(a.file)) then return end
    if vim.uv.fs_stat(a.file) then return end
    local choice = vim.fn.confirm(
      a.file .. "\nwas deleted or renamed outside nvim. Write it back anyway?",
      "&Write\n&Cancel", 2, "Warning")
    if choice ~= 1 then
      error("vault: write cancelled, file was renamed elsewhere")
    end
  end,
})

-- disable line wrapping in md file for readability
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    vim.opt_local.wrap = false
  end,
})

-- With nowrap, typing at the end of a long line scrolls the view right. Then
-- Enter (or o) jumps the cursor back to the indent, and vim scrolls left only
-- until the cursor is visible, so the indent ends up hidden at the left edge.
-- Whenever the cursor fits with the view scrolled fully left, scroll fully left.
vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
  callback = function()
    if vim.wo.wrap then return end
    local view = vim.fn.winsaveview()
    if view.leftcol == 0 then return end
    local textoff = vim.fn.getwininfo(vim.api.nvim_get_current_win())[1].textoff
    local width = vim.api.nvim_win_get_width(0) - textoff
    if vim.fn.virtcol(".") < width then
      vim.fn.winrestview({ leftcol = 0 })
    end
  end,
})


-- make smart splits work in oil.nvim window
vim.api.nvim_create_autocmd("FileType", {
  pattern = "oil",
  callback = function()
    local smart_splits = require("smart-splits")
    -- Remap inside oil.nvim buffer
    vim.keymap.set("n", "<C-h>", smart_splits.move_cursor_left, { buffer = true })
    vim.keymap.set("n", "<C-j>", smart_splits.move_cursor_down, { buffer = true })
    vim.keymap.set("n", "<C-k>", smart_splits.move_cursor_up, { buffer = true })
    vim.keymap.set("n", "<C-l>", smart_splits.move_cursor_right, { buffer = true })
  end,
})





vim.diagnostic.config({
  virtual_text = {
    prefix = "●",
    spacing = 4, -- Space between code and virtual text
    severity_sort = true,
    format = function(diagnostic)
      local severity_map = {
        [vim.diagnostic.severity.ERROR] = "ERROR",
        [vim.diagnostic.severity.WARN] = "WARN",
        [vim.diagnostic.severity.INFO] = "INFO",
        [vim.diagnostic.severity.HINT] = "HINT",
      }
      -- Prepend the severity name to the message
      local severity_label = severity_map[diagnostic.severity] or "UNKNOWN"
      return string.format("%s", severity_label)
    end,
  },
  float = {
    source = "always", -- Show the source of the diagnostic in floating windows
    severity_sort = true,
  },
  signs = true,             -- Show diagnostic signs in the sign column
  underline = true,         -- Underline diagnostics in the code
  update_in_insert = false, -- Update diagnostics only after leaving insert mode
})



-- Gitsigns: Define the helper for visual mode operations
local function gitsigns_visual_op(op)
  return function()
    return require('gitsigns')[op]({ vim.fn.line("."), vim.fn.line("v") })
  end
end




--- Setup lazy.nvim
require("lazy").setup({
  spec = {
    -- add your plugins here

    {
      "max397574/better-escape.nvim",
      event = "InsertEnter",
      config = function()
        require("better_escape").setup({
          timeout = 150,
          default_mappings = false,
          mappings = {
            i = {
              j = { j = "<Esc>", k = "<Esc>" },
              k = { j = "<Esc>" },
            },
          },
        })
      end,
    },

    {
      "folke/flash.nvim",
      event = "VeryLazy",
      ---@type Flash.Config
      opts = {},
      -- stylua: ignore
      keys = {
        { "s",     mode = { "n", "x", "o" }, function() require("flash").jump() end,              desc = "Flash" },
        { "S",     mode = { "n", "x", "o" }, function() require("flash").treesitter() end,        desc = "Flash Treesitter" },
        { "r",     mode = "o",               function() require("flash").remote() end,            desc = "Remote Flash" },
        { "R",     mode = { "o", "x" },      function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
        { "<c-s>", mode = { "c" },           function() require("flash").toggle() end,            desc = "Toggle Flash Search" },
      },
    },

    -- file explorer
    {
      "nvim-tree/nvim-tree.lua",
      version = "*",
      lazy = false,
      dependencies = {
        "nvim-tree/nvim-web-devicons",
      },
      config = function()
        require("nvim-tree").setup({
          git = {
            enable = true,
            ignore = false, -- ensure git-ignored files are shown (like build)	
          },
          view = { relativenumber = true },
        })
      end,
    },



    -- Syntax tree: more advanced syntax highlighting
    {
      "nvim-treesitter/nvim-treesitter",
      build = ":TSUpdate",
      opts = {
        highlight = {
          enable = true,
          additional_vim_regex_highlighting = false,
        },
        ensure_installed = { "lua", "cpp", "python", "markdown", "markdown_inline"},
      }
    },

    {
      'nvim-treesitter/nvim-treesitter-context',
      config = function()
        require('treesitter-context').setup {
          -- Your custom configurations go here
          mode = 'topline',
          max_lines = 10,
          trim_scope = 'outer',
          -- ... other options ...
        }
      end,
    },

    { 'nvim-lua/plenary.nvim' },


    -- Fuzzy finder (for files and words)
    {
      "nvim-telescope/telescope.nvim",
      dependencies = { "nvim-lua/plenary.nvim" },
      config = function()
        require("telescope").setup({
          defaults = {
            path_display = { 'filename_first' },
            file_ignore_patterns = { -- File patterns to ignore in telescope search

              -- general
              "%.git/",
              "%.cache",
              "CMakeFiles",
              "CMakeCache%.txt$",

              -- ROS2
              "^build$", -- Note: ^ensures start of string, $ ensures end
              "^install$",
              "^log$",
              "%.repos$",
              "%.log$"
            },

            vimgrep_arguments = {
              'rg',
              '--color=never',
              '--no-heading',
              '--with-filename',
              '--line-number',
              '--column',
              '--smart-case',
              '--no-ignore' -- Add this line to ignore .gitignore
            }
          },
          extensions = {
            fzf = {
              fuzzy = true,                   -- false will only do exact matching
              override_generic_sorter = true, -- override the generic sorter
              override_file_sorter = true,    -- override the file sorter
              case_mode = "smart_case",       -- or "ignore_case" or "respect_case"
              -- the default case_mode is "smart_case"
            }
          }
        })
        -- Load the fzf extension after setup
        require('telescope').load_extension('fzf')
      end
    },

    {
      'nvim-telescope/telescope-fzf-native.nvim',
      build = 'make'
    },

    -- LSP configuration (LSP scans codebase and lines declarations w/ implementaitions, does some syntax highlighting)
    {
      "neovim/nvim-lspconfig",
      config = function()
        -- Shared on_attach function for LSP keymaps
        local on_attach = function(client, bufnr)
          local bufopts = { noremap = true, silent = true, buffer = bufnr }
          vim.keymap.set("n", "gd", vim.lsp.buf.definition, bufopts)
          vim.keymap.set("n", "gr", vim.lsp.buf.references, bufopts)
          vim.keymap.set("n", "gi", vim.lsp.buf.implementation, bufopts)
          vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, bufopts)
          vim.keymap.set("n", "K", vim.lsp.buf.hover, bufopts)
          vim.keymap.set("n", "<leader>F", vim.lsp.buf.format, bufopts)
        end

        -- Prevent err "multiple client offset encodings" conflict b/w clangd and other LSP clients
        local capabilities = vim.lsp.protocol.make_client_capabilities()
        capabilities.offsetEncoding = { "utf-16" }

        -- Configure LSP servers using vim.lsp.config (nvim 0.11+)
        vim.lsp.config('lua_ls', {
          on_attach = on_attach,
        })

        vim.lsp.config('pyright', {
          on_attach = on_attach,
          settings = {
            python = {
              analysis = {
                extraPaths = { "ros_utilities" },
                diagnosticmode = "workspace",
              }
            }
          }
        })

        vim.lsp.config('cmake', {
          cmd = { "cmake-language-server" },
        })

        vim.lsp.config('docker_compose_language_service', {
          cmd = { "docker-language-server", "start", "--stdio" },
        })

        vim.lsp.config('dockerls', {
          cmd = { "docker-language-server", "start", "--stdio" },
        })

        vim.lsp.config('clangd', {
          cmd = { "clangd", "--background-index", "--clang-tidy", "--log=verbose" },
          capabilities = capabilities,
          on_attach = on_attach,
        })

        -- Enable all configured servers
        vim.lsp.enable('lua_ls')
        vim.lsp.enable('pyright')
        vim.lsp.enable('cmake')
        vim.lsp.enable('docker_compose_language_service')
        vim.lsp.enable('dockerls')
        vim.lsp.enable('clangd')
      end
    },
    {
      "mfussenegger/nvim-lint",
      config = function()
        require("lint").linters_by_ft = {
          cpp = { "clangtidy" },
        }

        require("lint").linters.clangtidy.args = { "-p", "build" }
        -- Run linting on save
        vim.api.nvim_create_autocmd({ "BufWritePost" }, {
          callback = function()
            require("lint").try_lint()
          end,
        })
      end,
    },


    {
      "numToStr/Comment.nvim",
      config = function()
        require("Comment").setup()
      end,
    },

    {
      "akinsho/toggleterm.nvim",
      version = "*", -- Use latest stable version
      config = function()
        require("toggleterm").setup({
          size = 20,
          open_mapping = [[<C-\>]],
          direction = "float", -- Options: horizontal vertical flat tab
          shade_terminals = true,
          shading_factor = 2,
          close_on_exit = true,
          start_in_insert = true,
        })
      end,
    },

    --  {
    -- 		"kdheepak/lazygit.nvim",
    -- 		lazy = true,
    -- 		cmd = {
    -- 				"LazyGit",
    -- 				"LazyGitConfig",
    -- 				"LazyGitCurrentFile",
    -- 				"LazyGitFilter",
    -- 				"LazyGitFilterCurrentFile",
    -- 		},
    -- 		-- optional for floating window border decoration
    -- 		dependencies = {
    -- 				"nvim-lua/plenary.nvim",
    -- 		},
    -- 		-- setting the keybinding for LazyGit with 'keys' is recommended in
    -- 		-- order to load the plugin when the command is run for the first time
    -- 		keys = {
    -- 				{ "<leader>lg", "<cmd>LazyGit<cr>", desc = "LazyGit" }
    -- 		}
    -- },



    {
      "lewis6991/gitsigns.nvim",
      config = function()
        require("gitsigns").setup({
          signs                        = {
            add          = { text = '┃' },
            change       = { text = '┃' },
            delete       = { text = '_' },
            topdelete    = { text = '‾' },
            changedelete = { text = '~' },
            untracked    = { text = '┆' },
          },
          signs_staged                 = {
            add          = { text = '┃' },
            change       = { text = '┃' },
            delete       = { text = '_' },
            topdelete    = { text = '‾' },
            changedelete = { text = '~' },
            untracked    = { text = '┆' },
          },
          signs_staged_enable          = true,
          signcolumn                   = true,  -- Toggle with `:Gitsigns toggle_signs`
          numhl                        = false, -- Toggle with `:Gitsigns toggle_numhl`
          linehl                       = false, -- Toggle with `:Gitsigns toggle_linehl`
          word_diff                    = false, -- Toggle with `:Gitsigns toggle_word_diff`
          watch_gitdir                 = {
            follow_files = true
          },
          auto_attach                  = true,
          attach_to_untracked          = false,
          current_line_blame           = false, -- Toggle with `:Gitsigns toggle_current_line_blame`
          current_line_blame_opts      = {
            virt_text = true,
            virt_text_pos = 'eol', -- 'eol' | 'overlay' | 'right_align'
            delay = 1000,
            ignore_whitespace = false,
            virt_text_priority = 100,
            use_focus = true,
          },
          current_line_blame_formatter = '<author>, <author_time:%R> - <summary>',
          sign_priority                = 6,
          update_debounce              = 100,
          status_formatter             = nil,   -- Use default
          max_file_length              = 40000, -- Disable if file is longer than this (in lines)
          preview_config               = {
            -- Options passed to nvim_open_win
            border = 'single',
            style = 'minimal',
            relative = 'cursor',
            row = 0,
            col = 1
          },

          -- on_attach = function(bufnr)
          -- 				local gs = require("gitsigns")
          -- 				local opts = { noremap = true, silent = true, buffer = bufnr }
          --
          -- 				-- Normal mode mappings
          -- 				vim.keymap.set("n", "<leader>hs", gs.stage_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hr", gs.reset_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hu", gs.undo_stage_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hS", gs.stage_buffer, opts)
          -- 				vim.keymap.set("n", "<leader>hR", gs.reset_buffer, opts)
          -- 				-- vim.keymap.set("n", "<leader>hp", gs.preview_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hp", gs.preview_hunk_inline, opts)
          -- 				vim.keymap.set("n", "<leader>hnn", gs.next_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hnp", gs.prev_hunk, opts)
          -- 				vim.keymap.set("n", "<leader>hb", function() gs.blame_line({ full = true }) end, opts)
          -- 				vim.keymap.set("n", "<leader>td", gs.toggle_deleted, opts)
          --
          -- 				-- Visual mode mappings using the helper function
          -- 				vim.keymap.set("v", "<leader>hs", gitsigns_visual_op("stage_hunk"), opts)
          -- 				vim.keymap.set("v", "<leader>hr", gitsigns_visual_op("reset_hunk"), opts)
          -- 				vim.keymap.set("v", "<leader>hu", gitsigns_visual_op("undo_stage_hunk"), opts)
          --
          -- 				-- Optionally, if you have any additional text object mappings:
          -- 				vim.keymap.set("o", "ih", ":<C-U>Gitsigns select_hunk<CR>", { buffer = bufnr, desc = "[TextObj] Gitsigns: Inner hunk" })
          -- 				vim.keymap.set("x", "ih", ":<C-U>Gitsigns select_hunk<CR>", { buffer = bufnr, desc = "[TextObj] Gitsigns: Inner hunk" })
          -- 			end,
        })
      end,
    },

    {
      "sindrets/diffview.nvim",
      dependencies = { "nvim-lua/plenary.nvim" },
      cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory" },
      keys = {
        { "<leader>gd", "<cmd>DiffviewOpen<cr>", desc = "Diffview: open" },
        { "<leader>gc", "<cmd>DiffviewClose<cr>", desc = "Diffview: close" },
        { "<leader>gh", "<cmd>DiffviewFileHistory %<cr>", desc = "Diffview: file history" },
        { "<leader>pl", function()
          -- Open current file:line(s) as a GitHub permalink (blob at current commit SHA).
          -- Works in normal mode (single line) and visual mode (line range).
          local bufname = vim.api.nvim_buf_get_name(0)
          local mode = vim.fn.mode()
          local line1, line2
          if mode == "v" or mode == "V" or mode == "\22" then
            line1 = vim.fn.line("v")
            line2 = vim.fn.line(".")
            if line1 > line2 then line1, line2 = line2, line1 end
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
          else
            line1 = vim.fn.line(".")
            line2 = line1
          end
          -- Get repo-relative path
          local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
          local rel = bufname:sub(#root + 2)
          -- Get repo slug from remote
          local remote = vim.fn.systemlist("git remote get-url origin")[1] or ""
          local repo = remote:match("github%.com[:/](.+)%.git") or remote:match("github%.com[:/](.+)")
          if not repo then
            vim.notify("Not a GitHub repo", vim.log.levels.WARN)
            return
          end
          -- Use current commit SHA for a stable permalink
          local sha = vim.fn.systemlist("git rev-parse HEAD")[1]
          local anchor = (line1 == line2) and string.format("#L%d", line1) or string.format("#L%d-L%d", line1, line2)
          local url = string.format("https://github.com/%s/blob/%s/%s%s", repo, sha, rel, anchor)
          vim.fn.setreg("+", url)
          vim.notify("Copied: " .. url)
          vim.fn.system({ "open", url })
        end, mode = { "n", "v" }, desc = "Permalink: open line(s) on GitHub" },
      },
    },

    {
      "kylechui/nvim-surround",
      version = "*", -- Use for stability; omit to use `main` branch for the latest features
      event = "VeryLazy",
      config = function()
        require("nvim-surround").setup({
          -- Configuration here, or leave empty to use defaults
        })
      end
    },

    {
      "stevearc/oil.nvim",
      config = function()
        require("oil").setup({
          default_file_explorer = true, -- Make oil the default file explorer
          restore_win_options = true,   -- Restore window options when exiting Oil
          view_options = {
            show_hidden = true,         -- Show hidden files (e.g., .gitignore) by default
          },
          keymaps = {
            ["q"] = "actions.close",       -- Close oil window with 'q'
            ["<CR>"] = "actions.select",   -- Open file with Enter
            ["<C-l>"] = "actions.refresh", -- Refresh the oil view
          },
        })
      end,
    },


    -- {
    --       "kevinhwang91/nvim-ufo",
    --       dependencies = { "kevinhwang91/promise-async" },
    --       config = function()
    --           -- Basic configuration for nvim-ufo
    --           require("ufo").setup({
    --               provider_selector = function(bufnr, filetype, buftype)
    --                   return { "treesitter", "indent" }
    --               end,
    --           })
    --       end,
    --   },

    -- {
    --   "epwalsh/obsidian.nvim",
    --   version = "*",  -- recommended, use latest release instead of latest commit
    --   lazy = true,
    --   ft = "markdown",
    --   -- Replace the above line with this if you only want to load obsidian.nvim for markdown files in your vault:
    --   -- event = {
    --   --   -- If you want to use the home shortcut '~' here you need to call 'vim.fn.expand'.
    --   --   -- E.g. "BufReadPre " .. vim.fn.expand "~" .. "/my-vault/*.md"
    --   --   -- refer to `:h file-pattern` for more examples
    --   --   "BufReadPre path/to/my-vault/*.md",
    --   --   "BufNewFile path/to/my-vault/*.md",
    --   -- },
    --   dependencies = {
    -- 	-- Required.
    -- 	"nvim-lua/plenary.nvim",
    --
    -- 	-- see below for full list of optional dependencies 👇
    --   },
    --   opts = {
    -- 	workspaces = {
    -- 	  {
    -- 		name = "personal",
    -- 		path = "~/vaults/personal",
    -- 	  },
    -- 	 --  {
    -- 		-- name = "work",
    -- 		-- path = "~/vaults/work",
    -- 	 --  },
    -- 	},
    --
    -- 	-- see below for full list of options 👇
    --   },
    -- },


    -- theme
    -- {
    -- 	"ellisonleao/gruvbox.nvim",
    -- 	priority = 1000,
    -- 	config = function()
    -- 		require("gruvbox").setup {
    -- 			contrast = "hard",
    -- 			transparent_mode = false,
    -- 		}
    -- 		vim.cmd("colorscheme gruvbox")
    -- 	end
    -- },
    --
    -- {
    -- 		"rose-pine/neovim",
    -- 		name = "rose-pine",
    -- 		priority = 1000,
    -- 		config = function()
    -- 			vim.cmd("colorscheme rose-pine")
    -- 		end
    -- },

    -- {
    -- 	"navarasu/onedark.nvim",
    -- 	name = "onedark",
    -- 	priority = 1000,
    -- 	config = function()
    -- 		require("onedark").setup({
    -- 			style = "warmer"
    -- 		})
    -- 		vim.cmd("colorscheme onedark")
    -- 	end
    -- },

    -- {
    --   "olimorris/onedarkpro.nvim",
    -- 		config = function()
    -- 			vim.cmd("colorscheme onedark_dark")
    -- 		end
    -- },

    {
      'ribru17/bamboo.nvim',
      lazy = false,
      priority = 1000,
      config = function()
        require('bamboo').setup {
          -- optional configuration here
          style = 'multiplex',                          -- the greener one
          toggle_style_key = '<leader>ts',
          toggle_style_list = { 'multiplex', 'light' }, -- List of styles to toggle between
        }
        -- Disabled: let nvim inherit the terminal/tmux palette (see termguicolors above).
        -- Uncomment these two lines to go back to the bamboo theme.
        -- require('bamboo').load()
        -- vim.api.nvim_set_hl(0, "LineNr", { fg = "#707070" }) -- or "#aaaaaa", etc.
      end,
    },

    {
      'eandrju/cellular-automaton.nvim'
    },

    -- {
    -- 	'psliwka/vim-smoothie'
    -- },

    -- Claude Code integration
    {
      "coder/claudecode.nvim",
      dependencies = { "folke/snacks.nvim" },
      config = true,
      keys = {
        { "<leader>cc", "<cmd>ClaudeCode<CR>", desc = "Toggle Claude Code" },
        { "<leader>cs", "<cmd>ClaudeCodeSend<CR>", mode = "v", desc = "Send selection to Claude" },
        { "<leader>ca", "<cmd>ClaudeCodeAdd<CR>", desc = "Add file to Claude context" },
      },
    },

    {
      'mfussenegger/nvim-dap',
      dependencies = {
        -- Recommended: A UI for nvim-dap
        'rcarriga/nvim-dap-ui',
        -- Recommended: To easily install debug adapters
        'nvim-neotest/nvim-nio',   -- Dependency for dap-ui
        'jay-babu/mason-nvim-dap.nvim',
        'williamboman/mason.nvim', -- Mason is needed for mason-nvim-dap
      },
      config = function()
        local dap = require('dap')
        local dapui = require('dapui')
        local mason_dap = require('mason-nvim-dap')

        -- Set up mason-nvim-dap for easy adapter installation
        mason_dap.setup({
          -- List of debug adapters to automatically install
          ensure_installed = {
            -- Add debuggers for the languages you use, e.g.,
            -- "python",
            -- "codelldb", -- for C/C++/Rust
            -- "js-debug", -- for JavaScript/TypeScript
            "codelldb",
          },
        })

        -- Basic DAP UI configuration
        dapui.setup({
          -- your preferred UI configuration options
          elements = {
            'scopes',
            'breakpoints',
            'stacks',
            'watches',
          },
          controls = {
            element = "controls",
            enabled = true,
            icons = {
              continue = "▶",
              pause = "⏸",
              terminate = "⏹",
            },
          },
          layouts = {
            {
              elements = {
                -- Array of elements to display in their own windows.
                { element = "scopes",      size = 0.25 },
                { element = "breakpoints", size = 0.25 },
                { element = "stacks",      size = 0.25 },
                { element = "watches",     size = 0.25 },
              },
              size = 80,          -- Size of the floating windows
              position = "right", -- Position of the floating windows
            },
          },
        })

        -- Auto-open DAP UI when a session starts and close when it ends
        dap.listeners.before.attach.dapui_config = function()
          dapui.open({})
        end
        dap.listeners.before.launch.dapui_config = function()
          dapui.open({})
        end
        dap.listeners.before.event_terminated.dapui_config = function()
          dapui.close({})
        end
        dap.listeners.before.event_exited.dapui_config = function()
          dapui.close({})
        end

        -- You will need to add language-specific configurations here
        -- Examples:
        -- dap.configurations.python = { ... }
        dap.configurations.cpp = {
              name = "Launch file",
              type = "codelldb",
              request = "launch",
              program = function()
                return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/', 'file')
              end,
              cwd = '${workspaceFolder}',
              stopOnEntry = false,
            },
            -- }
            -- dap.configurations.javascript = { ... }
            -- Refer to the nvim-dap wiki or mason-nvim-dap documentation for specific language setups.

            -- Basic keymaps (highly recommended)
            vim.keymap.set('n', '<F5>', function() dap.continue() end, { desc = 'DAP: Continue' })
        vim.keymap.set('n', '<F10>', function() dap.step_over() end, { desc = 'DAP: Step Over' })
        vim.keymap.set('n', '<F11>', function() dap.step_into() end, { desc = 'DAP: Step Into' })
        vim.keymap.set('n', '<F12>', function() dap.step_out() end, { desc = 'DAP: Step Out' })
        vim.keymap.set('n', '<Leader>B', function() dap.toggle_breakpoint() end, { desc = 'DAP: Toggle Breakpoint' })
        -- vim.keymap.set('n', '<Leader>B', function() dap.set_breakpoint(vim.fn.input('Breakpoint condition: ')) end,
        -- { desc = 'DAP: Set Conditional Breakpoint' })
        vim.keymap.set('n', '<Leader>lp',
          function() dap.set_breakpoint(nil, nil, vim.fn.input('Log point message: ')) end,
          { desc = 'DAP: Set Logpoint' })
        vim.keymap.set('n', '<Leader>dr', function() dap.repl.toggle() end, { desc = 'DAP: Toggle REPL' })
        vim.keymap.set('n', '<Leader>dl', function() dap.run_last() end, { desc = 'DAP: Run Last' })
        vim.keymap.set({ 'n', 'v' }, '<Leader>dh', function()
          require('dap.ui.widgets').hover()
        end, { desc = 'DAP: Hover Variables' })
        vim.keymap.set({ 'n', 'v' }, '<Leader>dp', function()
          require('dap.ui.widgets').preview()
        end, { desc = 'DAP: Preview Variables' })
        vim.keymap.set('n', '<Leader>df', function()
          require('dap.ui.widgets').float_frame()
        end, { desc = 'DAP: Float Frame' })
        vim.keymap.set('n', '<Leader>ds', function()
          require('dap.ui.widgets').scopes()
        end, { desc = 'DAP: Scopes' })
      end
    },

    --	{
    --		"christoomey/vim-tmux-navigator",
    --		cmd = {
    --			"TmuxNavigateLeft",
    --			"TmuxNavigateDown",
    --			"TmuxNavigateUp",
    --			"TmuxNavigateRight",
    --			"TmuxNavigatePrevious",
    --			"TmuxNavigatorProcessList",
    --		},
    --		keys = {
    --			{ "<c-h>", "<cmd><C-U>TmuxNavigateLeft<cr>" },
    --			{ "<c-j>", "<cmd><C-U>TmuxNavigateDown<cr>" },
    --			{ "<c-k>", "<cmd><C-U>TmuxNavigateUp<cr>" },
    --			{ "<c-l>", "<cmd><C-U>TmuxNavigateRight<cr>" },
    --			{ "<c-\\>", "<cmd><C-U>TmuxNavigatePrevious<cr>" },
    --		},
    --	},

    {
      "mrjones2014/smart-splits.nvim",
      -- works for nvim splits without tmux too
      enabled = true,
      config = function()
        require("smart-splits").setup({
          -- when both nvim and the tmux pane are at the edge, wrap to the
          -- next/prev tmux session (vertical) or window (horizontal),
          -- matching ~/.config/tmux/ctrl-window-wrap.tmux
          at_edge = function(ctx)
            local cmd = ({
              down  = "switch-client -n",
              up    = "switch-client -p",
              left  = "previous-window",
              right = "next-window",
            })[ctx.direction]
            if cmd then
              vim.fn.system("tmux " .. cmd)
            end
          end,
          vim.keymap.set('n', '<A-h>', require('smart-splits').resize_left),
          vim.keymap.set('n', '<A-j>', require('smart-splits').resize_down),
          vim.keymap.set('n', '<A-k>', require('smart-splits').resize_up),
          vim.keymap.set('n', '<A-l>', require('smart-splits').resize_right),
          -- moving between splits
          vim.keymap.set('n', '<C-h>', require('smart-splits').move_cursor_left),
          vim.keymap.set('n', '<C-j>', require('smart-splits').move_cursor_down),
          vim.keymap.set('n', '<C-k>', require('smart-splits').move_cursor_up),
          vim.keymap.set('n', '<C-l>', require('smart-splits').move_cursor_right),
          -- vim.keymap.set('n', '<C-\\>', require('smart-splits').move_cursor_previous),
          -- swapping buffers between windows
          -- vim.keymap.set('n', '<leader><leader>h', require('smart-splits').swap_buf_left),
          -- vim.keymap.set('n', '<leader><leader>j', require('smart-splits').swap_buf_down),
          -- vim.keymap.set('n', '<leader><leader>k', require('smart-splits').swap_buf_up),
          -- vim.keymap.set('n', '<leader><leader>l', require('smart-splits').swap_buf_right),


        })
      end,
    },


    {
      'kana/vim-textobj-user', -- Dependency for vim-textobj-underscore
      lazy = true,             -- Load only when needed
    },
    {
      'lucapette/vim-textobj-underscore',
      dependencies = { 'kana/vim-textobj-user' },                  -- Explicitly state the dependency
      ft = { 'python', 'ruby', 'c', 'cpp', 'rust', 'lua', 'vim' }, -- Example: Only load for these filetypes
    },



    {
      "theprimeagen/harpoon",
      branch = "harpoon2",
      dependencies = { "nvim-lua/plenary.nvim" },
      config = function()
        require("harpoon"):setup()
      end,
      keys = {
        { "<leader>A", function() require("harpoon"):list():add() end,                                    desc = "harpoon file", },
        -- { "<leader>a", function() local harpoon = require("harpoon") harpoon.ui:toggle_quick_menu(harpoon:list()) end, desc = "harpoon quick menu", },
        { "<leader>a", function() require("harpoon").ui:toggle_quick_menu(require("harpoon"):list()) end, desc = "harpoon quick menu", },
        { "<leader>1", function() require("harpoon"):list():select(1) end,                                desc = "harpoon to file 1", },
        { "<leader>2", function() require("harpoon"):list():select(2) end,                                desc = "harpoon to file 2", },
        { "<leader>3", function() require("harpoon"):list():select(3) end,                                desc = "harpoon to file 3", },
        { "<leader>4", function() require("harpoon"):list():select(4) end,                                desc = "harpoon to file 4", },
        { "<leader>5", function() require("harpoon"):list():select(5) end,                                desc = "harpoon to file 5", },
        { "<leader>6", function() require("harpoon"):list():select(6) end,                                desc = "harpoon to file 6", },
        { "<leader>7", function() require("harpoon"):list():select(7) end,                                desc = "harpoon to file 7", },
        { "<leader>8", function() require("harpoon"):list():select(8) end,                                desc = "harpoon to file 8", },
        { "<leader>9", function() require("harpoon"):list():select(9) end,                                desc = "harpoon to file 9", },
        { "<leader>0", function() require("harpoon"):list():select(0) end,                                desc = "harpoon to file 0", },
      },
    },


    -- {
    --
    --
    -- 	-- Add the plugin
    -- 	'cenk1cenk2/tmux-toggle-popup.nvim',
    -- 	-- Recommended dependency for better integration
    -- 	dependencies = {
    -- 		'nvim-lua/plenary.nvim', -- Required for some utility functions
    -- 	},
    -- 	-- Configure the plugin
    -- 	config = function()
    -- 		require('tmux-toggle-popup').setup({
    -- 			-- You can add options here if needed.
    -- 			-- Check the plugin's GitHub page for available options.
    -- 			-- For example, you might configure the height or width of the popup.
    -- 			-- Default options are usually sensible, so starting with an empty setup() is fine.
    -- 			-- width = 80,
    -- 			-- height = 25,
    -- 			-- direction = 'top' -- or 'bottom'
    -- 		})
    --
    -- 		-- Set up a keybinding to toggle the tmux popup
    -- 		-- You can change '<C-t>' to any key combination you prefer.
    -- 		vim.keymap.set('n', '<C-t>', '<cmd>lua require("tmux-toggle").toggle()<CR>', { noremap = true, silent = true })
    -- 		vim.keymap.set('t', '<C-t>', '<cmd>lua require("tmux-toggle").toggle()<CR>', { noremap = true, silent = true })
    --
    -- 	end
    -- },
    --
    --
    {
      'nvim-lualine/lualine.nvim',
      dependencies = {
        'nvim-tree/nvim-web-devicons',
        'kiennt63/harpoon-files.nvim',
      },

      config = function()

        -- Define the custom function to display filename and faded path
        local function filename_with_faded_path()
          local filename = vim.fn.fnamemodify(vim.fn.bufname(), ":t") -- Get only the filename
          local full_path = vim.fn.fnamemodify(vim.fn.bufname(), ":p") -- Get the full path
          local current_dir = vim.fn.getcwd() .. "/"

          -- Remove the current working directory from the full path
          -- This makes the path relative to the current working directory, which is often more useful
          local relative_path = string.gsub(full_path, "^" .. current_dir, "", 1)

          -- If the file is in the current directory, relative_path will be the filename itself.
          -- We only want to show the path if it's not just the filename.
          local path_to_display = ""
          if relative_path ~= filename then
            -- Remove the filename from the relative path to get just the directory part
            path_to_display = string.gsub(relative_path, filename .. "$", "", 1)
            -- Remove trailing slash if it's not the root of the relative path
            if #path_to_display > 0 and path_to_display:sub(-1) == '/' then
              path_to_display = path_to_display:sub(1, -2)
            end
            path_to_display = " (" .. path_to_display .. ")"
          end
          
          -- Format the output with highlight groups
          return {
            { filename, highlight = "LualineNormal" }, -- Or default 'Lualine_c_normal'
            { path_to_display, highlight = "LualineFadedPath" }
          }
        end




        require('lualine').setup {
          options = {
            icons_enabled = true,
            -- '16color' uses the terminal's ANSI palette (matches termguicolors = false).
            -- 'auto' would fall back to nvim's reverse-video StatusLine and render as a white bar.
            theme = '16color',
            -- component_separators = { left = '', right = '' },
            -- section_separators = { left = '', right = '' },
            disabled_filetypes = {
              statusline = {},
              -- winbar = {},
            },
            ignore_focus = {},
            always_divide_middle = true,
            always_show_tabline = true,
            globalstatus = false,
            refresh = {
              statusline = 100,
              tabline = 100,
              winbar = 100,
            }
          },
          sections = {
            lualine_a = { 'mode' },
            -- lualine_b = { 'branch', 'diff', 'diagnostics' },
            lualine_b = { 'branch' },
            lualine_c = { 
              {'filename', 
                path=0
              },
              -- {'filename', 
              --   path=3
              -- }
                        },
            -- lualine_c = {require('harpoon_files').lualine_component},
            -- lualine_x = {'encoding', 'fileformat', 'filetype'},
            lualine_x = { 'lsp_status' },
            lualine_y = { 'progress' },
            lualine_z = { 'location' }
          },
          inactive_sections = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = { 'filename' },
            lualine_x = { 'location' },
            lualine_y = {},
            lualine_z = {}
          },
          tabline = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = { require('harpoon_files').lualine_component },
            lualine_x = {},
            lualine_y = {},
            lualine_z = {}
          },
          winbar = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = { 
              { 'filename',
              path = 3
              }
            },
            lualine_x = {},
            lualine_y = {},
            lualine_z = {}
          },
          inactive_winbar = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = { 
              { 'filename',
              path = 3
              }
            },
            lualine_x = {},
            lualine_y = {},
            lualine_z = {}
          },
          extensions = {}
        }
      end,
    }, --
    {
      'kiennt63/harpoon-files.nvim',
      dependencies = {
        { 'ThePrimeagen/harpoon' },
      },
      opts = {
        max_length = 50,
        -- icon = '',
        show_icon = false,
        show_index = true,
        show_filename = true,
        separator_left = ' ',
        separator_right = ' '
      },
    },

    {
      "lukas-reineke/indent-blankline.nvim",
      main = "ibl",
      config = function()
        -- Define the highlight for scope underline
        vim.api.nvim_set_hl(0, "IndentBlanklineScope", {
          underline = true,
          sp = "#61AFEF", -- soft blue, adjust if needed
        })

        vim.api.nvim_set_hl(0, "IblIndent", {
          fg = "#3a3a3a", -- dim grey for all indent lines
        })

        vim.api.nvim_set_hl(0, "IblScope", {
          fg = "#5a5a5a", -- slightly lighter grey for scope line
          -- bold = true, -- optional: remove for full subtlety
        })

        require("ibl").setup({
          indent = {
            char = "┊", -- or "┊" for even softer feel
            highlight = "IblIndent",
          },
          scope = {
            enabled = true,
            show_start = false,
            show_end = false,
            highlight = "IblScope",
          },
        })
      end,
    },


    {
      'HiPhish/rainbow-delimiters.nvim',
      config = function()
        -- Use default rainbow-delimiters colors (don’t override)
        require('rainbow-delimiters.setup').setup({
          strategy = {
            [''] = 'rainbow-delimiters.strategy.global',
            vim = 'rainbow-delimiters.strategy.local',
          },
          query = {
            [''] = 'rainbow-delimiters',
            lua = 'rainbow-blocks',
          },
          priority = {
            [''] = 110,
            lua = 210,
          },
          -- no highlight override here to keep defaults
        })
      end,
    },

    {
      "ojroques/nvim-osc52",
      config = function()
        require("osc52").setup {
          max_length = 0, -- Maximum length of selection (0 for no limit)
          silent = false, -- Disable message on successful copy
          trim = false, -- Trim surrounding whitespaces before copy
        }
        local function copy()
          if ((vim.v.event.operator == "y" or vim.v.event.operator == "d")
                and vim.v.event.regname == "") then
            require("osc52").copy_register("")
          end
        end

        vim.api.nvim_create_autocmd("TextYankPost", { callback = copy })
      end,
    },

    {
        'MeanderingProgrammer/render-markdown.nvim',
        -- dependencies = { 'nvim-treesitter/nvim-treesitter', 'echasnovski/mini.nvim' }, -- if you use the mini.nvim suite
        -- dependencies = { 'nvim-treesitter/nvim-treesitter', 'echasnovski/mini.icons' }, -- if you use standalone mini plugins
        dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-tree/nvim-web-devicons' }, -- if you prefer nvim-web-devicons
        -- -@module 'render-markdown'
        ---@type render.md.UserConfig
        opts = {
          -- The default checkbox icons are Nerd Font glyphs. No Nerd Font is
          -- installed, so they render as a stray "_". Plain ASCII instead;
          -- the plugin still colors them. Swap back to '󰄱 ' / '󰱒 ' after
          -- setting a Nerd Font in ~/.config/ghostty/config.
          checkbox = {
            unchecked = { icon = '[ ]' },
            checked = { icon = '[x]' },
          },
        },
    },

{
  'bullets-vim/bullets.vim',
  ft = { 'markdown' },
  init = function()
    vim.g.bullets_enabled_file_types = { 'markdown' }
    -- plain GitHub-style checkboxes: [ ] and [x], no partial states
    vim.g.bullets_checkbox_markers = ' x'
    -- Indenting a numbered item goes 1. -> a. -> i. -> "-".
    -- A "-" list stays "-" at every level.
    vim.g.bullets_outline_levels = { 'num', 'abc', 'rom', 'std-' }
    -- Only continue a list from a line that is itself an item ("1. x").
    -- By default a plain line under a list ("1 foo") counts as a wrapped
    -- part of the item above, so Enter on it added the next number.
    vim.g.bullets_enable_wrapped_lines = 0
  end,
},

{
  'folke/snacks.nvim',
  init = function()
    -- snacks.image figures out it's talking to Ghostty by querying the
    -- terminal. Inside tmux the reply never comes back, so it decides the
    -- terminal can't do graphics and silently draws nothing.
    -- Tell it directly, if we can establish this really is Ghostty.
    local function ghostty()
      if vim.env.GHOSTTY_RESOURCES_DIR or vim.env.GHOSTTY_BIN_DIR then
        return true
      end
      if (vim.env.TERM or ''):find('ghostty') then
        return true
      end
      -- Panes that predate Ghostty's env landing in the tmux server don't have
      -- those vars, so ask tmux what the attached client is actually running.
      if vim.env.TMUX then
        local out = vim.fn.system({ 'tmux', 'display', '-p', '#{client_termname}' })
        return vim.v.shell_error == 0 and out:find('ghostty') ~= nil
      end
      return false
    end
    if ghostty() then
      vim.env.SNACKS_GHOSTTY = '1'
    end
  end,
  opts = {
    image = {
      -- Obsidian's ![[foo.png]] resolves anywhere in the vault. snacks only
      -- looks next to the file and under cwd, so an image parked at the vault
      -- root never resolves from a note in a subfolder. Search the vault.
      resolve = function(file, src)
        if src:find('^%w%w+://') or src:find('^/') then
          return nil
        end
        local root = vim.fs.root(file, '.obsidian')
        if not root then
          return nil
        end
        local name = vim.fs.basename(src)
        for _, dir in ipairs({ '', 'attachments/', 'assets/', 'images/', 'img/' }) do
          local p = root .. '/' .. dir .. name
          if vim.fn.filereadable(p) == 1 then
            return p
          end
        end
        local hits = vim.fn.globpath(root, '**/' .. name, false, true)
        return hits[1]
      end,
      convert = {
        -- Videos render as a single still (frame 0), never playback.
        -- ImageMagick shells out to ffmpeg and asks for a webp intermediate,
        -- but this Homebrew ffmpeg has no webp encoder, so it dies with
        -- "Unknown encoder 'webp'". pam works and needs no extra codec.
        magick = {
          mp4 = { '-define', 'video:intermediate-format=pam', '{src}[0]', '-scale', '1920x1080>' },
          mov = { '-define', 'video:intermediate-format=pam', '{src}[0]', '-scale', '1920x1080>' },
          avi = { '-define', 'video:intermediate-format=pam', '{src}[0]', '-scale', '1920x1080>' },
          webm = { '-define', 'video:intermediate-format=pam', '{src}[0]', '-scale', '1920x1080>' },
        },
      },
    },
  },
},

{
  'HakonHarnes/img-clip.nvim',
  ft = { 'markdown' },
  opts = {
    default = {
      dir_path = 'assets',
      prompt_for_file_name = false,
      drag_and_drop = {
        insert_mode = true,
      },
    },
  },
  keys = {
    { '<leader>pi', '<cmd>PasteImage<cr>', desc = 'Paste image' },
  },
},

  }, --[[ end of plugin list ]]

  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  -- install = { colorscheme = { "onedark" } },
  -- automatically check for plugin updates
  checker = { enabled = true, notify = false }, -- Notify = false so it doesnt bother me at every startup
})

-- Reopen this pane's editor layout and unsaved buffers after a Rex restart.
require('rex-session').setup()
