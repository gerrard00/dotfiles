let g:hasGithub = executable('gh') ? 1 : 0

if g:hasGithub == 1
  function! CopyGithubBrowseUrl()
      let l:file_dir = fnamemodify(expand('%'), ':p:h')
      let l:repo_root = trim(system('git -C ' . shellescape(l:file_dir) . ' rev-parse --show-toplevel'))
      let l:absolute_path = fnamemodify(expand('%'), ':p')
      let l:current_file_path = substitute(l:absolute_path, '^' . l:repo_root . '/', '', '')
      let l:current_line = line('.')

      let l:branch_command = 'git -C ' . shellescape(l:file_dir) . ' branch --show-current'
      let l:branch_name = system(l:branch_command)
      let l:clean_branch_name = substitute(l:branch_name, '\n\+$', '', '')
      let l:command =  'gh browse -b ' . l:clean_branch_name . ' ' . l:current_file_path . ':' . l:current_line . ' -n '
      let l:url = system(l:command)
      let l:clean_url = substitute(l:url, '\n\+$', '', '')
      let @+=l:clean_url
      echo 'Copied GH browse url to clipboard: ' . l:clean_url
  endfunction

  command! CopyGithubBrowseUrl call CopyGithubBrowseUrl()

  nnoremap <silent> <Leader>ghb :CopyGithubBrowseUrl<CR>
endif
