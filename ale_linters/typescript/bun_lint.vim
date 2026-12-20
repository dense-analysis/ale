" Author: volatilization <volatilization@yandex.ru>
" Description: bun lint for TypeScript files

call ale#linter#Define('typescript', {
\   'name': 'bun_lint',
\   'output_stream': 'both',
\   'executable': function('ale#handlers#bun#GetExecutable'),
\   'cwd': function('ale#handlers#bun#GetCwd'),
\   'command': function('ale#handlers#bun#GetLintCommand'),
\   'callback': 'ale#handlers#bun#HandleLint',
\})
