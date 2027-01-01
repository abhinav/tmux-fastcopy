# `@fastcopy-key`

Press the tmux prefix followed by this key to invoke tmux-fastcopy.

**Default**:

    set-option -g @fastcopy-key f

To invoke tmux-fastcopy without the prefix, set `@fastcopy-no-prefix` to `on`
before loading the plugin. Choose a key combination you don't need in your
applications, since tmux will intercept it even while you're typing.

    set-option -g @fastcopy-key C-M-f
    set-option -g @fastcopy-no-prefix on
