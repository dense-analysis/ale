" Author: volatilization <volatilization@yandex.ru>
" Description: Fixing files with bun fmt.

function! ale#fixers#bun_fmt#Fix(buffer) abort
    let l:executable = ale#handlers#bun#GetExecutable(a:buffer)
    let l:options = ale#Var(a:buffer, 'bun_fmt_options')
    let l:svelte = getbufvar(a:buffer, '&filetype') is# 'svelte'
    \   ? ' --svelte'
    \   : ''

    return {
    \   'cwd': ale#handlers#bun#GetCwd(a:buffer),
    \   'command': ale#Escape(l:executable)
    \       . ' fmt'
    \       . l:svelte
    \       . ale#Pad(l:options)
    \       . ' --no-script --stdin-filepath %s',
    \}
endfunction
