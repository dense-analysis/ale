" Author: chew-z https://github.com/chew-z
" Description: vale for text files

" The ale_vale_* names are supported for backwards compatibility.
call ale#Set('text_vale_executable', get(g:, 'ale_vale_executable', 'vale'))
call ale#Set('text_vale_options', get(g:, 'ale_vale_options', ''))

function! ale_linters#text#vale#GetCommand(buffer) abort
    let l:options = ale#Var(a:buffer, 'text_vale_options')

    return '%e'
    \   . ale#Pad(l:options)
    \   . ' --output=JSON %t'
endfunction

call ale#linter#Define('text', {
\   'name': 'vale',
\   'executable': {b -> ale#Var(b, 'text_vale_executable')},
\   'command': function('ale_linters#text#vale#GetCommand'),
\   'callback': 'ale#handlers#vale#Handle',
\})
