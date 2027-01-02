" Author: w0rp <devw0rp@gmail.com>
" Description: Functions for working with paths in the filesystem.

let s:is_windows = has('win32') || has('win64') || has('win32unix')

let s:vcs_root_marker_map = {
\   'git': {'directories': ['.git'], 'files': ['.git']},
\   'got': {'directories': ['.got']},
\   'hg': {'directories': ['.hg']},
\}

" simplify a path, and fix annoying issues with paths on Windows.
"
" Forward slashes are changed to back slashes so path equality works better
" on Windows. Back slashes are changed to forward slashes on Unix.
"
" Unix paths can technically contain back slashes, but in practice no path
" should, and replacing back slashes with forward slashes makes linters work
" in environments like MSYS.
"
" Paths starting with more than one forward slash are changed to only one
" forward slash, to prevent the paths being treated as special MSYS paths.
function! ale#path#Simplify(path) abort
    if has('unix')
        let l:unix_path = substitute(a:path, '\\', '/', 'g')

        return substitute(simplify(l:unix_path), '^//\+', '/', 'g') " no-custom-checks
    endif

    let l:win_path = substitute(a:path, '/', '\\', 'g')

    return substitute(simplify(l:win_path), '^\\\+', '\', 'g') " no-custom-checks
endfunction

" Simplify a path without a Windows drive letter.
" This function can be used for checking if paths are equal.
function! ale#path#RemoveDriveLetter(path) abort
    return s:is_windows && a:path[1:2] =~# '^:[/\\]$'
    \   ? ale#path#Simplify(a:path[2:])
    \   : ale#path#Simplify(a:path)
endfunction

function! s:JoinSearchDirectories(directories) abort
    return join(map(copy(a:directories), {_, dir -> escape(dir, ' ,;')}), ',')
endfunction

" Search only the given directories, in order.
function! ale#path#FindFileInDirectories(filename, directories) abort
    " no-custom-checks
    return findfile(a:filename, s:JoinSearchDirectories(a:directories))
endfunction

function! s:UpwardSearchPath(buffer, ...) abort
    let l:filename = fnamemodify(bufname(a:buffer), ':p')

    if !empty(ale#Var(a:buffer, 'search_stop_directories'))
        let l:directories = ale#path#Upwards(fnamemodify(l:filename, ':h'))
        let l:search = ale#path#SearchDirectories(a:buffer, l:directories)

        if l:search isnot l:directories
            " An explicit path list also handles literal semicolons in directories.
            return s:JoinSearchDirectories(l:search)
        endif
    endif

    let l:path = get(a:000, 0, '')

    return empty(l:path) ? fnameescape(l:filename) . ';' : l:path
endfunction

" Given a buffer and a filename, find the nearest file by searching upwards
" through the paths relative to the given buffer.
function! ale#path#FindNearestFile(buffer, filename) abort
    " no-custom-checks
    let l:relative_path = findfile(a:filename, s:UpwardSearchPath(a:buffer))

    if !empty(l:relative_path)
        return ale#path#Simplify(resolve(fnamemodify(l:relative_path, ':p')))
    endif

    return ''
endfunction

" Given a buffer and a directory name, find the nearest directory by searching upwards
" through the paths relative to the given buffer. Pass a Vim search path as
" the third argument to use it by default and keep the path returned by Vim.
function! ale#path#FindNearestDirectory(buffer, directory_name, ...) abort
    let l:path = s:UpwardSearchPath(a:buffer, get(a:000, 0, ''))
    " no-custom-checks
    let l:relative_path = finddir(a:directory_name, l:path)

    if a:0
        return l:relative_path
    endif

    if !empty(l:relative_path)
        return ale#path#Simplify(resolve(fnamemodify(l:relative_path, ':p')) . '/')
    endif

    return ''
endfunction

" Given a buffer and a filename, find the nearest file or directory by
" searching upwards through the paths relative to the given buffer.
function! ale#path#FindNearestFileOrDirectory(buffer, filename) abort
    let l:search_path = s:UpwardSearchPath(a:buffer)
    " no-custom-checks
    let l:relative_path_file = findfile(a:filename, l:search_path)
    " no-custom-checks
    let l:relative_path_dir = finddir(a:filename, l:search_path)

    " If we find both a file and directory, choose the shorter response by
    " making the longer one empty instead.
    if !empty(l:relative_path_file) && !empty(l:relative_path_dir)
        if strlen(l:relative_path_file) > strlen(l:relative_path_dir)
            let l:relative_path_dir = ''
        else
            let l:relative_path_file = ''
        endif
    endif

    if !empty(l:relative_path_file)
        return resolve(fnamemodify(l:relative_path_file, ':p'))
    endif

    if !empty(l:relative_path_dir)
        return ale#path#Simplify(resolve(fnamemodify(l:relative_path_dir, ':p')) . '/')
    endif

    return ''
endfunction

function! s:NearestVCSRoot(nearest_root, marker_path) abort
    if empty(a:marker_path)
        return a:nearest_root
    endif

    let l:root = ale#path#Simplify(ale#path#Dirname(a:marker_path))

    return empty(a:nearest_root) || strlen(l:root) > strlen(a:nearest_root)
    \   ? l:root
    \   : a:nearest_root
endfunction

" Given a buffer, find the nearest root directory for selected version control
" systems by searching for VCS marker files and directories.
function! ale#path#FindVCSRoot(buffer) abort
    let l:nearest_root = ''

    for l:vcs in ale#Var(a:buffer, 'vcs_root')
        let l:config = get(s:vcs_root_marker_map, l:vcs, {})

        for l:directory in get(l:config, 'directories', [])
            let l:nearest_root = s:NearestVCSRoot(
            \   l:nearest_root,
            \   ale#path#FindNearestDirectory(a:buffer, l:directory)
            \)
        endfor

        for l:file in get(l:config, 'files', [])
            let l:nearest_root = s:NearestVCSRoot(
            \   l:nearest_root,
            \   ale#path#FindNearestFile(a:buffer, l:file)
            \)
        endfor
    endfor

    return l:nearest_root
endfunction

" Given a buffer, a string to search for, and a global fallback for when
" the search fails, look for a file in parent paths, and if that fails,
" use the global fallback path instead.
function! ale#path#ResolveLocalPath(buffer, search_string, global_fallback) abort
    " Search for a locally installed file first.
    let l:path = ale#path#FindNearestFile(a:buffer, a:search_string)

    " If the search fails, try the global executable instead.
    if empty(l:path)
        let l:path = a:global_fallback
    endif

    return l:path
endfunction

" Given a buffer number, a base variable name, and a list of paths to search
" for in ancestor directories, detect the executable path for a program.
function! ale#path#FindNearestExecutable(buffer, path_list) abort
    for l:path in a:path_list
        if ale#path#IsAbsolute(l:path)
            let l:executable = filereadable(l:path) ? l:path : ''
        else
            let l:executable = ale#path#FindNearestFile(a:buffer, l:path)
        endif

        if !empty(l:executable)
            return l:executable
        endif
    endfor

    return ''
endfunction

" Given a buffer number, a base variable name, and a list of paths to search
" for in ancestor directories, detect the executable path for a program.
"
" The use_global and executable options for the relevant program will be used.
function! ale#path#FindExecutable(buffer, base_var_name, path_list) abort
    if ale#Var(a:buffer, a:base_var_name . '_use_global')
        return ale#Var(a:buffer, a:base_var_name . '_executable')
    endif

    let l:nearest = ale#path#FindNearestExecutable(a:buffer, a:path_list)

    if !empty(l:nearest)
        return l:nearest
    endif

    return ale#Var(a:buffer, a:base_var_name . '_executable')
endfunction

" Return 1 if a path is an absolute path.
function! ale#path#IsAbsolute(filename) abort
    if s:is_windows
        return a:filename[:0] =~# '[\\/]' || a:filename[0:2] =~? '[A-Z]:[/\\]'
    else
        return a:filename[:0] is# '/'
    endif
endfunction

let s:temp_dir = ale#path#Simplify(fnamemodify(ale#util#Tempname(), ':h:h'))

if s:temp_dir is# ale#path#Simplify(fnamemodify(s:temp_dir, ':h'))
    " :h:h resolved to a root path; use :h instead.
    let s:temp_dir = ale#path#Simplify(fnamemodify(ale#util#Tempname(), ':h'))
endif

let s:resolved_temp_dir = resolve(s:temp_dir)

" Given a filename, return 1 if the file represents some temporary file
" created by Vim. If the temporary location is symlinked (e.g. macOS), some
" linters may report the resolved version of the path, so both are checked.
function! ale#path#IsTempName(filename) abort
    let l:filename = ale#path#Simplify(a:filename)

    return l:filename[:len(s:temp_dir) - 1] is# s:temp_dir
    \|| l:filename[:len(s:resolved_temp_dir) - 1] is# s:resolved_temp_dir
endfunction

" Given a base directory, which must not have a trailing slash, and a
" filename, which may have an absolute path a path relative to the base
" directory, return the absolute path to the file.
function! ale#path#GetAbsPath(base_directory, filename) abort
    if ale#path#IsAbsolute(a:filename)
        return ale#path#Simplify(a:filename)
    endif

    let l:sep = s:is_windows ? '\' : '/'

    return ale#path#Simplify(a:base_directory . l:sep . a:filename)
endfunction

" Given a path, return the directory name for that path, with no trailing
" slashes. If the argument is empty(), return an empty string.
function! ale#path#Dirname(path) abort
    if empty(a:path)
        return ''
    endif

    " For /foo/bar/ we need :h:h to get /foo
    if a:path[-1:] is# '/' || (s:is_windows && a:path[-1:] is# '\')
        return fnamemodify(a:path, ':h:h')
    endif

    return fnamemodify(a:path, ':h')
endfunction

" Given a buffer number and a relative or absolute path, return 1 if the
" two paths represent the same file on disk.
function! ale#path#IsBufferPath(buffer, complex_filename) abort
    " If the path is one of many different names for stdin, we have a match.
    if a:complex_filename is# '-'
    \|| a:complex_filename is# 'stdin'
    \|| a:complex_filename[:0] is# '<'
        return 1
    endif

    let l:test_filename = ale#path#Simplify(a:complex_filename)

    if l:test_filename[:1] is# './' || l:test_filename[:1] is# '.\'
        let l:test_filename = l:test_filename[2:]
    endif

    if l:test_filename[:1] is# '..'
        " Remove ../../ etc. from the front of the path.
        let l:test_filename = substitute(l:test_filename, '\v^(\.\.[/\\])+', '/', '')
    endif

    " Use the basename for temporary files, as they are likely our files.
    if ale#path#IsTempName(l:test_filename)
        let l:test_filename = fnamemodify(l:test_filename, ':t')
    endif

    let l:buffer_filename = ale#path#Simplify(expand('#' . a:buffer . ':p'))

    return l:buffer_filename is# l:test_filename
    \   || l:buffer_filename[-len(l:test_filename):] is# l:test_filename
endfunction

" Given a path, return every component of the path, moving upwards.
function! ale#path#Upwards(path) abort
    let l:pattern = s:is_windows ? '\v/+|\\+' : '\v/+'
    let l:sep = s:is_windows ? '\' : '/'
    let l:parts = split(ale#path#Simplify(a:path), l:pattern)
    let l:path_list = []

    while !empty(l:parts)
        call add(l:path_list, join(l:parts, l:sep))
        let l:parts = l:parts[:-2]
    endwhile

    if s:is_windows && a:path =~# '^[a-zA-z]:\'
        " Add \ to C: for C:\, etc.
        let l:path_list[-1] .= '\'
    elseif a:path[0] is# '/'
        " If the path starts with /, even on Windows, add / and / to all paths.
        call map(l:path_list, '''/'' . v:val')
        call add(l:path_list, '/')
    endif

    return l:path_list
endfunction

function! s:NormalizeSearchDirectory(path) abort
    return substitute(ale#path#Simplify(a:path), '[/\\]\+$', '', '')
endfunction

" Bound an upward file search at the nearest configured ancestor, inclusive.
" An explicit directory list can be passed for searches with a different start.
function! ale#path#SearchDirectories(buffer, ...) abort
    let l:directories = a:0
    \   ? a:1
    \   : ale#path#Upwards(expand('#' . a:buffer . ':p:h'))
    let l:stops = ale#Var(a:buffer, 'search_stop_directories')

    if !empty(l:stops)
        let l:stops = map(copy(l:stops), {_, path -> s:NormalizeSearchDirectory(path)})

        for l:index in range(len(l:directories))
            let l:directory = s:NormalizeSearchDirectory(l:directories[l:index])

            if index(l:stops, l:directory, 0, s:is_windows) >= 0
                return l:directories[:l:index]
            endif
        endfor
    endif

    return l:directories
endfunction

" Bound a search from a resolved project marker by the buffer's stop directory.
function! ale#path#SearchDirectoriesFromResolvedPath(buffer, directory) abort
    let l:directories = ale#path#Upwards(a:directory)

    if empty(ale#Var(a:buffer, 'search_stop_directories'))
        return l:directories
    endif

    let l:search = ale#path#SearchDirectories(a:buffer, l:directories)
    let l:buffer_directories = ale#path#Upwards(expand('#' . a:buffer . ':p:h'))
    let l:buffer_search = ale#path#SearchDirectories(a:buffer, l:buffer_directories)

    if l:buffer_search is l:buffer_directories
        return l:search
    endif

    let l:stop = s:NormalizeSearchDirectory(resolve(l:buffer_search[-1]))
    let l:normalized = map(copy(l:directories), {_, path -> s:NormalizeSearchDirectory(path)})
    let l:index = index(l:normalized, l:stop, 0, s:is_windows)

    " The resolved marker can lead to a different directory tree.
    return l:index < 0 ? [] : l:search[:l:index]
endfunction

" Convert a filesystem path to a file:// URI
" relatives paths will not be prefixed with the protocol.
" For Windows paths, the `:` in C:\ etc. will not be percent-encoded.
function! ale#path#ToFileURI(path) abort
    let l:has_drive_letter = a:path[1:2] is# ':\'

    return substitute(
    \   ((l:has_drive_letter || a:path[:0] is# '/') ? 'file://' : '')
    \       . (l:has_drive_letter ? '/' . a:path[:2] : '')
    \       . ale#uri#Encode(l:has_drive_letter ? a:path[3:] : a:path),
    \   '\\',
    \   '/',
    \   'g',
    \)
endfunction

function! ale#path#FromFileURI(uri) abort
    if a:uri[:6] is? 'file://'
        let l:encoded_path = a:uri[7:]
    elseif a:uri[:4] is? 'file:'
        let l:encoded_path = a:uri[5:]
    else
        let l:encoded_path = a:uri
    endif

    let l:path = ale#uri#Decode(l:encoded_path)

    " If the path is like /C:/foo/bar, it should be C:\foo\bar instead.
    if s:is_windows && l:path =~# '^/[a-zA-Z][:|]'
        let l:path = substitute(l:path[1:], '/', '\\', 'g')
        let l:path = l:path[0] . ':' . l:path[2:]
    endif

    return l:path
endfunction
