" Author: danyalyrn <https://github.com/danyalyrn>
" Description: The language server of the Blood compiler

call ale#Set('blood_blood_lsp_executable', 'blood')

function! ale_linters#blood#blood_lsp#GetProjectRoot(buffer) abort
    for l:name in ['workspace.blood', 'package.blood']
        let l:file = ale#path#FindNearestFile(a:buffer, l:name)

        if !empty(l:file)
            return fnamemodify(l:file, ':p:h')
        endif
    endfor

    return ''
endfunction

call ale#linter#Define('blood', {
\   'name': 'blood_lsp',
\   'lsp': 'stdio',
\   'executable': {b -> ale#Var(b, 'blood_blood_lsp_executable')},
\   'command': '%e lsp',
\   'project_root': function('ale_linters#blood#blood_lsp#GetProjectRoot'),
\})
