vim9script
scriptencoding utf-8

b:copilot_languages = []
b:copilot_has_blocks = false
syntax sync fromstart

import autoload 'copilot_chat/theme.vim' as theme

syntax match CopilotWelcome /\%1l^Welcome to Copilot Chat!$/
syntax match CopilotUser /^You\ze ─\+$/
syntax match CopilotAssistant /^Copilot\ze ─\+$/
syntax match CopilotSeparatorLine / ─\+$/
syntax match CopilotWaiting /^Waiting for response\.*$/
syntax match CopilotPrompt /^> .*/
syntax match CopilotFiles /^#file:.*/

syntax match CopilotCodeFence /^```\(\s*\w\+\)\?$/ contains=CopilotCodeLang
syntax match CopilotCodeLang /\w\+/ contained
syntax match CopilotCodeFenceEnd /^```$/

if !exists('g:syntax_on')
  syntax enable
endif

theme.Apply()
if get(b:, 'copilot_chat_pretty', get(g:, 'copilot_chat_pretty', 1))
  syntax cluster CopilotSpan contains=CopilotInline,CopilotBold,CopilotItalic,CopilotLink
  syntax region CopilotReply matchgroup=CopilotAssistant start=/^Copilot\ze ─\+$/ end=/^You ─\+$/me=s-1 keepend transparent contains=CopilotSeparatorLine,CopilotHeading,CopilotSection,CopilotRule,CopilotBullet,CopilotTask,CopilotDone,CopilotQuote,@CopilotSpan,CopilotCodeBlock
  syntax match CopilotHeading /^#\s\+.*$/ contained contains=CopilotHash,CopilotNumber,@CopilotSpan
  syntax match CopilotSection /^#\{2,6}\s\+.*$/ contained contains=CopilotHash,CopilotNumber,@CopilotSpan
  syntax match CopilotNumber /\%(^#\{1,6}\s\+\)\@<=\d\+[.)]\ze\s/ contained
  if has('textprop') && has('conceal') && has('patch-9.0.1000')
    syntax match CopilotRule /^---\+\s*$/ contained conceal
  endif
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
