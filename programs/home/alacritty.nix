_:

{
  programs.alacritty = {
    enable = true;
    settings = builtins.fromTOML ''
      [colors.bright]
      black = "0x4d4d4d"
      blue = "0xcaa9fa"
      cyan = "0x9aedfe"
      green = "0x5af78e"
      magenta = "0xff92d0"
      red = "0xff6e67"
      white = "0xe6e6e6"
      yellow = "0xf4f99d"

      [colors.dim]
      black = "0x14151b"
      blue = "0x4d5b86"
      cyan = "0x59dffc"
      green = "0x1ef956"
      magenta = "0xff46b0"
      red = "0xff2222"
      white = "0xe6e6d1"
      yellow = "0xebf85b"

      [colors.normal]
      black = "0x000000"
      blue = "0xbd93f9"
      cyan = "0x8be9fd"
      green = "0x50fa7b"
      magenta = "0xff79c6"
      red = "0xff5555"
      white = "0xbfbfbf"
      yellow = "0xf1fa8c"

      [colors.primary]
      background = "0x000000"
      foreground = "0x009900"

      [cursor]
      unfocused_hollow = true

      [cursor.style]
      blinking = "Always"

      [font]
      size = 9

      [font.normal]
      family = "FiraCode Nerd Font Mono"
      style = "Regular"

      [[keyboard.bindings]]
      action = "Paste"
      key = "V"
      mods = "Control|Shift"

      [[keyboard.bindings]]
      action = "Paste"
      key = "V"
      mods = "Control"

      [[keyboard.bindings]]
      action = "Copy"
      key = "C"
      mods = "Control|Shift"

      # Forward Ctrl+Shift+O distinctly from Ctrl+O to fullscreen TUIs.
      [[keyboard.bindings]]
      chars = "\u001B[111;6u"
      key = "O"
      mode = "Alt|~Vi|~Search"
      mods = "Control|Shift"

      [[keyboard.bindings]]
      action = "Quit"
      key = "Q"
      mods = "Command"

      [[keyboard.bindings]]
      action = "SpawnNewInstance"
      key = "P"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001BOH"
      key = "Home"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[H"
      key = "Home"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      chars = "\u001BOF"
      key = "End"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[F"
      key = "End"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      action = "IncreaseFontSize"
      key = "M"
      mods = "Alt|Control"

      [[keyboard.bindings]]
      action = "DecreaseFontSize"
      key = "N"
      mods = "Alt|Control"

      [[keyboard.bindings]]
      action = "ResetFontSize"
      key = "B"
      mods = "Alt|Control"

      [[keyboard.bindings]]
      chars = "\u001B[5;2~"
      key = "PageUp"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[5;5~"
      key = "PageUp"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[5~"
      key = "PageUp"

      [[keyboard.bindings]]
      action = "ScrollPageUp"
      key = "U"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[6;2~"
      key = "PageDown"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[6;5~"
      key = "PageDown"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[6~"
      key = "PageDown"

      [[keyboard.bindings]]
      action = "ScrollPageDown"
      key = "D"
      mods = "Alt"

      # [[keyboard.bindings]]
      # action = "ScrollToTop"
      # key = "G"
      # mods = "Alt"

      # [[keyboard.bindings]]
      # action = "ScrollToBottom"
      # key = "G"
      # mods = "Alt|Control"

      [[keyboard.bindings]]
      chars = "\u001B[1;2D"
      key = "Left"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[1;5D"
      key = "Left"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[1;3D"
      key = "Left"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[D"
      key = "Left"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      chars = "\u001BOD"
      key = "Left"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[1;2C"
      key = "Right"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[1;5C"
      key = "Right"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[1;3C"
      key = "Right"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[C"
      key = "Right"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      chars = "\u001BOC"
      key = "Right"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[1;2A"
      key = "Up"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[1;5A"
      key = "Up"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[1;3A"
      key = "Up"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[A"
      key = "Up"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      chars = "\u001BOA"
      key = "Up"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[1;2B"
      key = "Down"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001B[1;5B"
      key = "Down"
      mods = "Control"

      [[keyboard.bindings]]
      chars = "\u001B[1;3B"
      key = "Down"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[B"
      key = "Down"
      mode = "~AppCursor"

      [[keyboard.bindings]]
      chars = "\u001BOB"
      key = "Down"
      mode = "AppCursor"

      [[keyboard.bindings]]
      chars = "\u001B[Z"
      key = "Tab"
      mods = "Shift"

      [[keyboard.bindings]]
      chars = "\u001BOP"
      key = "F1"

      [[keyboard.bindings]]
      chars = "\u001BOQ"
      key = "F2"

      [[keyboard.bindings]]
      chars = "\u001BOR"
      key = "F3"

      [[keyboard.bindings]]
      chars = "\u001BOS"
      key = "F4"

      [[keyboard.bindings]]
      chars = "\u001B[15~"
      key = "F5"

      [[keyboard.bindings]]
      chars = "\u001B[17~"
      key = "F6"

      [[keyboard.bindings]]
      chars = "\u001B[18~"
      key = "F7"

      [[keyboard.bindings]]
      chars = "\u001B[19~"
      key = "F8"

      [[keyboard.bindings]]
      chars = "\u001B[20~"
      key = "F9"

      [[keyboard.bindings]]
      chars = "\u001B[21~"
      key = "F10"

      [[keyboard.bindings]]
      chars = "\u001B[23~"
      key = "F11"

      [[keyboard.bindings]]
      chars = "\u001B[24~"
      key = "F12"

      [[keyboard.bindings]]
      chars = "\u007F"
      key = "Back"

      [[keyboard.bindings]]
      chars = "\u001B\u007F"
      key = "Back"
      mods = "Alt"

      [[keyboard.bindings]]
      chars = "\u001B[2~"
      key = "Insert"

      [[keyboard.bindings]]
      chars = "\u001B[3~"
      key = "Delete"

      [scrolling]
      history = 100000
      multiplier = 1

      [selection]
      save_to_clipboard = true

      [window]
      dynamic_padding = true
      startup_mode = "Windowed"

      [window.dimensions]
      columns = 100
      lines = 37

      [window.padding]
      x = 10
      y = 10

      [terminal]
      # 
      # [terminal.shell]
      # program = "fish"
      # args = ["-l"]

      [[keyboard.bindings]]
      key = "Return"
      mods = "Shift"
      chars = "\u001B\r"
    '';
  };
}
