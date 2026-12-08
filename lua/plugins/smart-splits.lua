---@type LazySpec
return {
  "smart-splits-nvim/smart-splits.nvim",
  opts = {
    -- Override smart-splits default: keep routine info messages out of echo output.
    log = {
      level = "warn",
    },
  },
}
