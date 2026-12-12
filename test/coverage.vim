vim9script
# Coverage from a Vim profile log (see :help profile).
#
# The profiler prints a count next to every line it ran: function bodies in
# FUNCTION sections ("Defined: file:line" says where), other script lines in
# SCRIPT sections. A line with no count either never ran or cannot run, so
# lines that can never run (blank, comments, end*/else/def headers, ...) are
# left out of the totals.
#
# Known profiler gap: Vim never counts a `return` line inside a :def
# function, even when it runs, so `return` lines are left out too. Function
# coverage (from "Called N times") does not have this gap.

const not_executable = '^\s*\(#.*\|".*\|\)$'
  .. '\|^\s*\(end\w*\|else\|finally\|try\|vim9script\|scriptencoding\>.*\)\s*$'
  .. '\|^\s*\(export\s\+\)\=\(def\|function\)!\=\s'
  .. '\|^\s*return\>'
  .. '\|^\s*\(}\|]\|)\)[,)]*\s*$'
  .. '\|^\s*\\'
const func_header = '^\s*\(export\s\+\)\=\(def\|function\)!\=\s\+\%(g:\)\=\h'

# Returns the report as lines and writes the never-run lines of each file to
# `missed_file`, as file:line: text (loadable with :cfile).
export def Report(root: string, log: string, missed_file: string): list<string>
  var hits: dict<dict<bool>> = {}     # file -> {lnum: true}
  var called: dict<dict<bool>> = {}   # file -> {def line: true}
  var file = ''
  var func_start = -1
  var defined_at = 0
  var body_lnum = 0
  var in_lines = false

  for line in readfile(log)
    if line =~ '^SCRIPT\s'
      file = Normalize(matchstr(line, '^SCRIPT\s\+\zs.*'))
      func_start = -1
      in_lines = false
    elseif line =~ '^FUNCTION\s'
      file = ''
      func_start = -1
      in_lines = false
    elseif line =~ '^\s*Defined:\s'
      var m = matchlist(line, '^\s*Defined:\s\+\(.\{-}\)\%(:\| line \)\(\d\+\)$')
      if !empty(m)
        file = Normalize(m[1])
        defined_at = str2nr(m[2])
        func_start = defined_at + 1
      endif
    elseif line =~ '^Called\s\+\d\+' && func_start > 0
      if str2nr(matchstr(line, '\d\+')) > 0
        called->extend({[file]: {}}, 'keep')
        called[file][defined_at] = true
      endif
    elseif line =~ '^count\s'
      in_lines = !empty(file)
      body_lnum = func_start > 0 ? func_start : 1
    elseif in_lines
      if empty(line)
        in_lines = false
        continue
      endif
      if line[: 4] =~ '\d'
        hits->extend({[file]: {}}, 'keep')
        hits[file][body_lnum] = true
      endif
      body_lnum += 1
    endif
  endfor

  var result = ['', 'Coverage      lines            functions        file']
  var missed: list<string> = []
  var t = {hit: 0, lines: 0, called: 0, funcs: 0}
  var prefix = Normalize(root)->substitute('/\=$', '/', '')
  for path in hits->keys()->sort()
    if stridx(path, prefix) != 0
      continue
    endif
    var rel = path[len(prefix) :]
    var src = readfile(path)
    var f = {hit: 0, lines: 0, called: 0, funcs: 0}
    for i in range(len(src))
      if src[i] =~ func_header
        f.funcs += 1
        f.called += called->get(path, {})->has_key(i + 1) ? 1 : 0
      endif
      if src[i] =~ not_executable
        continue
      endif
      f.lines += 1
      if hits[path]->has_key(i + 1)
        f.hit += 1
      else
        missed->add($'{rel}:{i + 1}: {trim(src[i])}')
      endif
    endfor
    for k in keys(t)
      t[k] += f[k]
    endfor
    result->add(Row(f, rel))
  endfor
  result->add(Row(t, 'TOTAL'))
  writefile(missed, missed_file)
  result->add($'Lines never run: {fnamemodify(missed_file, ':~:.')}')
  return result
enddef

def Row(c: dict<number>, name: string): string
  return printf('  %5.1f%% %4d/%-4d   %5.1f%% %3d/%-3d   %s',
    Percent(c.hit, c.lines), c.hit, c.lines,
    Percent(c.called, c.funcs), c.called, c.funcs, name)
enddef

def Normalize(path: string): string
  return fnamemodify(path, ':p')->tr('\', '/')
enddef

def Percent(n: number, d: number): float
  return d == 0 ? 100.0 : 100.0 * n / d
enddef
