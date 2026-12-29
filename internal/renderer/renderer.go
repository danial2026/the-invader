package renderer

import (
	"bytes"
	"encoding/base64"
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"math"
	"os"
	"sync"

	"invaders/internal/logger"

	"github.com/disintegration/gift"
	termbox "github.com/nsf/termbox-go"
)

// HUDCard holds a concise enemy identity and story entry for responsive ANSI rendering.
type HUDCard struct {
	Name        string
	Personality string
	Bio         string
	StoryTitle  string
	StoryPerson string
	StoryText   string
	Alive       bool
	Ammo        int
}

// HUDState holds structured gameplay status for responsive ANSI layout rendering.
type HUDState struct {
	GameWidth int
	Score     int
	Shields   int
	Mode      string
	Ammo      int
	Page      int
	TotalPage int
	Cards     []HUDCard
}

type textCmd struct {
	X     int
	Y     int
	Text  string
	Color color.RGBA
	Scale float64
}

// Renderer handles frame composition and output across iTerm2, Sixel, ANSI, and Headless modes.
type Renderer struct {
	SpriteSheet image.Image
	Background  image.Image
	bgRGBA      *image.RGBA
	buffer      *image.RGBA
	gfxBuffer   *image.RGBA
	width       int
	height      int
	termType    TerminalType

	texts   []textCmd
	hud     *HUDState
	pngBuf  bytes.Buffer
	pngEnc  png.Encoder
	termbox bool

	closeOnce sync.Once
	lastW     int
	lastH     int
}

// New initializes a renderer using automatic terminal capability detection.
func New(width, height int) (*Renderer, error) {
	return NewWithMode(width, height, DetectTerminal())
}

// NewWithMode initializes a renderer with an explicit TerminalType.
func NewWithMode(width, height int, termType TerminalType) (*Renderer, error) {
	if width <= 0 {
		width = 1100
	}
	if height <= 0 {
		height = 600
	}
	if termType == TerminalUnknown {
		termType = DetectTerminal()
	}

	logger.Info("INIT: Renderer - Starting initialization")
	logger.Info("INIT: Terminal - Detected type: %s", termType.String())

	termboxReady := false
	if termType != TerminalHeadless {
		logger.Info("INIT: Termbox - Initializing...")
		if err := termbox.Init(); err != nil {
			return nil, fmt.Errorf("failed to init termbox: %w", err)
		}
		termboxReady = true
		termbox.HideCursor()
		if termType == TerminalANSI {
			termbox.SetOutputMode(termbox.Output256)
		}
		logger.Info("INIT: Termbox - Initialized successfully")
	}

	logger.Info("LOAD: Sprite sheet - Reading imgs/sprites.png")
	sprites, err := loadImage("imgs/sprites.png")
	if err != nil {
		logger.Warn("LOAD: Sprite sheet failed (%v), generating fallback sprite sheet", err)
		sprites = generateFallbackSprites()
	} else {
		logger.Info("LOAD: Sprite sheet - Loaded successfully")
	}

	logger.Info("LOAD: Background - Reading imgs/bg.png")
	bg, err := loadImage("imgs/bg.png")
	if err != nil {
		logger.Warn("LOAD: Background failed (%v), generating fallback Matrix background", err)
		bg = generateFallbackBackground(width, height)
	} else {
		logger.Info("LOAD: Background - Loaded successfully")
	}

	logger.Info("INIT: Renderer - Resizing background to %dx%d", width, height)
	g := gift.New(gift.Resize(width, height, gift.LanczosResampling))
	dst := image.NewRGBA(g.Bounds(bg.Bounds()))
	g.Draw(dst, bg)
	bgRGBA := toRGBAImage(dst)

	logger.Info("INIT: Renderer - Complete (Width: %d, Height: %d)", width, height)
	return &Renderer{
		SpriteSheet: sprites,
		Background:  bgRGBA,
		bgRGBA:      bgRGBA,
		buffer:      image.NewRGBA(image.Rect(0, 0, width, height)),
		gfxBuffer:   image.NewRGBA(image.Rect(0, 0, width, height)),
		width:       width,
		height:      height,
		termType:    termType,
		pngEnc:      png.Encoder{CompressionLevel: png.BestSpeed},
		termbox:     termboxReady,
	}, nil
}

// NewHeadless creates an offscreen renderer without initializing termbox or loading disk assets if missing.
func NewHeadless(width, height int) (*Renderer, error) {
	return NewWithMode(width, height, TerminalHeadless)
}

func loadImage(path string) (image.Image, error) {
	file, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer file.Close()

	img, _, err := image.Decode(file)
	if err != nil {
		return nil, err
	}
	return img, nil
}

func toRGBAImage(src image.Image) *image.RGBA {
	if rgba, ok := src.(*image.RGBA); ok && rgba.Bounds().Min == (image.Point{}) {
		return rgba
	}
	b := src.Bounds()
	dst := image.NewRGBA(image.Rect(0, 0, b.Dx(), b.Dy()))
	draw.Draw(dst, dst.Bounds(), src, b.Min, draw.Src)
	return dst
}

func generateFallbackBackground(width, height int) image.Image {
	img := image.NewRGBA(image.Rect(0, 0, width, height))
	for y := 0; y < height; y++ {
		for x := 0; x < width; x++ {
			img.SetRGBA(x, y, color.RGBA{0, 6, 2, 255})
		}
	}
	// Deterministic starfield pattern.
	var seed uint32 = 0x5f3759df
	for i := 0; i < (width*height)/900; i++ {
		seed = seed*1664525 + 1013904223
		sx := int(seed % uint32(width))
		seed = seed*1664525 + 1013904223
		sy := int(seed % uint32(height))
		brightness := uint8(90 + (seed>>24)%165)
		img.SetRGBA(sx, sy, color.RGBA{brightness / 5, brightness, brightness / 3, 255})
	}
	return img
}

func generateFallbackSprites() image.Image {
	img := image.NewRGBA(image.Rect(0, 0, 40, 80))
	fill := func(x0, y0, w, h int, c color.RGBA) {
		for y := y0; y < y0+h; y++ {
			for x := x0; x < x0+w; x++ {
				img.SetRGBA(x, y, c)
			}
		}
	}
	// Alien 1 (red)
	fill(2, 2, 16, 10, color.RGBA{230, 40, 40, 255})
	fill(22, 2, 16, 10, color.RGBA{255, 70, 70, 255})
	// Alien 2 (white)
	fill(2, 16, 16, 10, color.RGBA{235, 235, 235, 255})
	fill(22, 16, 16, 10, color.RGBA{200, 220, 255, 255})
	// Alien 3 (yellow)
	fill(2, 29, 16, 10, color.RGBA{240, 230, 40, 255})
	fill(22, 29, 16, 10, color.RGBA{255, 200, 40, 255})
	// Cannon explode + Cannon
	fill(2, 48, 12, 8, color.RGBA{255, 160, 40, 255})
	fill(20, 50, 18, 8, color.RGBA{240, 240, 240, 255})
	fill(27, 47, 4, 4, color.RGBA{240, 240, 240, 255})
	// Alien explode + Beam + Bomb
	fill(2, 60, 12, 8, color.RGBA{255, 120, 40, 255})
	fill(20, 60, 2, 5, color.RGBA{100, 255, 100, 255})
	fill(2, 70, 4, 8, color.RGBA{255, 255, 255, 255})
	return img
}

// TerminalType returns the active rendering backend.
func (r *Renderer) TerminalType() TerminalType {
	return r.termType
}

// SetHUD provides structured HUD state for responsive ANSI terminal rendering.
func (r *Renderer) SetHUD(hud *HUDState) {
	r.hud = hud
}

// NewFrame clears the working frame buffers with the Matrix background.
func (r *Renderer) NewFrame() {
	if r.bgRGBA != nil && len(r.buffer.Pix) == len(r.bgRGBA.Pix) {
		copy(r.buffer.Pix, r.bgRGBA.Pix)
		if r.termType == TerminalANSI {
			copy(r.gfxBuffer.Pix, r.bgRGBA.Pix)
		}
	} else {
		draw.Draw(r.buffer, r.buffer.Bounds(), r.Background, r.Background.Bounds().Min, draw.Src)
		if r.termType == TerminalANSI {
			draw.Draw(r.gfxBuffer, r.gfxBuffer.Bounds(), r.Background, r.Background.Bounds().Min, draw.Src)
		}
	}
	r.texts = r.texts[:0]
	r.hud = nil
}

// DrawSprite composites a filtered sprite onto the frame buffers at (x, y).
func (r *Renderer) DrawSprite(filter *gift.GIFT, x, y int) {
	if filter == nil {
		return
	}
	pt := image.Pt(x, y)
	filter.DrawAt(r.buffer, r.SpriteSheet, pt, gift.OverOperator)
	if r.termType == TerminalANSI {
		filter.DrawAt(r.gfxBuffer, r.SpriteSheet, pt, gift.OverOperator)
	}
}

// Present outputs the composed frame to the detected terminal backend.
func (r *Renderer) Present() {
	switch r.termType {
	case TerminalITerm2:
		r.presentITerm2()
	case TerminalSixel:
		r.presentSixel()
	case TerminalANSI:
		r.presentANSI()
	case TerminalHeadless:
		// Offscreen buffer stays in r.buffer for inspection/tests.
	default:
		r.presentANSI()
	}
}

// HandleResize forces a full synchronization on terminal resize.
func (r *Renderer) HandleResize() {
	if !r.termbox {
		return
	}
	if r.termType == TerminalANSI {
		_ = termbox.Sync()
	} else {
		_, _ = os.Stdout.WriteString("\x1b[2J\x1b[H")
	}
}

func (r *Renderer) presentITerm2() {
	r.pngBuf.Reset()
	if err := r.pngEnc.Encode(&r.pngBuf, r.buffer); err != nil {
		return
	}
	encoded := base64.StdEncoding.EncodeToString(r.pngBuf.Bytes())

	// Use terminal dimensions if available so the image scales inside smaller windows without scrolling.
	sizeDirective := ""
	if r.termbox {
		if tw, th := termbox.Size(); tw > 0 && th > 0 {
			sizeDirective = fmt.Sprintf(";width=%d;height=%d;preserveAspectRatio=1", tw, th)
		}
	}
	_, _ = fmt.Fprintf(os.Stdout, "\x1b[H\x1b]1337;File=inline=1%s:%s\a", sizeDirective, encoded)
}

// Buffer returns the offscreen RGBA frame buffer.
func (r *Renderer) Buffer() *image.RGBA {
	return r.buffer
}

// ApplyMatrixEffect tints the loaded background into a Matrix-green palette.
func (r *Renderer) ApplyMatrixEffect() {
	logger.Info("INIT: Renderer - Applying Matrix effect to background")
	greenFilter := gift.New(
		gift.ColorFunc(func(r0, g0, b0, a0 float32) (red, green, blue, alpha float32) {
			gray := 0.299*r0 + 0.587*g0 + 0.114*b0
			return gray * 0.2, float32(math.Min(1.0, float64(gray)*1.05)), gray * 0.3, a0
		}),
	)

	dst := image.NewRGBA(r.Background.Bounds())
	greenFilter.Draw(dst, r.Background)
	r.Background = dst
	r.bgRGBA = toRGBAImage(dst)
	logger.Info("INIT: Renderer - Matrix effect applied")
}

// DrawText draws 1x bitmap text onto the frame buffer and records it for ANSI overlay.
func (r *Renderer) DrawText(x, y int, text string, col color.Color) {
	r.DrawTextScaled(x, y, text, col, 1)
}

// DrawTextScaled draws scaled bitmap text onto the frame buffer and records it for ANSI overlay.
func (r *Renderer) DrawTextScaled(x, y int, text string, col color.Color, scale float64) {
	DrawTextScaled(r.buffer, x, y, text, col, scale)
	if r.termType == TerminalANSI && text != "" {
		r.texts = append(r.texts, textCmd{
			X:     x,
			Y:     y,
			Text:  text,
			Color: toNRGBA(col),
			Scale: scale,
		})
	}
}

// DrawRect draws an alpha-blended rectangle onto the frame buffers.
func (r *Renderer) DrawRect(x, y, w, h int, col color.Color) {
	if w <= 0 || h <= 0 {
		return
	}
	src := toNRGBA(col)
	drawRectRGBA(r.buffer, x, y, w, h, src)
	if r.termType == TerminalANSI {
		drawRectRGBA(r.gfxBuffer, x, y, w, h, src)
	}
}

func drawRectRGBA(dst *image.RGBA, x, y, w, h int, src color.RGBA) {
	bounds := dst.Bounds()
	x0 := maxInt(bounds.Min.X, x)
	y0 := maxInt(bounds.Min.Y, y)
	x1 := minInt(bounds.Max.X, x+w)
	y1 := minInt(bounds.Max.Y, y+h)
	for py := y0; py < y1; py++ {
		for px := x0; px < x1; px++ {
			blendRGBA(dst, bounds, px, py, src)
		}
	}
}

func minInt(a, b int) int {
	if a < b {
		return a
	}
	return b
}

func maxInt(a, b int) int {
	if a > b {
		return a
	}
	return b
}

// Close restores terminal state cleanly and is safe to call multiple times.
func (r *Renderer) Close() {
	r.closeOnce.Do(func() {
		logger.Info("Renderer closing")
		if r.termbox {
			if r.termType == TerminalITerm2 || r.termType == TerminalSixel {
				_, _ = os.Stdout.WriteString("\x1b[0m\x1b[2J\x1b[H")
			}
			termbox.Close()
		}
	})
}
