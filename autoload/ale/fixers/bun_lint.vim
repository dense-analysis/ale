" Author: volatilization <volatilization@yandex.ru>
" Description: Fixing files with bun lint.

function! ale#fixers#bun_lint#ProcessFixDryRunOutput(buffer, output) abort
    for l:item in ale#util#FuzzyJSONDecode(a:output, [])
        if type(l:item) is v:t_dict
            return split(get(l:item, 'output', ''), "\n")
        endif
    endfor

    return []
endfunction

function! ale#fixers#bun_lint#Fix(buffer) abort
    let l:executable = ale#handlers#bun#GetExecutable(a:buffer)
    let l:options = ale#Var(a:buffer, 'bun_lint_options')

    return {
    \   'cwd': ale#handlers#bun#GetCwd(a:buffer),
    \   'command': ale#Escape(l:executable)
    \       . ' lint'
    \       . ale#Pad(l:options)
    \       . ' --no-script --no-warn-ignored --format json'
    \       . ' --stdin --stdin-filename %s --fix-dry-run',
    \   'process_with': 'ale#fixers#bun_lint#ProcessFixDryRunOutput',
    \}
endfunction
