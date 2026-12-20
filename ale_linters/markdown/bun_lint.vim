" Author: volatilization <volatilization@yandex.ru>
" Description: bun lint for Markdown files

call ale#linter#Define('markdown', {
\   'name': 'bun_lint',
\   'output_stream': 'both',
\   'executable': function('ale#handlers#bun#GetExecutable'),
\   'cwd': function('ale#handlers#bun#GetCwd'),
\   'command': function('ale#handlers#bun#GetLintCommand'),
\   'callback': 'ale#handlers#bun#HandleLint',
\})
