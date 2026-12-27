function! ale#handlers#haskell_stack#EscapeExecutable(executable, stack_exec) abort
    let l:exec_args = a:executable =~? 'stack$'
    \   ? ' exec ' . ale#Escape(a:stack_exec) . ' --'
    \   : ''

    return ale#Escape(a:executable) . l:exec_args
endfunction

" Stack can interleave the lines of multi-line diagnostics from different
" packages. Reassemble each stream before passing it to the GHC parser.
function! ale#handlers#haskell_stack#HandleBuild(buffer, lines) abort
    let l:groups = {}

    for l:line in a:lines
        let l:match = matchlist(l:line, '^\([[:alnum:]-]\+\)\s*> \(.*\)$')
        let l:package = get(l:match, 1, '')

        if !has_key(l:groups, l:package)
            let l:groups[l:package] = []
        endif

        call add(l:groups[l:package], get(l:match, 2, l:line))
    endfor

    let l:output = []

    for l:lines in values(l:groups)
        call extend(l:output, ale#handlers#haskell#HandleGHCFormat(a:buffer, l:lines))
    endfor

    return l:output
endfunction
