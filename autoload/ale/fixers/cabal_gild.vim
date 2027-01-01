" Author: bishoe01
" Description: Format .cabal files with https://github.com/tfausak/cabal-gild

call ale#Set('cabal_cabal_gild_executable', 'cabal-gild')

function! ale#fixers#cabal_gild#Fix(buffer) abort
    let l:executable = ale#Var(a:buffer, 'cabal_cabal_gild_executable')

    return {
    \   'command': ale#Escape(l:executable) . ' --stdin %s',
    \}
endfunction
