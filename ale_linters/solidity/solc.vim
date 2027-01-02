" Author: Karl Bartel <karl42@gmail.com> - http://karl.berlin/
" Description: Report solc compiler errors in Solidity code

call ale#Set('solidity_solc_executable', 'solc')
call ale#Set('solidity_solc_options', '')

function! ale_linters#solidity#solc#Handle(buffer, lines) abort
    " Matches patterns like the following:
    " Error: Expected ';' but got '('
    "    --> /path/to/file/file.sol:1:10:)
    "
    " Some messages only name a file:
    " Warning: SPDX license identifier not provided in source file.
    " --> /path/to/file/file.sol
    "
    " A message can be followed by notes that point at related code:
    " Note: The shadowed declaration is here:
    "    --> /path/to/file/file.sol:3:5:
    let l:pattern = '\v(Error|Warning): (.*)$'
    let l:location_pattern = '\v^\s*--\> (.{-})%(:(\d+):(\d+):)?\s*$'
    let l:output = []
    " The message which is still waiting for its location.
    let l:item = {}

    for l:line in a:lines
        let l:match = matchlist(l:line, l:pattern)

        if !empty(l:match)
            let l:item = {
            \   'lnum': 0,
            \   'col': 0,
            \   'text': l:match[2],
            \   'type': l:match[1] is? 'Error' ? 'E' : 'W',
            \}

            call add(l:output, l:item)
        elseif l:line =~# '\v^Note:'
            " The location of a note must not replace the one of the message.
            let l:item = {}
        elseif !empty(l:item)
            let l:match = matchlist(l:line, l:location_pattern)

            if !empty(l:match)
                let l:item.lnum = l:match[2] + 0
                let l:item.col = l:match[3] + 0

                " Comparing the names first keeps Token.sol apart from
                " MyToken.sol in the same directory.
                let l:name = fnamemodify(l:match[1], ':t')

                if l:name isnot# expand('#' . a:buffer . ':t')
                \|| !ale#path#IsBufferPath(a:buffer, l:match[1])
                    " Use the full path when the file can be found, so the
                    " name cannot be mistaken for the one of another buffer.
                    let l:path = ale#path#FindNearestFile(a:buffer, l:match[1])
                    let l:item.filename = empty(l:path) ? l:match[1] : l:path
                endif

                let l:item = {}
            endif
        endif
    endfor

    return l:output
endfunction

function! ale_linters#solidity#solc#GetCommand(buffer) abort
    let l:executable = ale#Var(a:buffer, 'solidity_solc_executable')

    return l:executable . ale#Pad(ale#Var(a:buffer, 'solidity_solc_options')) . ' %s'
endfunction

call ale#linter#Define('solidity', {
\   'name': 'solc',
\   'executable': {b -> ale#Var(b, 'solidity_solc_executable')},
\   'command': function('ale_linters#solidity#solc#GetCommand'),
\   'callback': 'ale_linters#solidity#solc#Handle',
\   'output_stream': 'stderr',
\})
