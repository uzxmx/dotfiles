if has('nvim-0.7.0')
  unmap Y
endif

noremap <C-h> <C-w>h
noremap <C-j> <C-w>j
noremap <C-k> <C-w>k
noremap <C-l> <C-w>l

nnoremap <Leader>ev :split $HOME/.vim/vimrc<cr>
nnoremap <Leader>sv :source $HOME/.vim/vimrc<cr>

nnoremap <Leader>qo :copen<cr>
nnoremap <Leader>qc :cclose<bar>lclose<cr>
nnoremap <Leader>lo :lopen<cr>
nnoremap <Leader>lc :cclose<bar>lclose<cr>

let g:airline#extensions#quickfix#quickfix_text = 'Quickfix  [q 上一条  ]q 下一条'

" Airline only shows section C on the left when editing another window.
function! QuickfixInactiveHint(builder, context) abort
  let nr = a:context.winnr
  if getbufvar(a:context.bufnr, '&buftype') ==# 'quickfix' && !getwininfo(win_getid(nr))[0].loclist
    call setwinvar(nr, 'airline_section_c', g:airline#extensions#quickfix#quickfix_text
          \ . '  %{get(w:, "quickfix_title", "")}')
  endif
endfunction

augroup quickfix_hint
  autocmd!
  autocmd User AirlineAfterInit call airline#add_inactive_statusline_func('QuickfixInactiveHint')
augroup END

" Fugitive Git history for the current file or selected lines.
let g:fugitive_summary_format = '%ci | %an | %s'
command! -nargs=* GitBlame Git blame <args>
command! -bang -range -nargs=? -complete=customlist,fugitive#LogComplete GitLog
      \ execute (<range> ? '<line1>,<line2>' : '0') . 'Gclog<bang> ' . <q-args>
command! -bang -nargs=? -complete=customlist,fugitive#LogComplete GitLogAll Gclog<bang> <args>
command! -bang -range=% -nargs=* GitLogFuzzy <line1>,<line2>BCommits<bang> <args>

" Find commits that changed the number of occurrences of a literal string.
function! s:GitLogSearch(query, bang) abort
  let query = empty(a:query) ? expand('<cword>') : a:query
  if empty(query)
    echo 'GitLogSearch requires a word under the cursor or a search string'
    return
  endif
  execute 'Gclog' . a:bang . ' -S' . string(query)
endfunction
command! -bang -nargs=? GitLogSearch call <SID>GitLogSearch(<q-args>, '<bang>')

" Do not change default register content.
nnoremap c "_c
xnoremap c "_c
nnoremap C "_C
xnoremap C "_C

function! s:get_char_at_col(col)
  " To support multi-bytes character.
  return matchstr(getline('.'), '\%' . a:col . 'c.')
endfunction

" Put without changing default register content when in visual selection mode.
function! s:xput() range
  let pre = ''
  let post = ''
  let pos = getcurpos()
  let mode = visualmode()
  if mode == 'v'
    let firstcol = col("'<")
    let lastcol = col("'>")
    if firstcol > 1
      let pre = getline(a:firstline)[:(firstcol - 2)]
    endif
    let post = getline(a:lastline)[(lastcol + len(s:get_char_at_col(lastcol)) - 1):]
  endif

  exe a:firstline . ',' . a:lastline . 'd _'
  " The quoteplus register is synchronized with system clipboard, while the
  " quotestar register is used to save the selection in Linux system.
  let lines = split(getreg('+'), "\<c-j>")
  let lines[0] = pre . lines[0]
  let lines[len(lines) - 1] .= post
  if a:firstline <= 1 && line('$') <= 1
    call setline(1, lines)
  else
    call append(a:firstline - 1, lines)
  endif

  let pos[2] = pos[4]
  call setpos('.', pos)
endfunction

xnoremap <Plug>(visual-put-without-messing-register) :call <SID>xput()<CR>
xmap <silent> p <Plug>(visual-put-without-messing-register)
xmap <silent> P <Plug>(visual-put-without-messing-register)

" In plugin_settings/coc.vim, we remapped <C-]>, so in order to quickly jump
" to the first tag for a source file like C, we do below mapping (because in
" most cases, we donot want a list). Use `:tjump` to select from a list.
nnoremap g<c-]> <c-]>

" Exit from terminal mode by `ESC` key.
" Ref: https://vi.stackexchange.com/questions/4919/exit-from-terminal-mode-in-neovim-vim-8
tnoremap <Esc> <C-\><C-n>

" Navigate between vim terminal windows and tmux panels.
" Copied from https://github.com/christoomey/vim-tmux-navigator/pull/129/files
if exists(':tnoremap')  " Neovim
  tnoremap <silent> <c-h> <c-\><c-n>:TmuxNavigateLeft<cr>
  tnoremap <silent> <c-j> <c-\><c-n>:TmuxNavigateDown<cr>
  tnoremap <silent> <c-k> <c-\><c-n>:TmuxNavigateUp<cr>
  tnoremap <silent> <c-l> <c-\><c-n>:TmuxNavigateRight<cr>
endif
