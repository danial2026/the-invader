package renderer

import (
	"bytes"
	"fmt"
	"image"
	"os"
)

func (r *Renderer) presentSixel() {
	sixelData := encodeSixel(r.buffer)
	// Home cursor without full-screen clear (\x1b[2J) to avoid visible flicker.
	var out bytes.Buffer
	out.Grow(len(sixelData) + 8)
	out.WriteString("\x1b[H")
	out.WriteString(sixelData)
	_, _ = os.Stdout.Write(out.Bytes())
}

// sixelColorIndex maps an RGBA pixel onto a 6x6x6 RGB palette (216 colors)
// so all sprite, HUD, and background hues remain representable without
// overflowing Sixel's 256-register limit.
func sixelColorIndex(r, g, b uint8) int {
	r6 := int(r) * 5 / 255
	g6 := int(g) * 5 / 255
	b6 := int(b) * 5 / 255
	return r6*36 + g6*6 + b6
}

func sixelIndexToPercentRGB(idx int) (int, int, int) {
	r6 := idx / 36
	g6 := (idx / 6) % 6
	b6 := idx % 6
	return r6 * 20, g6 * 20, b6 * 20
}

func encodeSixel(img *image.RGBA) string {
	bounds := img.Bounds()
	width := bounds.Dx()
	height := bounds.Dy()
	if width <= 0 || height <= 0 {
		return ""
	}

	var buf bytes.Buffer
	buf.Grow(width * height / 4)

	buf.WriteString("\x1bPq")
	fmt.Fprintf(&buf, "\"1;1;%d;%d", width, height)

	var usedGlobal [216]bool
	indices := make([]uint8, width*height)

	for y := 0; y < height; y++ {
		rowOff := (y - bounds.Min.Y) * img.Stride
		for x := 0; x < width; x++ {
			pxOff := rowOff + (x-bounds.Min.X)*4
			idx := sixelColorIndex(img.Pix[pxOff], img.Pix[pxOff+1], img.Pix[pxOff+2])
			indices[y*width+x] = uint8(idx)
			usedGlobal[idx] = true
		}
	}

	for idx, used := range usedGlobal {
		if used {
			r, g, b := sixelIndexToPercentRGB(idx)
			fmt.Fprintf(&buf, "#%d;2;%d;%d;%d", idx, r, g, b)
		}
	}

	rowMasks := make([]byte, width)
	for y := 0; y < height; y += 6 {
		var bandUsed [216]bool
		for dy := 0; dy < 6 && y+dy < height; dy++ {
			base := (y + dy) * width
			for x := 0; x < width; x++ {
				bandUsed[indices[base+x]] = true
			}
		}

		firstInBand := true
		for idx := 0; idx < 216; idx++ {
			if !bandUsed[idx] {
				continue
			}

			target := uint8(idx)
			lastNonZero := -1
			for x := 0; x < width; x++ {
				mask := byte(0)
				for dy := 0; dy < 6 && y+dy < height; dy++ {
					if indices[(y+dy)*width+x] == target {
						mask |= 1 << dy
					}
				}
				rowMasks[x] = mask + 63
				if mask != 0 {
					lastNonZero = x
				}
			}

			if lastNonZero < 0 {
				continue
			}
			if !firstInBand {
				buf.WriteByte('$')
			}
			firstInBand = false
			fmt.Fprintf(&buf, "#%d", idx)
			writeSixelRLE(&buf, rowMasks[:lastNonZero+1])
		}

		buf.WriteByte('-')
	}

	buf.WriteString("\x1b\\")
	return buf.String()
}

func writeSixelRLE(buf *bytes.Buffer, data []byte) {
	i := 0
	n := len(data)
	for i < n {
		ch := data[i]
		run := 1
		for i+run < n && data[i+run] == ch {
			run++
		}
		if run >= 4 {
			fmt.Fprintf(buf, "!%d%c", run, ch)
		} else {
			for k := 0; k < run; k++ {
				buf.WriteByte(ch)
			}
		}
		i += run
	}
}
