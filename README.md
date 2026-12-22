<div align="center">
  <img src="doc/images/logo.svg" width="120" alt="Copilot Chat for Vim logo" />
  <h1>copilot-chat.vim</h1>
</div>

<p align="center">
  <a href="https://github.com/DanBradbury/copilot-chat.vim/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/DanBradbury/copilot-chat.vim/test.yml?branch=main&amp;event=push&amp;style=flat-square&amp;logo=vim&amp;logoColor=ffffff&amp;label=CI&amp;labelColor=1E40AF&amp;color=347D39" alt="CI status" /></a>
  <a href="https://github.com/DanBradbury/copilot-chat.vim/actions/workflows/lint.yml"><img src="https://img.shields.io/github/actions/workflow/status/DanBradbury/copilot-chat.vim/lint.yml?branch=main&amp;event=push&amp;style=flat-square&amp;logo=vim&amp;logoColor=ffffff&amp;label=vinter&amp;labelColor=FAAF3F&amp;color=347D39" alt="vinter lint status" /></a>
  <a href="https://www.vim.org/"><img src="https://img.shields.io/badge/Vim-9.0.0233%2B-019733?style=flat-square&amp;logo=vim&amp;logoColor=ffffff" alt="Requires Vim 9.0.0233 or later" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/DanBradbury/copilot-chat.vim?style=flat-square" alt="MIT license" /></a>
</p>

**copilot-chat.vim** opens GitHub Copilot Chat in a Vim split beside your code.
Ask about a selection or a group of files, jump between code blocks in the
reply, and paste a suggested fix into your buffer.

![Vim showing a Python playlist class beside a sample Copilot reply that fixes a shared default list](doc/images/chat.png)

[Installation](#installation) · [First chat](#first-chat) · [Adding context](#adding-context) · [Key mappings](#key-mappings) · [Commands](#commands) · [Configuration](#configuration) · [Troubleshooting](#troubleshooting)

## Installation

- Vim **9.0.0233+** with `+job`, `+channel`, `+timers`, `+popupwin` and `+textprop`
- `curl` on your `PATH`
- A GitHub account with Copilot access

For the shaded code panels and language labels shown above, use Vim
**9.0.1000+** with `+conceal`. For Neovim, see [CopilotChat.nvim](https://github.com/CopilotC-Nvim/CopilotChat.nvim).

### vim-plug

Add this line between `call plug#begin()` and `call plug#end()` in your
`.vimrc`, then run `:PlugInstall`.

```vim
Plug 'DanBradbury/copilot-chat.vim'
```

<details>
<summary>Native Vim packages, Vundle and Pathogen</summary>

**Native packages** — Run this in your shell.

```sh
git clone https://github.com/DanBradbury/copilot-chat.vim.git ~/.vim/pack/plugins/start/copilot-chat.vim
```

**Vundle** — Add the following line inside your Vundle block and run `:PluginInstall`.

```vim
Plugin 'DanBradbury/copilot-chat.vim'
```

**Pathogen** — With `call pathogen#infect()` in your `.vimrc`, clone the plugin
into your bundle directory.

```sh
git clone https://github.com/DanBradbury/copilot-chat.vim.git ~/.vim/bundle/copilot-chat.vim
```

</details>

Enable the chat mappings and syntax highlighting in your `.vimrc` if you
haven't already.

```vim
filetype plugin indent on
syntax on
```

## First chat

1. Restart Vim. On first launch, the plugin opens GitHub's device sign-in page.
   Enter the code shown in Vim and authorize access.
2. Return to Vim and press **Enter** to finish signing in.
3. Run `:CopilotChatOpen`. Press `i` and type a question below the **You** divider.
4. Press **Esc**, then **Enter** in Normal mode to send. Write follow-ups under
   the next **You** divider.

For a quick question, send it directly from the command line.

```vim
:CopilotChat Why does a Python function remember a default list between calls?
```

## Adding context

### Add a selection

Add this mapping to your `.vimrc`. The plugin leaves the choice of global keys to you.

```vim
xmap <leader>ca <Plug>CopilotChatAddSelection
```

Select code in Visual mode and press `<leader>ca`. Vim adds the selection to
the active chat as a fenced code block, using the source buffer's filetype.
You can edit your question and the code before pressing **Enter** to send.

![Selecting the Python constructor in Visual mode and adding it to an unsent chat prompt](doc/images/selection.gif)

### Attach files

In the chat buffer, start a new line with `#file:` and type part of a path.
Use **Ctrl-N** or **Ctrl-P** to highlight a match and **Ctrl-Y** to accept it.
Put each file on its own line.

```text
Which test should cover the shared list bug?
#file:src/playlist.py
#file:tests/test_playlist.py
```

Two shortcuts expand into editable `#file:` lines as you type in Insert mode.

| Shortcut | Files included |
| --- | --- |
| `/tab all` | Named buffers displayed in windows across all tab pages |
| `/buf all` | All listed, named buffers, including hidden ones |

Both skip chat buffers. Review the paths before sending. The plugin reads
each referenced file **from disk** and sends its contents to Copilot. Save
your changes first or use a Visual selection to share unsaved edits.

![Completing src/playlist.py with #file: and expanding /buf all to add two test files](doc/images/files.gif)

## Key mappings

These Normal mode mappings apply only in a chat buffer. Vim's default
`<leader>` is `\`.

| Keys | Action |
| --- | --- |
| `<CR>` or `<leader>cs` | Submit the prompt |
| `]]` / `[[` | Jump to the next / previous heading in a reply |
| `]c` / `[c` | Jump to the next / previous nonempty code block |
| `<leader>cy` | Yank the code block under the cursor without its fences |

To copy a fix, press `[c` from the end of the reply, then `<leader>cy`.
Switch back to your source window with `<C-w>p` and paste with `p`.
Ordinary Vim yanks preserve the original Markdown, including hidden markup.

You can also add shortcuts for opening and switching chats to your `.vimrc`.

```vim
nnoremap <leader>cc <Cmd>CopilotChatOpen<CR>
nnoremap <leader>ct <Cmd>CopilotChatToggle<CR>
nnoremap <leader>cf <Cmd>CopilotChatFocus<CR>
```

## Commands

| Command | Action |
| --- | --- |
| `:CopilotChatOpen` | Open a new chat in a right split by default |
| `:CopilotChat {question}` | Open a chat and send the question immediately |
| `:CopilotChatSubmit` | Send the prompt from the chat buffer |
| `:CopilotChatFocus` | Focus the active chat, reopening its split if needed |
| `:CopilotChatToggle` | Close the focused chat split, focus the active chat, or create one if none exists |
| `:CopilotChatSetActive [bufnr]` | Make the current or specified chat buffer active |
| `:CopilotChatReset` | Clear the active conversation |
| `:CopilotChatPretty` | Toggle styled and raw Markdown in the current chat |
| `:CopilotChatYankCode [register]` | Copy a code block in the current chat. Use `+` for the system clipboard on Vim with `+clipboard` |
| `:CopilotChatModels` | Choose a model with `j` / `k` or the arrow keys. Press **Enter** or **Space** to save |
| `:CopilotChatUsage` | Show your Copilot plan, premium request usage and reset date |
| `:CopilotChatConfig` | Open `config.json` in a split |
| `:CopilotChatSave [name]` | Save the active chat as JSON, using a timestamp if you omit the name |
| `:CopilotChatList` | List saved chats |
| `:CopilotChatLoad [name]` | Load a saved chat or list names if you omit the name |

For example, run `:CopilotChatSave playlist-bug` before quitting Vim. Next
time, run `:CopilotChatLoad playlist-bug` to continue. Use **Tab** to complete
a saved name.

## Configuration

Set global options in your `.vimrc`. For example, to keep one conversation
open below your code, use the following settings.

```vim
let g:copilot_chat_window_position = 'bottom'
let g:copilot_reuse_active_chat = 1
```

| Variable | Default | Effect |
| --- | --- | --- |
| `g:copilot_chat_window_position` | `'right'` | Open on the `'right'`, `'left'`, `'top'` or `'bottom'`. Overrides `window_position` in `config.json` |
| `g:copilot_reuse_active_chat` | `0` | Set to `1` to reuse the active chat when opening a chat |
| `g:copilot_chat_open_on_toggle` | `1` | Let toggle create a chat when none exists |
| `g:copilot_list_chat_buffer` | `0` | Set to `1` to show chat buffers in `:ls` |
| `g:copilot_chat_pretty` | `1` | Start with styled Markdown that follows your colorscheme |
| `g:copilot_chat_disable_mappings` | `0` | Set to `1` to disable the default chat mappings |
| `g:copilot_chat_create_on_add_selection` | `1` | Create a chat when you add a selection and no chat is active |
| `g:copilot_chat_jump_to_chat_on_add_selection` | `1` | Focus the chat after adding a selection |
| `g:copilot_chat_message_history_limit` | `20` | Number of recent messages sent on submission. Set to `0` for all messages |
| `g:copilot_chat_syntax_debounce_ms` | `300` | Delay in milliseconds before refreshing Markdown after edits |
| `g:copilot_chat_file_cache_timeout` | `5` | Seconds to cache file completion results |
| `g:copilot_chat_data_dir` | Usually `~/.vim/copilot-chat/` | Store tokens, `config.json` and `history/` here. Defaults to `copilot-chat/` under the first entry in `runtimepath` |

### Prompt templates

The plugin initializes `g:copilot_chat_prompts` when it loads. Define templates
after startup with a `VimEnter` autocommand in your `.vimrc`.

```vim
augroup MyCopilotPrompts
  autocmd!
  autocmd VimEnter * let g:copilot_chat_prompts.review = 'Find a bug and suggest a regression test.'
augroup END
```

Type `> review` on its own line in a chat and add code or files below it.
The plugin expands the template when you submit the prompt.

## Troubleshooting

- **GitHub didn't open.** Visit the URL shown in Vim, enter the displayed
  code and press **Enter** back in Vim after authorization.
- **“Resource not accessible by integration.”** Check [Copilot access](https://github.com/settings/copilot)
  for the GitHub account you used to sign in.
- **Enter doesn't send.** Press **Esc** first. Try `:CopilotChatSubmit` and
  check that `:filetype` shows `plugin:ON` and that mappings are enabled.
- **A file is missing from completion.** Check `:pwd`. In a Git repository,
  completion includes tracked files and untracked files that Git doesn't
  ignore. Elsewhere it searches below the working directory. New files
  may take a few seconds to appear.

## Contributing

See the [contribution guide](CONTRIBUTING.md) for local tests and linting,
or [open an issue](https://github.com/DanBradbury/copilot-chat.vim/issues) to
report a bug or request a feature.
