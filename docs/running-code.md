# Running code

What `r` does on a block, and how to add a language. Back to the [README](../README.md).

`r` runs the block under the cursor, in the deck's folder, with a 30 second limit
(the `timeout` option, in seconds):

| Block language | Program |
|---|---|
| `lua` | none: runs inside Neovim, `print` is the output |
| `bash`, `sh`, `zsh` | that shell |
| `python` | `python3` |
| `javascript`, `js` | `node` |
| `ruby` | `ruby` |
| `clojure` | [babashka](https://babashka.org) (`bb`) |

The limit covers `lua` too, though Neovim waits while it runs. A call that blocks, such as
`vim.fn.system`, is only ended once it returns. Lua is interpreted to make this possible, so do not
time LuaJIT on a slide.

The limit also covers what a block leaves in the background: `server &` is stopped with it, and the
block shows as running until then. To start something that outlives the block, send its output away:
`server >/dev/null 2>&1 &`.

While a program runs, the last 10 lines it printed show as they come, and all of them once it ends.
Some programs hold back what they print when it does not go to a terminal: Ruby needs
`$stdout.sync = true`. Lua and function runners show their output at the end.

Add or replace a language with `runners`. A list is a command that gets the code as its last
argument; a function gets the code and `{ dir, lang, timeout }` (`timeout` in milliseconds) and
returns `{ code, stdout, stderr }`, and the editor waits for it:

```lua
runners = {
  python = { "uv", "run", "python", "-c" },
  elixir = { "elixir", "-e" },
  go = function(code, ctx)
    local file = vim.fn.tempname() .. ".go"
    vim.fn.writefile(vim.split(code, "\n"), file)
    local opts = { cwd = ctx.dir, text = true, timeout = ctx.timeout }
    return vim.system({ "go", "run", file }, opts):wait()
  end,
  bash = false, -- no running bash blocks
}
```

Output that another plugin draws under a block, such as
[sniprun](https://github.com/michaelb/sniprun)'s virtual lines, shows in the panel too.
