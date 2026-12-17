-- Use vim-plug itself to resolve names, lazy plugins and revision pins.
-- Run during startup (-u) so plug#end() skips reloading plugins that can
-- make the install progress buffer unmodifiable before vim-plug finishes.
local plugins, mode = unpack(vim.fn.argv())
local home = assert(vim.env.DOTFILES_PREBUILT_DIR) .. '/nvim'
vim.g.vim_home = home
vim.opt.runtimepath:prepend(home)
vim.cmd.source(vim.fn.fnameescape(plugins))
assert(next(vim.g.plugs), 'Empty Neovim plugin list')
if mode == 'install' then
  -- fzf is already in bin. Run yarn separately so failures stop the build.
  vim.cmd([[
    unlet g:plugs.fzf.do g:plugs['markdown-preview.nvim'].do
    PlugInstall --sync
  ]])
  -- vim-plug can report failed submodules or hooks without aborting Neovim.
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    assert(not line:match('^x '), line)
  end
end
for name, spec in pairs(vim.g.plugs) do
  assert(vim.fn.isdirectory(spec.dir) == 1 and #vim.fn.readdir(spec.dir) > 0, name)
  if mode == 'install' then
    local function git(...)
      local result = vim.system({'git', '-C', spec.dir, ...}):wait()
      assert(result.code == 0, name .. ': ' .. result.stderr)
      return vim.trim(result.stdout)
    end
    local head = git('rev-parse', 'HEAD')
    if spec.commit then
      assert(vim.startswith(head, spec.commit), name)
    elseif spec.tag then
      assert(head == git('rev-parse', spec.tag .. '^{commit}'), name)
    elseif spec.branch and spec.branch ~= '' then
      assert(head == git('rev-parse', 'origin/' .. spec.branch), name)
    end
  end
end
-- On a Lua error startup continues to -c cquit, giving the caller a failure.
vim.cmd('qa!')
