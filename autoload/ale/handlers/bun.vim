" Author: volatilization <volatilization@yandex.ru>
" Description: Functions for working with bun, for checking or fixing files.

call ale#Set('bun_executable', 'bun')
call ale#Set('bun_lint_options', '')
call ale#Set('bun_fmt_options', '')

function! ale#handlers#bun#GetExecutable(buffer) abort
    return ale#Var(a:buffer, 'bun_executable')
endfunction

function! ale#handlers#bun#GetCwd(buffer) abort
    return '%s:h'
endfunction

function! ale#handlers#bun#GetLintCommand(buffer) abort
    let l:executable = ale#handlers#bun#GetExecutable(a:buffer)
    let l:options = ale#Var(a:buffer, 'bun_lint_options')

    return ale#Escape(l:executable)
    \   . ' lint'
    \   . ale#Pad(l:options)
    \   . ' --no-script --no-warn-ignored --format json'
    \   . ' --stdin --stdin-filename %s'
endfunction

function! s:ParseMessage(error) abort
    let l:lnum = get(a:error, 'line', 1)

    if type(l:lnum) isnot v:t_number || l:lnum < 1
        let l:lnum = 1
    endif

    let l:item = {
    \   'lnum': l:lnum,
    \   'text': get(a:error, 'message', ''),
    \   'type': get(a:error, 'severity', 2) is# 1 ? 'W' : 'E',
    \}

    let l:code = get(a:error, 'ruleId', v:null)

    if type(l:code) is v:t_string && !empty(l:code)
        let l:item.code = l:code
    endif

    if has_key(a:error, 'column')
        let l:item.col = a:error.column
    endif

    if has_key(a:error, 'endColumn')
        let l:item.end_col = a:error.endColumn - 1
    endif

    if has_key(a:error, 'endLine')
        let l:item.end_lnum = a:error.endLine
    endif

    return l:item
endfunction

function! s:AddError(lines, output) abort
    let l:lines = filter(copy(a:lines), '!empty(v:val)')

    if empty(l:lines)
        return
    endif

    let l:type = 'W'

    for l:line in l:lines
        if l:line =~? '^error:'
            let l:type = 'E'
            break
        endif
    endfor

    call add(a:output, {
    \   'lnum': 1,
    \   'type': l:type,
    \   'text': l:lines[0],
    \   'detail': join(l:lines, "\n"),
    \})
endfunction

function! s:DecodeJSON(line) abort
    if a:line !~# '^\s*\['
        return v:null
    endif

    try
        return json_decode(a:line)
    catch
        return v:null
    endtry
endfunction

function! ale#handlers#bun#HandleLint(buffer, lines) abort
    let l:output = []
    let l:error_lines = []

    for l:line in a:lines
        let l:decoded = s:DecodeJSON(l:line)

        if type(l:decoded) is v:t_list
            for l:file in l:decoded
                if type(l:file) isnot v:t_dict
                    continue
                endif

                for l:error in get(l:file, 'messages', [])
                    if type(l:error) is v:t_dict
                        call add(l:output, s:ParseMessage(l:error))
                    endif
                endfor
            endfor
        elseif !empty(l:line)
            call add(l:error_lines, l:line)
        endif
    endfor

    call s:AddError(l:error_lines, l:output)

    return l:output
endfunction
