local M = {}

local namespace = vim.api.nvim_create_namespace "nvim.multicursor"
local searches = {}

local function cursor_mark(buf, row, col)
  local position = { row - 1, col }
  return vim.api.nvim_buf_get_extmarks(buf, namespace, position, position, { limit = 1 })[1]
end

local function has_cursors() return #vim.api.nvim_buf_get_extmarks(0, namespace, 0, -1, { limit = 1 }) > 0 end

local function active_search()
  local search = searches[vim.api.nvim_get_current_buf()]
  if not search or search.pattern ~= vim.fn.getreg "/" then return end
  if vim.deep_equal(search.position, vim.api.nvim_win_get_cursor(0)) then return search end
end

local function add_vertical(direction, count)
  if vim.v.cascading then return end
  local buf = vim.api.nvim_get_current_buf()
  searches[buf] = nil
  local cursor = vim.api.nvim_win_get_cursor(0)
  local column = vim.fn.virtcol "."
  local last_row = vim.api.nvim_buf_line_count(buf)
  for row = cursor[1] + direction, direction > 0 and last_row or 1, direction do
    if column == 1 or column < vim.fn.virtcol { row, "$" } then
      if not cursor_mark(buf, cursor[1], cursor[2]) then
        vim.api.nvim_buf_set_extmark(buf, namespace, cursor[1] - 1, cursor[2], {})
      end
      cursor = { row, math.max(0, vim.fn.virtcol2col(0, row, column) - 1) }
      vim.api.nvim_win_set_cursor(0, cursor)
      count = count - 1
      if count == 0 then break end
    end
  end
  if has_cursors() then vim.bo.follow = true end
end

local function literal(value) return "\\V\\C" .. vim.fn.escape(value, "\\"):gsub("\n", "\\n") end

local function position_match(search, row, col)
  search.position = { row, col }
  vim.api.nvim_win_set_cursor(0, search.position)
  vim.cmd "normal! zz"
end

local function find_under()
  if vim.v.cascading then return end
  local buf = vim.api.nvim_get_current_buf()
  local mode = vim.fn.mode()
  local search = mode == "n" and active_search()
  vim.bo.follow = false
  if search then
    local row, col = unpack(search.position)
    local target = vim.fn.searchpos(search.pattern, "nw", 0, 0, function()
      local target_row, target_col = vim.fn.line ".", vim.fn.col "." - 1
      return (target_row == row and target_col == col) or cursor_mark(buf, target_row, target_col) ~= nil
    end)
    if target[1] == 0 then return end
    if not cursor_mark(buf, row, col) then vim.api.nvim_buf_set_extmark(buf, namespace, row - 1, col, {}) end
    position_match(search, target[1], target[2] - 1)
    return
  end

  local pattern, row, col
  if mode == "n" then
    local word = vim.fn.expand "<cword>"
    if word == "" then return end
    pattern = "\\<" .. literal(word) .. "\\>"
    row, col = unpack(vim.fn.searchpos(pattern, "bcnW"))
    if row == 0 then return end
  else
    local start_pos, end_pos = vim.fn.getpos "v", vim.fn.getpos "."
    local opts = { type = mode }
    local selected = table.concat(vim.fn.getregion(start_pos, end_pos, opts), "\n")
    if selected == "" then return end
    if mode == "\22" and start_pos[2] ~= end_pos[2] then
      vim.notify("Use a characterwise or linewise selection to find multiline matches", vim.log.levels.INFO)
      return
    end
    local first = vim.fn.getregionpos(start_pos, end_pos, opts)[1][1]
    row, col = first[2], math.max(1, first[3])
    pattern = literal(selected)
    vim.cmd.normal { args = { vim.keycode "<Esc>" }, bang = true }
  end

  search = { pattern = pattern }
  searches[buf] = search
  vim.fn.setreg("/", pattern)
  position_match(search, row, col - 1)
  vim.v.hlsearch = 1
end

function M.clear()
  if vim.v.cascading then return end
  local buf = vim.api.nvim_get_current_buf()
  if searches[buf] and searches[buf].pattern == vim.fn.getreg "/" then vim.cmd "nohlsearch" end
  searches[buf] = nil
  vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  vim.bo.follow = false
end

local function remove_last()
  if vim.v.cascading then return end
  local buf = vim.api.nvim_get_current_buf()
  local search = active_search()
  local last
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, namespace, 0, -1, {})) do
    if not last or mark[1] > last[1] then last = mark end
  end
  if not last then return M.clear() end

  vim.api.nvim_buf_del_extmark(buf, namespace, last[1])
  if search then
    position_match(search, last[2] + 1, last[3])
  else
    vim.api.nvim_win_set_cursor(0, { last[2] + 1, last[3] })
    if not has_cursors() then vim.bo.follow = false end
  end
end

local function escape_key()
  if active_search() or has_cursors() then return "<Cmd>lua require('utils.multicursor').clear()<CR><Esc>" end
  return "<Esc>"
end

function M.set_mappings(maps)
  local up = { function() add_vertical(-1, vim.v.count1) end, desc = "Add cursor above" }
  local down = { function() add_vertical(1, vim.v.count1) end, desc = "Add cursor below" }
  maps.n["<S-l>"], maps.n["<C-Up>"] = up, up
  maps.n["<S-u>"], maps.n["<C-Down>"] = down, down
  maps.n["<C-n>"] = { find_under, desc = "Multicursor next match" }
  maps.x = vim.tbl_extend("force", maps.x or {}, { ["<C-n>"] = { find_under, desc = "Multicursor selection" } })
  maps.n["<Plug>(NativeMulticursorFindNext)"] = find_under
  maps.n["<Plug>(NativeMulticursorRemoveLast)"] = remove_last
  maps.n.n = {
    function() return active_search() and "<Plug>(NativeMulticursorFindNext)" or "n" end,
    expr = true,
    desc = "Next search match",
  }
  maps.n.q = {
    function() return (active_search() or has_cursors()) and "<Plug>(NativeMulticursorRemoveLast)" or "q" end,
    expr = true,
    desc = "Record macro or remove last multicursor",
  }
  local change = maps.n.c[1]
  maps.n.c[1] = function() return active_search() and '"_cgn' or change end
  maps.n.c.expr = true
  maps.n["<C-BS>"] = { M.clear, desc = "Clear multicursors" }
  maps.n["<Esc>"] = { escape_key, expr = true, desc = "Clear multicursors or Escape" }
  maps.n["<C-t>"] = maps.n["<Esc>"]

  vim.api.nvim_create_autocmd({ "BufLeave", "BufWipeout", "InsertEnter", "TextChanged" }, {
    group = vim.api.nvim_create_augroup("native_multicursor_matches", { clear = true }),
    callback = function(args) searches[args.buf] = nil end,
  })
end

return M
