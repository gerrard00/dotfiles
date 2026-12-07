-- TEMPORARY WORKAROUND
-- nvim-treesitter master is archived. Its `set-lang-from-info-string!`
-- directive (markdown code-fence injections) crashes on Neovim 0.10+ because
-- match[capture_id] is now a TSNode[] rather than a single TSNode. The first
-- time a markdown buffer is opened, override the directive with a version
-- that normalizes that list.
--
-- REMOVE THIS FILE (and the matching require in init.lua) once
-- nvim-treesitter is migrated to its `main` branch.

local non_filetype_aliases =
  { ex = "elixir", pl = "perl", sh = "bash", uxn = "uxntal", ts = "typescript" }
local function info_string_to_lang(alias)
  local m = vim.filetype.match({ filename = "a." .. alias })
  return m or non_filetype_aliases[alias] or alias
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  once = true,
  callback = function()
    require("vim.treesitter.query").add_directive(
      "set-lang-from-info-string!",
      function(match, _, bufnr, pred, metadata)
        local v = match[pred[2]]
        local node = type(v) == "table" and v[1] or v
        if not node then return end
        local alias = vim.treesitter.get_node_text(node, bufnr):lower()
        metadata["injection.language"] = info_string_to_lang(alias)
      end,
      { force = true, all = false }
    )
  end,
})
