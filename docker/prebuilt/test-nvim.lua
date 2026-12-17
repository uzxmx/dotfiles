-- Only write the success marker after every assertion. A failed +luafile
-- command followed by +qa can otherwise leave Neovim with exit status zero.
local bundle = assert(vim.env.DOTFILES_PREBUILT_DIR)
assert(vim.g.plug_home == bundle .. '/nvim/plugged')
assert(vim.g.colors_name == 'NeoSolarized')
assert(vim.fn.exists(':NERDTreeToggle') == 2)
assert(require('cmp').setup)
assert(vim.uv.fs_realpath(vim.g.python3_host_prog) == vim.uv.fs_realpath(vim.fn.exepath('python')))
assert(vim.fn.has('python3') == 1)
assert(vim.fn.filereadable(vim.g.vim_home .. '/UltiSnips/python.snippets') == 1)
vim.cmd('python3 import pynvim')
vim.fn.writefile({'ok'}, 'nvim-ok')
