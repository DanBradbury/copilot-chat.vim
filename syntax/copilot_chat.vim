vim9script
scriptencoding utf-8

b:copilot_languages = []
b:copilot_has_blocks = false
syntax sync fromstart

syntax match CopilotWelcome /^Welcome to Copilot Chat!.*$/
syntax match CopilotSeparatorIcon /^/
syntax match CopilotSeparatorIcon /^/
syntax match CopilotSeparatorLine / ━\+$/
syntax match CopilotWaiting /Waiting for response\.*$/
syntax match CopilotPrompt /^> .*/
syntax match CopilotFiles /^#file:.*/

syntax match CopilotCodeFence /^```\(\s*\w\+\)\?$/ contains=CopilotCodeLang
syntax match CopilotCodeLang /\w\+/ contained
syntax match CopilotCodeFenceEnd /^```$/

highlight CopilotWaiting ctermfg=46 guifg=#33FF33
highlight CopilotWelcome ctermfg=205 guifg=#ff69b4
highlight CopilotSeparatorIcon ctermfg=45 guifg=#00d7ff
highlight CopilotSeparatorLine ctermfg=205 guifg=#ff69b4
highlight CopilotPrompt ctermfg=230 guifg=#FFFF33
highlight CopilotCodeFence ctermfg=240 guifg=#585858
highlight CopilotCodeFenceEnd ctermfg=240 guifg=#585858
highlight CopilotCodeLang ctermfg=111 guifg=#87afff
highlight CopilotFiles ctermfg=12 guifg=#1E90FF

if !exists('g:syntax_on')
  syntax enable
endif

# Match PrettyView's subtle blend of Normal's foreground into its background.
def CodeColors(): void
  var dark = &background ==# 'dark'
  var bg = synIDattr(hlID('Normal'), 'bg#', 'gui')
  var fg = synIDattr(hlID('Normal'), 'fg#', 'gui')
  var shade = dark ? '#30343d' : '#eef1f5'
  if bg =~# '^#\x\{6}$' && fg =~# '^#\x\{6}$'
    shade = '#'
    for i in [1, 3, 5]
      var base = str2nr(bg[i : i + 1], 16)
      var ink = str2nr(fg[i : i + 1], 16)
      shade ..= printf('%02x', (93 * base + 7 * ink) / 100)
    endfor
  endif
  var background = ' guibg=' .. shade .. ' ctermbg=' .. (dark ? '236' : '254')
  var label = synIDattr(synIDtrans(hlID('Comment')), 'fg#', 'gui')
  if label !~# '^#\x\{6}$'
    label = dark ? '#8791a6' : '#606a80'
  endif
  execute 'highlight CopilotCodeShade' .. background
  execute 'highlight CopilotCodeLabel gui=italic cterm=italic guifg=' .. label
    .. ' ctermfg=' .. (dark ? '245' : '242') .. background
enddef

CodeColors()
if &background ==# 'dark'
  highlight CopilotInline ctermfg=222 ctermbg=237 guifg=#ffd787 guibg=#303744
else
  highlight CopilotInline ctermfg=90 ctermbg=254 guifg=#802362 guibg=#eee8ef
endif
highlight default link CopilotHeading Title
highlight default link CopilotBullet Special
highlight default link CopilotQuote Comment
highlight default link CopilotLink Underlined
highlight default CopilotBold term=bold cterm=bold gui=bold
highlight default CopilotItalic term=italic cterm=italic gui=italic

if get(b:, 'copilot_chat_pretty', get(g:, 'copilot_chat_pretty', 1))
  syntax cluster CopilotSpan contains=CopilotInline,CopilotBold,CopilotItalic,CopilotLink
  syntax region CopilotReply matchgroup=CopilotSeparatorIcon start=/^/ end=/^[] ━\+$/me=s-1 keepend transparent contains=CopilotSeparatorLine,CopilotHeading,CopilotBullet,CopilotTask,CopilotDone,CopilotQuote,@CopilotSpan,CopilotCodeBlock
  syntax match CopilotHeading /^#\{1,6}\s\+.*$/ contained contains=CopilotHash,@CopilotSpan
  syntax match CopilotHash /^#\{1,6}\s\+/ contained conceal
  syntax match CopilotBullet /^\s*\zs[-*+]\ze\s/ contained conceal cchar=•
  syntax match CopilotTask /^\s*\zs[-*+] \[ \]\ze\s/ contained conceal cchar=☐
  syntax match CopilotDone /^\s*\zs[-*+] \[[xX]\]\ze\s/ contained conceal cchar=☑
  syntax match CopilotQuote /^\s*> .*/ contained contains=CopilotBar,@CopilotSpan
  syntax match CopilotBar />/ contained conceal cchar=│
  syntax region CopilotBold matchgroup=Conceal start=/\*\*\ze\S/ end=/\*\*/ oneline concealends contained
  syntax region CopilotItalic matchgroup=Conceal start=/\*\@<!\*\ze[^*[:space:]]/ end=/\*/ oneline concealends contained
  syntax region CopilotInline matchgroup=Conceal start=/`/ end=/`/ oneline concealends contained
  syntax region CopilotLink matchgroup=Conceal start=/\[\ze[^]]\+\]([^)]\+)/ end=/\]([^)]\+)/ oneline concealends contained
endif
b:current_syntax = 'copilot_chat'
