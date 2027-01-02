" Author: keith <k@keith.so>
" Description: pylint for python files

call ale#Set('python_pylint_executable', 'pylint')
call ale#Set('python_pylint_options', '')
call ale#Set('python_pylint_use_global', get(g:, 'ale_use_global_executables', 0))
call ale#Set('python_pylint_change_directory', 1)
call ale#Set('python_pylint_auto_pipenv', 0)
call ale#Set('python_pylint_auto_poetry', 0)
call ale#Set('python_pylint_auto_uv', 0)
call ale#Set('python_pylint_use_msg_id', 0)

function! ale_linters#python#pylint#GetExecutable(buffer) abort
    if (ale#Var(a:buffer, 'python_auto_pipenv') || ale#Var(a:buffer, 'python_pylint_auto_pipenv'))
    \ && ale#python#PipenvPresent(a:buffer)
        return 'pipenv'
    endif

    if (ale#Var(a:buffer, 'python_auto_poetry') || ale#Var(a:buffer, 'python_pylint_auto_poetry'))
    \ && ale#python#PoetryPresent(a:buffer)
        return 'poetry'
    endif

    if (ale#Var(a:buffer, 'python_auto_uv') || ale#Var(a:buffer, 'python_pylint_auto_uv'))
    \ && ale#python#UvPresent(a:buffer)
        return 'uv'
    endif

    return ale#python#FindExecutable(a:buffer, 'python_pylint', ['pylint'])
endfunction

function! ale_linters#python#pylint#GetCwd(buffer) abort
    if ale#Var(a:buffer, 'python_pylint_change_directory')
        " pylint only checks for pylintrc in the packages above its current
        " directory before falling back to user and global pylintrc.
        " Run from project root, if found, otherwise buffer dir.
        let l:project_root = ale#python#FindProjectRoot(a:buffer)

        return !empty(l:project_root) ? l:project_root : '%s:h'
    endif

    return ''
endfunction

function! ale_linters#python#pylint#GetCommand(buffer, version) abort
    let l:cwd = ale_linters#python#pylint#GetCwd(a:buffer)

    if l:cwd is# '%s:h'
        let l:cwd = expand('#' . a:buffer . ':p:h')
    elseif empty(l:cwd)
        " Capture the launch directory here because Handle() runs
        " asynchronously after the user may have switched windows.
        let l:cwd = getcwd() " no-custom-checks
    endif

    call setbufvar(a:buffer, 'ale_python_pylint_cwd', l:cwd)

    let l:executable = ale_linters#python#pylint#GetExecutable(a:buffer)
    let l:exec_args = l:executable =~? '\(pipenv\|poetry\|uv\)$'
    \   ? ' run pylint'
    \   : ''

    return ale#Escape(l:executable) . l:exec_args
    \   . ale#Pad(ale#Var(a:buffer, 'python_pylint_options'))
    \   . ' --output-format text --msg-template="{abspath}:{line}:{column}: {msg_id} ({symbol}) {msg}" --reports n'
    \   .  (ale#semver#GTE(a:version, [2, 4, 0]) ? ' --from-stdin' : '')
    \   . ' %s'
endfunction

function! ale_linters#python#pylint#Handle(buffer, lines) abort
    let l:launch_cwd = getbufvar(a:buffer, 'ale_python_pylint_cwd', '')

    if !empty(l:launch_cwd)
        call setbufvar(a:buffer, 'ale_python_pylint_cwd', '')
    endif

    let l:output = ale#python#HandleTraceback(a:lines, 10)

    if !empty(l:output)
        return l:output
    endif

    " Matches patterns like the following:
    "
    " test.py:4:4: W0101 (unreachable) Unreachable code
    let l:pattern = '\v^(.{-1,}):(\d+):(\d+): ([[:alnum:]]+) \(([^(]*)\) (.*)$'
    let l:dir = v:null

    for l:match in ale#util#GetMatches(a:lines, l:pattern)
        let [l:filename, l:lnum, l:col, l:code, l:symbol, l:text] = l:match[1:6]

        if (l:code is# 'C0303')
        \ && !ale#Var(a:buffer, 'warn_about_trailing_whitespace')
            " Skip warnings for trailing whitespace if the option is off.
            continue
        endif

        if l:code is# 'I0011'
            " Skip 'Locally disabling' message
            continue
        endif

        if ale#Var(a:buffer, 'python_pylint_use_msg_id')
            let l:code_out = l:code
        else
            let l:code_out = l:symbol
        endif

        let l:item = {
        \   'lnum': l:lnum + 0,
        \   'col': l:col + 1,
        \   'text': l:text,
        \   'code': l:code_out,
        \   'type': 'W',
        \}

        if l:code[:0] is# 'E'
            let l:item.type = 'E'
        endif

        " Report problems from other files or config files on their own file.
        if ale#path#IsAbsolute(l:filename) || l:filename =~? '^\a:[/\\]'
            let l:item.filename = l:filename
        else
            " Relative paths (such as an explicit --rcfile) resolve against
            " pylint's working directory. Ignore pseudo-paths like
            " 'Command line' that do not name a readable file.
            if l:dir is v:null
                let l:dir = l:launch_cwd

                if empty(l:dir)
                    let l:dir = ale_linters#python#pylint#GetCwd(a:buffer)

                    if l:dir is# '%s:h'
                        let l:dir = expand('#' . a:buffer . ':p:h')
                    endif
                endif
            endif

            if !empty(l:dir)
                let l:filename = ale#path#GetAbsPath(l:dir, l:filename)

                if filereadable(l:filename)
                    let l:item.filename = ale#path#Simplify(fnamemodify(l:filename, ':p'))
                endif
            endif
        endif

        call add(l:output, l:item)
    endfor

    return l:output
endfunction

call ale#linter#Define('python', {
\   'name': 'pylint',
\   'executable': function('ale_linters#python#pylint#GetExecutable'),
\   'lint_file': {buffer -> ale#semver#RunWithVersionCheck(
\       buffer,
\       ale#Var(buffer, 'python_pylint_executable'),
\       '%e --version',
\       {buffer, version -> !ale#semver#GTE(version, [2, 4, 0])},
\   )},
\   'cwd': function('ale_linters#python#pylint#GetCwd'),
\   'command': {buffer -> ale#semver#RunWithVersionCheck(
\       buffer,
\       ale#Var(buffer, 'python_pylint_executable'),
\       '%e --version',
\       function('ale_linters#python#pylint#GetCommand'),
\   )},
\   'callback': 'ale_linters#python#pylint#Handle',
\})
