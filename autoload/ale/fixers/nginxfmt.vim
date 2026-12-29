" Author: zishuQ
" Description: Format nginx configuration files with nginxfmt.

call ale#Set('nginx_nginxfmt_executable', 'nginxfmt')
call ale#Set('nginx_nginxfmt_options', '')

function! ale#fixers#nginxfmt#Fix(buffer) abort
    let l:executable = ale#Var(a:buffer, 'nginx_nginxfmt_executable')
    let l:options = ale#Var(a:buffer, 'nginx_nginxfmt_options')

    return {
    \   'command': ale#Escape(l:executable)
    \       . ale#Pad(l:options)
    \       . ' --pipe',
    \}
endfunction
