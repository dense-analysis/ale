" Author: Hermes Labs
" Description: Run LintLang on agent instruction Markdown files.
" Source example: https://github.com/hermes-labs-ai/lintlang/tree/main/examples/ale

call ale#Set('markdown_lintlang_executable', 'lintlang')

function! ale_linters#markdown#lintlang#GetCommand(buffer) abort
    let l:basename = fnamemodify(bufname(a:buffer), ':t')

    if index(['AGENTS.md', 'CLAUDE.md', 'GEMINI.md', 'SKILL.md'], l:basename) < 0
        return ''
    endif

    return '%e scan --format json --stdin-filename %s -'
endfunction

function! ale_linters#markdown#lintlang#Handle(buffer, lines) abort
    let l:failure = {
    \   'lnum': 1,
    \   'type': 'E',
    \   'code': 'LINTLANG',
    \   'text': 'LintLang did not return a scan report. Check :ALEInfo and the installed CLI.',
    \}

    try
        let l:reports = json_decode(join(a:lines, "\n"))
    catch
        return [l:failure]
    endtry

    if type(l:reports) isnot v:t_list || len(l:reports) != 1
    \   || type(l:reports[0]) isnot v:t_dict
    \   || type(get(l:reports[0], 'structural_findings', v:null)) isnot v:t_list
        return [l:failure]
    endif

    let l:report = l:reports[0]

    if get(l:report, 'verdict', '') is# 'ERROR'
        let l:failure.text = get(l:report, 'input_error', v:null)

        if type(l:failure.text) isnot v:t_string || empty(l:failure.text)
            let l:failure.text = 'LintLang could not inspect this buffer.'
        endif

        return [l:failure]
    endif

    let l:items = []

    for l:finding in l:report.structural_findings
        let l:line = get(l:finding, 'line', v:null)
        let l:severity = get(l:finding, 'severity', 'medium')

        call add(l:items, {
        \   'lnum': type(l:line) is v:t_number && l:line > 0 ? l:line : 1,
        \   'type': index(['critical', 'high'], l:severity) >= 0 ? 'E' : 'W',
        \   'code': get(l:finding, 'pattern_id', 'LINTLANG'),
        \   'text': get(l:finding, 'description', 'LintLang finding.'),
        \   'detail': get(l:finding, 'suggestion', ''),
        \})
    endfor

    return l:items
endfunction

call ale#linter#Define('markdown', {
\   'name': 'lintlang',
\   'executable': {buffer -> ale#Var(buffer, 'markdown_lintlang_executable')},
\   'command': function('ale_linters#markdown#lintlang#GetCommand'),
\   'callback': function('ale_linters#markdown#lintlang#Handle'),
\})
