local wezterm = require 'wezterm'

-- PingFang only exists on macOS, use Noto Sans CJK (fonts-noto-cjk) elsewhere.
local cjk_font = wezterm.target_triple:find 'darwin' and 'PingFang SC' or 'Noto Sans CJK SC'

return {
  -- Noto Sans Symbols 2 provides symbols like U+23F5 (⏵) used by Claude Code,
  -- installed by scripts/install/noto_symbols_font.
  font = wezterm.font_with_fallback { 'JetBrains Mono', cjk_font, 'Noto Sans Symbols 2' },
  font_size = 14,
  color_scheme = 'Builtin Solarized Dark',
}
