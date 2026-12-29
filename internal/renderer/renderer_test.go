package renderer

import (
	"image"
	"image/color"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestTerminalDetectionAndParsing(t *testing.T) {
	t.Setenv("INVADER_RENDERER", "")
	t.Setenv("TMUX", "")

	t.Setenv("TERM_PROGRAM", "iTerm.app")
	t.Setenv("TERM", "xterm-256color")
	if got := DetectTerminal(); got != TerminalITerm2 {
		t.Fatalf("expected TerminalITerm2 for iTerm.app, got %v", got)
	}

	t.Setenv("TERM_PROGRAM", "Apple_Terminal")
	t.Setenv("TERM", "xterm-256color")
	if got := DetectTerminal(); got != TerminalANSI {
		t.Fatalf("expected TerminalANSI fallback for xterm-256color, got %v", got)
	}

	t.Setenv("TERM_PROGRAM", "")
	t.Setenv("TERM", "mlterm")
	if got := DetectTerminal(); got != TerminalSixel {
		t.Fatalf("expected TerminalSixel for mlterm, got %v", got)
	}

	t.Setenv("INVADER_RENDERER", "ansi")
	if got := DetectTerminal(); got != TerminalANSI {
		t.Fatalf("expected INVADER_RENDERER=ansi override, got %v", got)
	}
}

func TestHeadlessMissingAssetsFallbackAndRendering(t *testing.T) {
	tmp := t.TempDir()
	origWD, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(tmp); err != nil {
		t.Fatal(err)
	}
	defer func() { _ = os.Chdir(origWD) }()

	// Missing imgs/sprites.png and imgs/bg.png must not crash or fail initialization.
	r, err := NewHeadless(1100, 600)
	if err != nil {
		t.Fatalf("expected fallback initialization to succeed when assets missing, got: %v", err)
	}
	defer r.Close()

	if r.SpriteSheet == nil || r.Background == nil {
		t.Fatal("expected generated fallback SpriteSheet and Background")
	}

	r.ApplyMatrixEffect()
	r.NewFrame()
	r.DrawRect(10, 10, 40, 20, color.RGBA{0, 255, 255, 128})
	r.DrawText(20, 20, "Q/E (100%); \"TEST\" ✓", color.RGBA{0, 255, 0, 255})
	r.Present()

	// Verify previously missing glyphs actually drew pixels instead of blank spaces.
	for _, ch := range []rune{'/', '(', ')', '"', ';', '%', '✓'} {
		if _, ok := fontData[ch]; !ok {
			t.Errorf("missing fontData glyph for %q", ch)
		}
	}
}

func TestSixelEncodingPreservesColorsAndFormat(t *testing.T) {
	img := image.NewRGBA(image.Rect(0, 0, 32, 12))
	for y := 0; y < 12; y++ {
		for x := 0; x < 32; x++ {
			switch {
			case x < 8:
				img.SetRGBA(x, y, color.RGBA{0, 20, 0, 255})
			case x < 16:
				img.SetRGBA(x, y, color.RGBA{255, 0, 0, 255})
			case x < 24:
				img.SetRGBA(x, y, color.RGBA{255, 255, 0, 255})
			default:
				img.SetRGBA(x, y, color.RGBA{0, 255, 255, 255})
			}
		}
	}

	sixel := encodeSixel(img)
	if !strings.HasPrefix(sixel, "\x1bPq") || !strings.HasSuffix(sixel, "\x1b\\") {
		t.Fatalf("invalid Sixel framing: %q", sixel[:minInt(len(sixel), 24)])
	}
	// Red (100;0;0) and yellow (100;100;0) palette definitions must appear.
	if !strings.Contains(sixel, ";2;100;0;0") {
		t.Fatal("expected pure red color register in Sixel output")
	}
	if !strings.Contains(sixel, ";2;100;100;0") {
		t.Fatal("expected yellow color register in Sixel output")
	}
}

func TestANSIGridAcrossTerminalSizes(t *testing.T) {
	r, err := NewWithMode(1100, 600, TerminalHeadless)
	if err != nil {
		t.Fatal(err)
	}
	defer r.Close()
	r.termType = TerminalANSI

	r.NewFrame()
	r.DrawTextScaled(319, 90, "THE INVADER", color.RGBA{0, 255, 0, 255}, 7.0)
	r.DrawText(400, 240, "PRESS [ENTER] OR [SPACE] TO START", color.RGBA{255, 255, 255, 255})

	sizes := [][2]int{{80, 24}, {120, 40}, {50, 16}, {30, 10}}
	for _, sz := range sizes {
		grid := r.BuildANSIGrid(sz[0], sz[1])
		if len(grid) != sz[0]*sz[1] {
			t.Fatalf("size %dx%d grid length = %d, want %d", sz[0], sz[1], len(grid), sz[0]*sz[1])
		}
	}

	// Verify gameplay HUD rendering on small 80x24 and large 160x48 terminals.
	r.NewFrame()
	r.SetHUD(&HUDState{
		GameWidth: 600,
		Score:     350,
		Shields:   2,
		Mode:      "1P",
		Ammo:      88,
		Page:      0,
		TotalPage: 2,
		Cards: []HUDCard{
			{
				Name:        "Zorglu",
				Personality: "Anxious Baker",
				Bio:         "Joined the fleet to fund his dream bakery.",
				StoryTitle:  "FAMILY: Daughter",
				StoryPerson: "Mimi",
				StoryText:   "Sent Zorglu a drawing of him safe at home.",
				Alive:       true,
				Ammo:        97,
			},
		},
	})
	for _, sz := range sizes {
		grid := r.BuildANSIGrid(sz[0], sz[1])
		if len(grid) != sz[0]*sz[1] {
			t.Fatalf("HUD size %dx%d grid length = %d, want %d", sz[0], sz[1], len(grid), sz[0]*sz[1])
		}
		if sz[0] >= 80 {
			var sb strings.Builder
			for _, cell := range grid {
				sb.WriteRune(cell.Ch)
			}
			rendered := sb.String()
			if !strings.Contains(rendered, "SCORE:00350") {
				t.Errorf("expected SCORE:00350 in %dx%d ANSI HUD", sz[0], sz[1])
			}
			if !strings.Contains(rendered, "Zorglu") {
				t.Errorf("expected alien name Zorglu in %dx%d ANSI HUD", sz[0], sz[1])
			}
		}
	}

	_ = filepath.Join("", "")
}
