package renderer

import (
	"fmt"
	"image"
	"strings"
	"unicode/utf8"

	termbox "github.com/nsf/termbox-go"
)

type ansiCell struct {
	Ch rune
	Fg termbox.Attribute
	Bg termbox.Attribute
}

func (r *Renderer) presentANSI() {
	if !r.termbox {
		return
	}
	termW, termH := termbox.Size()
	if termW <= 0 || termH <= 0 {
		return
	}

	if termW != r.lastW || termH != r.lastH {
		r.lastW, r.lastH = termW, termH
		_ = termbox.Clear(termbox.ColorDefault, termbox.ColorDefault)
	}

	cells := r.BuildANSIGrid(termW, termH)
	for y := 0; y < termH; y++ {
		rowBase := y * termW
		for x := 0; x < termW; x++ {
			c := cells[rowBase+x]
			termbox.SetCell(x, y, c.Ch, c.Fg, c.Bg)
		}
	}
	_ = termbox.Flush()
}

// BuildANSIGrid renders the current frame into a terminal character grid of size termW x termH.
// Exposed for deterministic multi-resolution rendering tests without requiring a TTY.
func (r *Renderer) BuildANSIGrid(termW, termH int) []ansiCell {
	if termW <= 0 || termH <= 0 {
		return nil
	}

	grid := make([]ansiCell, termW*termH)
	src := r.gfxBuffer
	if src == nil {
		src = r.buffer
	}
	bounds := src.Bounds()
	srcW := bounds.Dx()
	srcH := bounds.Dy()

	if r.hud != nil && termW >= 52 {
		r.renderGameplayANSI(grid, termW, termH, src, srcW, srcH)
		return grid
	}

	// Full-screen half-block sampling for menus, loading, pause, and game-over screens.
	r.sampleHalfBlocks(grid, termW, termH, 0, termW, src, 0, srcW, 0, srcH)
	r.overlayRecordedTexts(grid, termW, termH, srcW, srcH)
	return grid
}

func (r *Renderer) renderGameplayANSI(grid []ansiCell, termW, termH int, src *image.RGBA, srcW, srcH int) {
	hud := r.hud
	gameW := hud.GameWidth
	if gameW <= 0 || gameW >= srcW {
		gameW = srcW * 6 / 11
	}

	playCols := termW * gameW / srcW
	if playCols < 20 {
		playCols = 20
	}
	if termW-playCols < 26 {
		playCols = termW - 26
	}
	if playCols < 12 {
		playCols = termW
	}

	r.sampleHalfBlocks(grid, termW, termH, 0, playCols, src, 0, gameW, 0, srcH)

	// Render crisp enemy tags in larger terminals where space permits without cluttering.
	if playCols >= 48 && termH >= 28 {
		for _, t := range r.texts {
			if t.X >= gameW {
				continue
			}
			col := clampInt(t.X*playCols/gameW, 0, playCols-1)
			row := clampInt(t.Y*termH/srcH, 0, termH-1)
			fg := colorAttr256(t.Color.R, t.Color.G, t.Color.B)
			writeGridText(grid, termW, termH, col, row, playCols, t.Text, fg, termbox.ColorDefault, true)
		}
	}

	if playCols >= termW {
		return
	}

	// Draw right-side Matrix HUD panel cleanly at native terminal resolution.
	panelBg := colorAttr256(0, 22, 0)
	borderFg := colorAttr256(0, 255, 0)
	whiteFg := colorAttr256(245, 245, 245)
	cyanFg := colorAttr256(0, 255, 255)
	greenFg := colorAttr256(0, 255, 0)
	yellowFg := colorAttr256(255, 255, 0)
	redFg := colorAttr256(255, 60, 60)
	dimFg := colorAttr256(130, 140, 130)
	magentaFg := colorAttr256(255, 110, 255)

	for y := 0; y < termH; y++ {
		setGridCell(grid, termW, termH, playCols, y, '│', borderFg, panelBg)
		for x := playCols + 1; x < termW; x++ {
			setGridCell(grid, termW, termH, x, y, ' ', whiteFg, panelBg)
		}
	}

	panelX := playCols + 2
	panelMax := termW - 1
	panelWidth := panelMax - panelX + 1
	if panelWidth < 10 {
		return
	}

	// Header stats
	scoreText := fmt.Sprintf("SCORE:%05d", hud.Score)
	writeGridText(grid, termW, termH, panelX, 0, panelMax, scoreText, whiteFg, panelBg, false)

	shieldColor := cyanFg
	switch hud.Shields {
	case 2:
		shieldColor = yellowFg
	case 1:
		shieldColor = redFg
	case 0:
		shieldColor = dimFg
	}
	shieldBars := strings.Repeat("#", maxInt(0, hud.Shields)) + strings.Repeat("-", maxInt(0, 3-hud.Shields))
	shieldLabel := fmt.Sprintf("SHLD:[%s]", shieldBars)
	if panelWidth >= len(scoreText)+len(shieldLabel)+2 {
		writeGridText(grid, termW, termH, panelX+len(scoreText)+2, 0, panelMax, shieldLabel, shieldColor, panelBg, false)
	} else {
		writeGridText(grid, termW, termH, panelX, 1, panelMax, shieldLabel, shieldColor, panelBg, false)
	}

	modeRow := 1
	if panelWidth < len(scoreText)+len(shieldLabel)+2 {
		modeRow = 2
	}
	header := fmt.Sprintf("MODE:%-4s AMMO:%03d", hud.Mode, hud.Ammo)
	if hud.TotalPage > 1 {
		header += fmt.Sprintf(" P%d/%d", hud.Page+1, hud.TotalPage)
	}
	writeGridText(grid, termW, termH, panelX, modeRow, panelMax, header, cyanFg, panelBg, false)

	divRow := modeRow + 1
	for x := panelX - 1; x <= panelMax; x++ {
		setGridCell(grid, termW, termH, x, divRow, '─', greenFg, panelBg)
	}

	curRow := divRow + 1
	writeGridText(grid, termW, termH, panelX, curRow, panelMax, "TARGET INTEL & STORIES:", greenFg, panelBg, false)
	curRow++

	for _, card := range hud.Cards {
		if curRow >= termH-1 {
			break
		}
		nameFg := yellowFg
		traitFg := colorAttr256(190, 220, 190)
		storyFg := whiteFg
		if !card.Alive {
			nameFg = dimFg
			traitFg = dimFg
			storyFg = dimFg
		}

		statusTag := fmt.Sprintf("[%d]", card.Ammo)
		if !card.Alive {
			statusTag = "[MIA]"
		}
		head := fmt.Sprintf("%s (%s) %s", card.Name, card.Personality, statusTag)
		writeGridText(grid, termW, termH, panelX, curRow, panelMax, head, nameFg, panelBg, false)
		curRow++
		if curRow >= termH {
			break
		}

		if card.StoryText != "" {
			titleFg := greenFg
			if strings.HasPrefix(card.StoryTitle, "FAMILY") {
				titleFg = magentaFg
			} else if strings.HasPrefix(card.StoryTitle, "FRIEND") {
				titleFg = cyanFg
			}
			if !card.Alive {
				titleFg = dimFg
			}
			label := fmt.Sprintf("%s - %s:", card.StoryTitle, card.StoryPerson)
			writeGridText(grid, termW, termH, panelX, curRow, panelMax, label, titleFg, panelBg, false)
			curRow++
			if curRow >= termH {
				break
			}
			lines := wrapText(card.StoryText, panelWidth, 2)
			for _, ln := range lines {
				if curRow >= termH {
					break
				}
				writeGridText(grid, termW, termH, panelX, curRow, panelMax, ln, storyFg, panelBg, false)
				curRow++
			}
		} else {
			lines := wrapText(card.Bio, panelWidth, 2)
			for _, ln := range lines {
				if curRow >= termH {
					break
				}
				writeGridText(grid, termW, termH, panelX, curRow, panelMax, ln, traitFg, panelBg, false)
				curRow++
			}
		}
		curRow++
	}

	// Render any modal overlays (such as Confirm Quit) centered across the terminal.
	for _, t := range r.texts {
		if strings.Contains(t.Text, "QUIT") || strings.Contains(t.Text, "LEAVE") || strings.Contains(t.Text, "PAUSED") {
			row := clampInt(t.Y*termH/srcH, 0, termH-1)
			col := clampInt((termW-len(t.Text))/2, 0, maxInt(0, termW-len(t.Text)))
			fg := colorAttr256(t.Color.R, t.Color.G, t.Color.B)
			bg := colorAttr256(60, 0, 0)
			for x := maxInt(0, col-2); x < minInt(termW, col+len(t.Text)+2); x++ {
				setGridCell(grid, termW, termH, x, row, ' ', fg, bg)
			}
			writeGridText(grid, termW, termH, col, row, termW-1, t.Text, fg, bg, false)
		}
	}
}

func (r *Renderer) sampleHalfBlocks(grid []ansiCell, termW, termH, dstX0, dstX1 int, src *image.RGBA, srcX0, srcX1, srcY0, srcY1 int) {
	if dstX1 <= dstX0 || termH <= 0 || srcX1 <= srcX0 || srcY1 <= srcY0 {
		return
	}
	cols := dstX1 - dstX0
	subRows := termH * 2
	srcW := srcX1 - srcX0
	srcH := srcY1 - srcY0

	for ty := 0; ty < termH; ty++ {
		topY0 := srcY0 + (ty*2)*srcH/subRows
		topY1 := maxInt(topY0+1, srcY0+(ty*2+1)*srcH/subRows)
		botY0 := srcY0 + (ty*2+1)*srcH/subRows
		botY1 := maxInt(botY0+1, srcY0+(ty*2+2)*srcH/subRows)

		for tx := dstX0; tx < dstX1; tx++ {
			relX := tx - dstX0
			px0 := srcX0 + relX*srcW/cols
			px1 := maxInt(px0+1, srcX0+(relX+1)*srcW/cols)

			topR, topG, topB := regionMaxOrAvgColor(src, px0, px1, topY0, minInt(srcY1, topY1))
			botR, botG, botB := regionMaxOrAvgColor(src, px0, px1, botY0, minInt(srcY1, botY1))

			fg := colorAttr256(topR, topG, topB)
			bg := colorAttr256(botR, botG, botB)
			setGridCell(grid, termW, termH, tx, ty, '▀', fg, bg)
		}
	}
}

// regionMaxOrAvgColor preserves bright thin sprites (beams, bombs, stars) when downsampling
// onto small terminals while smoothly averaging dark background regions.
func regionMaxOrAvgColor(src *image.RGBA, x0, x1, y0, y1 int) (uint8, uint8, uint8) {
	bounds := src.Bounds()
	x0 = maxInt(bounds.Min.X, x0)
	x1 = minInt(bounds.Max.X, x1)
	y0 = maxInt(bounds.Min.Y, y0)
	y1 = minInt(bounds.Max.Y, y1)
	if x1 <= x0 || y1 <= y0 {
		return 0, 0, 0
	}

	var rSum, gSum, bSum uint32
	var maxLuma uint32
	var maxR, maxG, maxB uint8
	var count uint32

	for y := y0; y < y1; y++ {
		rowOff := (y - bounds.Min.Y) * src.Stride
		for x := x0; x < x1; x++ {
			off := rowOff + (x-bounds.Min.X)*4
			pr, pg, pb := src.Pix[off], src.Pix[off+1], src.Pix[off+2]
			rSum += uint32(pr)
			gSum += uint32(pg)
			bSum += uint32(pb)
			luma := uint32(pr)*2 + uint32(pg)*3 + uint32(pb)
			if luma > maxLuma {
				maxLuma = luma
				maxR, maxG, maxB = pr, pg, pb
			}
			count++
		}
	}
	if count == 0 {
		return 0, 0, 0
	}

	avgR := uint8(rSum / count)
	avgG := uint8(gSum / count)
	avgB := uint8(bSum / count)
	avgLuma := uint32(avgR)*2 + uint32(avgG)*3 + uint32(avgB)

	// Keep bright sprites/projectiles visible when a cell spans background + sprite pixels.
	if maxLuma > avgLuma+180 && maxLuma > 350 {
		return maxR, maxG, maxB
	}
	return avgR, avgG, avgB
}

func (r *Renderer) overlayRecordedTexts(grid []ansiCell, termW, termH, srcW, srcH int) {
	if len(r.texts) == 0 {
		return
	}
	rowUsed := make([]bool, termH)

	for _, t := range r.texts {
		text := strings.TrimSpace(t.Text)
		if text == "" {
			continue
		}

		targetRow := clampInt(t.Y*termH/srcH, 0, termH-1)
		// Wrap long lines cleanly without hiding text when terminal is narrow.
		lines := wrapText(text, maxInt(10, termW-4), 3)
		for _, line := range lines {
			row := targetRow
			for row < termH && rowUsed[row] {
				row++
			}
			if row >= termH {
				// Fallback to the last available row if screen is ultra-short.
				row = termH - 1
			}
			rowUsed[row] = true

			lineLen := utf8.RuneCountInString(line)
			col := t.X * termW / srcW
			if t.Scale >= 1.4 || (t.X >= srcW/4 && t.X <= srcW*3/4 && lineLen > 8) {
				// Center banner/dialog text lines cleanly when they were centered on the logical canvas.
				col = (termW - lineLen) / 2
			}
			col = clampInt(col, 0, maxInt(0, termW-lineLen))
			fg := colorAttr256(t.Color.R, t.Color.G, t.Color.B)
			writeGridText(grid, termW, termH, col, row, termW-1, line, fg, termbox.ColorDefault, true)
			targetRow = row + 1
		}
	}
}

func writeGridText(grid []ansiCell, termW, termH, col, row, maxCol int, text string, fg, bg termbox.Attribute, keepBg bool) {
	if row < 0 || row >= termH || col >= termW {
		return
	}
	if maxCol >= termW {
		maxCol = termW - 1
	}
	x := col
	for _, ch := range text {
		if x > maxCol {
			break
		}
		if x >= 0 {
			cellBg := bg
			if keepBg {
				cellBg = grid[row*termW+x].Bg
			}
			grid[row*termW+x] = ansiCell{Ch: ch, Fg: fg, Bg: cellBg}
		}
		x++
	}
}

func setGridCell(grid []ansiCell, termW, termH, x, y int, ch rune, fg, bg termbox.Attribute) {
	if x < 0 || x >= termW || y < 0 || y >= termH {
		return
	}
	grid[y*termW+x] = ansiCell{Ch: ch, Fg: fg, Bg: bg}
}

func wrapText(s string, width, maxLines int) []string {
	s = strings.TrimSpace(s)
	if s == "" || width <= 0 || maxLines <= 0 {
		return nil
	}
	if len(s) <= width {
		return []string{s}
	}

	var lines []string
	words := strings.Fields(s)
	if len(words) == 0 {
		return nil
	}
	cur := words[0]
	if len(cur) > width {
		cur = cur[:width]
	}

	for _, w := range words[1:] {
		if len(cur)+1+len(w) <= width {
			cur += " " + w
			continue
		}
		lines = append(lines, cur)
		if len(lines) >= maxLines {
			if len(lines[maxLines-1]) >= 3 && width >= 3 {
				last := lines[maxLines-1]
				if len(last) > width-3 {
					last = last[:width-3]
				}
				lines[maxLines-1] = last + "..."
			}
			return lines
		}
		if len(w) > width {
			cur = w[:width]
		} else {
			cur = w
		}
	}
	if len(lines) < maxLines {
		lines = append(lines, cur)
	}
	return lines
}

func clampInt(v, lo, hi int) int {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}

func colorAttr256(r, g, b uint8) termbox.Attribute {
	return termbox.Attribute(rgbToANSI256(r, g, b) + 1)
}

func rgbToANSI256(r, g, b uint8) int {
	if r < 12 && g < 12 && b < 12 {
		return 16
	}

	avg := (int(r) + int(g) + int(b)) / 3
	rDiff := abs(int(r) - avg)
	gDiff := abs(int(g) - avg)
	bDiff := abs(int(b) - avg)

	if rDiff < 10 && gDiff < 10 && bDiff < 10 {
		if avg >= 248 {
			return 231
		}
		gray := avg * 23 / 255
		return 232 + gray
	}

	r6 := cubeLevel(r)
	g6 := cubeLevel(g)
	b6 := cubeLevel(b)
	return 16 + 36*r6 + 6*g6 + b6
}

func cubeLevel(c uint8) int {
	switch {
	case c < 48:
		return 0
	case c < 115:
		return 1
	case c < 155:
		return 2
	case c < 195:
		return 3
	case c < 235:
		return 4
	default:
		return 5
	}
}

func abs(x int) int {
	if x < 0 {
		return -x
	}
	return x
}
