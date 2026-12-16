" Skip project scans while Neovim is attaching a terminal to its buffer.
let g:projectionist_ignore_term = 1

let file = expand('~/.projections.global.json')
if filereadable(file)
  let g:projectionist_heuristics = json_decode(join(readfile(file)))
endif
