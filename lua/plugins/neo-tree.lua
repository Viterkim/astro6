return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = {
    -- Neo-tree queues a second q! when the scrollbar closes, which can hit
    -- the next tab. Let AstroCore close the remaining sidebars together.
    close_if_last_window = false,

    -- Saving code shouldn't rescan the whole tree.
    enable_refresh_on_write = false,

    source_selector = {
      winbar = false,
      statusline = false,
    },

    filesystem = {
      follow_current_file = {
        enabled = true,
        leave_dirs_open = false,
      },

      filtered_items = {
        visible = false,
        hide_dotfiles = false,
        hide_gitignored = false,
        hide_by_name = {
          ".git",
          "target",
          "node_modules",
        },
      },

      hijack_netrw_behavior = "open_current",
      -- Watches only directories Neo-tree has loaded (non-recursively) and skips .git.
      use_libuv_file_watcher = true,
      use_popups_for_input = true,
    },

    window = {
      width = 25,

      mappings = {
        -- Do not let Neo-tree take over the global leader key.
        ["<space>"] = false,

        ["n"] = function() vim.cmd "normal! k" end,
        ["e"] = function() vim.cmd "normal! j" end,
        ["i"] = "open",
        [","] = "toggle_hidden",
        ["ø"] = "show_file_details",

        ["H"] = function() require("smart-splits").move_cursor_left() end,
        ["h"] = function() require("smart-splits").move_cursor_right() end,
        ["k"] = function() require("smart-splits").move_cursor_down() end,
        ["K"] = function() require("smart-splits").move_cursor_up() end,

        ["l"] = "open",
        ["<CR>"] = "open",

        ["s"] = "none",
        ["S"] = "none",
      },
    },
  },
}
