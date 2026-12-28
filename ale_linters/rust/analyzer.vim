" Author: Jon Gjengset <jon@thesquareplanet.com>
" Description: The next generation language server for Rust

call ale#Set('rust_analyzer_executable', 'rust-analyzer')
call ale#Set('rust_analyzer_config', {})

function! ale_linters#rust#analyzer#GetCommand(buffer) abort
    return '%e'
endfunction

" Check if an array in the [workspace] section has a path covering a directory.
function! s:WorkspaceArrayCovers(section, key, workspace_root, dir) abort
    let l:pattern = '\v(^|\n)\s*' . a:key . '\s*\=\s*\[\zs[^\]]*'
    let l:parent_dirs = ale#path#Upwards(a:dir)

    for l:item in split(matchstr(a:section, l:pattern), ',')
        let l:item = trim(l:item, " \t\n\"'/")

        if !empty(l:item)
            let l:path = ale#path#Simplify(a:workspace_root . '/' . l:item)

            if index(l:parent_dirs, l:path) >= 0
                return 1
            endif
        endif
    endfor

    return 0
endfunction

" Find the root of the workspace a crate belongs to, by the same rules as Cargo.
" The crates in a workspace can then share one rust-analyzer server.
function! s:FindWorkspaceRoot(buffer, crate_root) abort
    let l:directories = ale#path#Upwards(a:crate_root)

    for l:dir in ale#path#SearchDirectories(a:buffer, l:directories)
        let l:cargo_file = l:dir . '/Cargo.toml'

        if !filereadable(l:cargo_file)
            continue
        endif

        let l:lines = map(readfile(l:cargo_file), 'substitute(v:val, "#.*", "", "")')

        " Tables like [workspace.dependencies] also make a workspace.
        if match(l:lines, '\v^\s*\[\s*workspace\s*[.\]]') < 0
            continue
        endif

        let l:section = matchstr(
        \   join(l:lines + ['['], "\n"),
        \   '\v(^|\n)\s*\[\s*workspace\s*\]\zs\_.{-}\ze\n\s*\['
        \)

        if s:WorkspaceArrayCovers(l:section, 'members', l:dir, a:crate_root)
        \|| !s:WorkspaceArrayCovers(l:section, 'exclude', l:dir, a:crate_root)
            return l:dir
        endif
    endfor

    return a:crate_root
endfunction

function! ale_linters#rust#analyzer#GetProjectRoot(buffer) abort
    " Try to find nearest Cargo.toml for cargo projects
    let l:cargo_file = ale#path#FindNearestFile(a:buffer, 'Cargo.toml')

    if !empty(l:cargo_file)
        return s:FindWorkspaceRoot(a:buffer, fnamemodify(l:cargo_file, ':h'))
    endif

    " Try to find nearest rust-project.json for non-cargo projects
    let l:rust_project = ale#path#FindNearestFile(a:buffer, 'rust-project.json')

    if !empty(l:rust_project)
        return fnamemodify(l:rust_project, ':h')
    endif

    return ''
endfunction

call ale#linter#Define('rust', {
\   'name': 'analyzer',
\   'aliases': ['rust_analyzer'],
\   'lsp': 'stdio',
\   'initialization_options': {b -> ale#Var(b, 'rust_analyzer_config')},
\   'executable': {b -> ale#Var(b, 'rust_analyzer_executable')},
\   'command': function('ale_linters#rust#analyzer#GetCommand'),
\   'project_root': function('ale_linters#rust#analyzer#GetProjectRoot'),
\})
