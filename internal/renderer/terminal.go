package renderer

import (
	"os"
	"strings"
)

// TerminalType identifies the active terminal rendering backend.
type TerminalType int

const (
	TerminalUnknown TerminalType = iota
	TerminalITerm2
	TerminalSixel
	TerminalANSI
	TerminalHeadless
)

func (t TerminalType) String() string {
	switch t {
	case TerminalITerm2:
		return "iTerm2"
	case TerminalSixel:
		return "Sixel"
	case TerminalANSI:
		return "ANSI"
	case TerminalHeadless:
		return "Headless"
	default:
		return "Unknown"
	}
}

// ParseTerminalType parses a renderer name ("auto", "ansi", "sixel", "iterm2", "headless").
func ParseTerminalType(name string) (TerminalType, bool) {
	switch strings.ToLower(strings.TrimSpace(name)) {
	case "", "auto":
		return TerminalUnknown, false
	case "iterm", "iterm2":
		return TerminalITerm2, true
	case "sixel":
		return TerminalSixel, true
	case "ansi", "termbox", "fallback":
		return TerminalANSI, true
	case "headless", "none":
		return TerminalHeadless, true
	default:
		return TerminalUnknown, false
	}
}

// DetectTerminal selects the best supported terminal backend.
// Standard xterm/xterm-256color terminals fall back safely to ANSI unless Sixel
// support is reliably indicated by the terminal emulator or INVADER_RENDERER.
func DetectTerminal() TerminalType {
	if t, ok := ParseTerminalType(os.Getenv("INVADER_RENDERER")); ok {
		return t
	}

	term := strings.ToLower(os.Getenv("TERM"))
	termProgram := os.Getenv("TERM_PROGRAM")
	inMux := os.Getenv("TMUX") != "" || strings.HasPrefix(term, "screen") || strings.HasPrefix(term, "tmux")

	if !inMux && termProgram == "iTerm.app" {
		return TerminalITerm2
	}

	if !inMux && termProgram == "WezTerm" {
		return TerminalSixel
	}

	if term == "mlterm" || term == "foot" || term == "foot-extra" || term == "yaft-256color" || term == "xterm-sixel" {
		return TerminalSixel
	}

	return TerminalANSI
}
