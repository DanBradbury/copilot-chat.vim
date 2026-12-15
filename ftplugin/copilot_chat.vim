vim9script

setlocal wrap nonumber norelativenumber nobreakindent

if exists('g:copilot_chat_disable_mappings') && g:copilot_chat_disable_mappings == 1
  finish
endif

nnoremap <buffer> <leader>cs :CopilotChatSubmit<CR>
nnoremap <buffer> <CR> :CopilotChatSubmit<CR>
nnoremap <silent> <buffer> <leader>cy <Cmd>CopilotChatYankCode<CR>

if empty(&statusline) && !exists('g:loaded_airline')
  &l:statusline = '%f%=%<Enter send   <leader>cy copy code'
endif
nnoremap <silent> <buffer> ]] <Cmd>call copilot_chat#markdown#Jump(v:false, v:true)<CR>
nnoremap <silent> <buffer> [[ <Cmd>call copilot_chat#markdown#Jump(v:false, v:false)<CR>
nnoremap <silent> <buffer> ]c <Cmd>call copilot_chat#markdown#Jump(v:true, v:true)<CR>
nnoremap <silent> <buffer> [c <Cmd>call copilot_chat#markdown#Jump(v:true, v:false)<CR>
