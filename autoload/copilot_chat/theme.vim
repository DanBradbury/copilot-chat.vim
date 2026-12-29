vim9script

def Color(group: string, attr: string, fallback: string): string
  var value: string = synIDattr(synIDtrans(hlID(group)), attr .. '#', 'gui')
  return value =~# '^#\x\{6}$' ? value : fallback
enddef

def Blend(base: string, tint: string, percent: number): string
  var result: string = '#'
  for i in [1, 3, 5]
    var a: number = str2nr(base[i : i + 1], 16)
    var b: number = str2nr(tint[i : i + 1], 16)
    result ..= printf('%02x', ((100 - percent) * a + percent * b) / 100)
  endfor
  return result
enddef

def Paint(group: string, fg: string, index: number, style: string = 'NONE', background: string = ''): void
  execute $'highlight Copilot{group} gui={style} cterm={style} guifg={fg} ctermfg={index}' .. background
enddef

const waitingColors = ['#33FF33', '#4DFF33', '#66FF33', '#80FF33', '#99FF33', '#B3FF33', '#CCFF33', '#E6FF33', '#FFFF33']
const waitingTerminal = [46, 118, 154, 190, 226, 227, 228, 229, 230]

export def WaitingColor(step: number): void
  Paint('Waiting', waitingColors[step], waitingTerminal[step])
enddef

export def Apply(): void
  var dark: bool = &background ==# 'dark'
  var bg: string = Color('Normal', 'bg', dark ? '#282c34' : '#fafafa')
  var fg: string = Color('Normal', 'fg', dark ? '#d7dce5' : '#373c46')
  # Keep the three accents recognizable even when a scheme uses unusual hues.
  var gold: string = Blend(dark ? '#efc27d' : '#915507', Color('Number', 'fg', fg), 15)
  var blue: string = Blend(dark ? '#8dc8ff' : '#195fac', Color('Function', 'fg', fg), 15)
  var teal: string = Blend(dark ? '#8cdacb' : '#00756a', Color('Type', 'fg', fg), 15)
  var muted: string = Blend(bg, fg, 69)
  var limited: bool = str2nr(&t_Co) < 256
  var panel: string = ' guibg=' .. Blend(bg, fg, 7) .. ' ctermbg=' .. (limited ? 'NONE' : (dark ? '236' : '254'))
  var amberIndex: number = limited ? (dark ? 11 : 3) : (dark ? 222 : 130)
  var blueIndex: number = limited ? (dark ? 12 : 4) : (dark ? 117 : 25)
  var grayIndex: number = limited ? (dark ? 7 : 8) : (dark ? 248 : 241)

  Paint('Heading', gold, amberIndex, 'bold')
  Paint('Section', blue, blueIndex, 'bold')
  Paint('User', teal, limited ? (dark ? 14 : 6) : (dark ? 116 : 30), 'bold')
  Paint('SeparatorLine', Blend(bg, fg, 26), limited ? 8 : (dark ? 240 : 251))
  Paint('Welcome', muted, grayIndex)
  WaitingColor(0)
  Paint('CodeLabel', muted, grayIndex, 'italic', panel)
  Paint('Inline', gold, amberIndex, 'NONE', panel)
  execute 'highlight CopilotCodeShade' .. panel
  highlight default link CopilotAssistant CopilotSection
  highlight default link CopilotNumber CopilotHeading
  highlight default link CopilotRule CopilotSeparatorLine
  highlight default link CopilotPrompt CopilotUser
  highlight default link CopilotFiles CopilotInline
  highlight default link CopilotCodeFence Comment
  highlight default link CopilotCodeFenceEnd Comment
  highlight default link CopilotCodeLang CopilotSection
  highlight default link CopilotBullet Special
  highlight default link CopilotQuote Comment
  highlight default link CopilotLink Underlined
  highlight default CopilotBold term=bold cterm=bold gui=bold
  highlight default CopilotItalic term=italic cterm=italic gui=italic
enddef
