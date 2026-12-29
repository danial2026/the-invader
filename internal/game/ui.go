package game

import (
	"context"
	"fmt"
	"image/color"
	"time"

	"invaders/internal/input"
	"invaders/internal/logger"
)

func (g *Game) showStartScreen(ctx context.Context) bool {
	g.setState(StateMenu)
	for {
		if ctx.Err() != nil {
			return false
		}

		g.renderer.NewFrame()
		midX := g.config.WindowWidth / 2
		g.renderer.DrawTextScaled(midX-231, 90, "THE INVADER", color.RGBA{0, 255, 0, 255}, 7.0)

		v1 := "Deliver me, O LORD, from the evil man: preserve me from the violent man;"
		v2 := "Which imagine mischiefs in their heart; continually are they gathered together for war."

		g.renderer.DrawTextScaled(midX-int(float64(len(v1))*4.5), 175, v1, color.RGBA{255, 0, 0, 255}, 1.5)
		g.renderer.DrawTextScaled(midX-int(float64(len(v2))*4.5), 198, v2, color.RGBA{255, 100, 100, 255}, 1.5)

		modeLabel := "SINGLE PLAYER"
		modeCol := color.RGBA{0, 255, 255, 255}
		if g.Mode() == ModeAIBattle {
			modeLabel = "AUTONOMOUS PILOT"
			modeCol = color.RGBA{255, 255, 0, 255}
		}

		g.renderer.DrawText(midX-120, 240, "PRESS [ENTER] OR [SPACE] TO START", color.White)
		g.renderer.DrawText(midX-120, 260, fmt.Sprintf("MODE: %s  ([M] OR [TAB] TO SWITCH)", modeLabel), modeCol)
		g.renderer.DrawText(midX-120, 280, "PRESS 'C' TO QUIT", color.White)

		g.renderer.DrawText(midX-120, 320, "CONTROLS:", color.RGBA{0, 255, 0, 255})
		g.renderer.DrawText(midX-120, 340, "WASD / ARROWS : MOVE", color.White)
		g.renderer.DrawText(midX-120, 360, "Q / E         : PRIMARY LASER / DISRUPTOR", color.White)
		g.renderer.DrawText(midX-120, 380, "P / M / C     : PAUSE / AUTO-PILOT / QUIT", color.White)

		g.renderer.Present()

		ev := g.input.PollEvent()
		if ev.IsResize {
			g.renderer.HandleResize()
			continue
		}
		switch ev.Key {
		case input.KeyEnter, input.KeySpace:
			return true
		case input.KeyQuit, input.KeyForceQuit:
			return false
		case input.KeyToggleAI:
			g.toggleMode()
		}
		if !sleepContext(ctx, 40*time.Millisecond) {
			return false
		}
	}
}

func (g *Game) showSelectionScreen(ctx context.Context) bool {
	g.setState(StateSelectCount)
	maxCount := len(g.allAlienData)
	if maxCount < 1 {
		maxCount = 1
	}
	minCount := 1
	if g.selectedCount < minCount || g.selectedCount > maxCount {
		g.selectedCount = min(3, maxCount)
	}

	for {
		if ctx.Err() != nil {
			return false
		}

		g.renderer.NewFrame()
		midX := g.config.WindowWidth / 2
		centerY := g.config.WindowHeight / 2
		g.renderer.DrawTextScaled(midX-160, centerY-60, "SELECT ENEMY COUNT", color.RGBA{0, 255, 0, 255}, 2.0)
		g.renderer.DrawText(midX-140, centerY, "<", color.White)
		g.renderer.DrawText(midX+140, centerY, ">", color.White)

		col := color.RGBA{0, 255, 0, 255}
		if g.selectedCount == maxCount {
			col = color.RGBA{255, 100, 100, 255}
		}
		g.renderer.DrawText(midX-20, centerY, fmt.Sprintf("%02d", g.selectedCount), col)
		g.renderer.DrawText(midX-120, centerY+60, "USE ARROWS OR A/D TO CHANGE", color.White)
		g.renderer.DrawText(midX-120, centerY+80, "PRESS [ENTER] OR [SPACE] TO CONFIRM", color.White)

		g.renderer.Present()

		ev := g.input.PollEvent()
		if ev.IsResize {
			g.renderer.HandleResize()
			continue
		}
		switch ev.Key {
		case input.KeyEnter, input.KeySpace:
			return true
		case input.KeyQuit, input.KeyForceQuit:
			return false
		case input.KeyLeft, input.KeyDown:
			g.selectedCount--
			if g.selectedCount < minCount {
				g.selectedCount = maxCount
			}
		case input.KeyRight, input.KeyUp:
			g.selectedCount++
			if g.selectedCount > maxCount {
				g.selectedCount = minCount
			}
		case input.KeyToggleAI:
			g.toggleMode()
		}
		if !sleepContext(ctx, 40*time.Millisecond) {
			return false
		}
	}
}

func (g *Game) showLoadingScreen(ctx context.Context) bool {
	logger.Info("Loading screen: Starting initialization sequence")

	steps := []struct {
		name   string
		action func() bool
	}{
		{"Preparing Game Engine", func() bool { return sleepContext(ctx, 180*time.Millisecond) }},
		{"Initializing AI Systems", func() bool { return sleepContext(ctx, 180*time.Millisecond) }},
		{"Loading Alien Data", func() bool { return sleepContext(ctx, 180*time.Millisecond) }},
		{"Creating AI Controllers", func() bool { return sleepContext(ctx, 180*time.Millisecond) }},
	}

	midX := g.config.WindowWidth / 2
	midY := g.config.WindowHeight / 2
	greenColor := color.RGBA{0, 255, 0, 255}
	whiteColor := color.RGBA{255, 255, 255, 255}
	yellowColor := color.RGBA{255, 255, 0, 255}
	dimColor := color.RGBA{100, 100, 100, 255}

	for i, step := range steps {
		if ctx.Err() != nil {
			return false
		}
		ev := g.input.PollEvent()
		if ev.IsResize {
			g.renderer.HandleResize()
		} else if ev.Key == input.KeyForceQuit || ev.Key == input.KeyQuit {
			return false
		}

		g.renderer.NewFrame()
		g.renderer.DrawTextScaled(midX-160, midY-100, "INITIALIZING SYSTEMS...", greenColor, 2.0)

		barWidth, barHeight := 400, 20
		barX, barY := midX-barWidth/2, midY-50
		g.renderer.DrawRect(barX, barY, barWidth, barHeight, color.RGBA{30, 30, 30, 255})

		progress := float64(i+1) / float64(len(steps))
		fillWidth := int(float64(barWidth) * progress)
		g.renderer.DrawRect(barX, barY, fillWidth, barHeight, greenColor)
		g.renderer.DrawText(midX-15, barY+5, fmt.Sprintf("%d%%", int(progress*100)), whiteColor)

		yOffset := midY + 20
		for j := 0; j < i; j++ {
			g.renderer.DrawText(midX-150, yOffset+j*25, "[✓] "+steps[j].name, dimColor)
		}

		dots := []string{"", ".", "..", "..."}
		g.renderer.DrawText(midX-150, yOffset+i*25, "[...] "+step.name+dots[i%4], yellowColor)

		for j := i + 1; j < len(steps); j++ {
			g.renderer.DrawText(midX-150, yOffset+j*25, "[ ] "+steps[j].name, dimColor)
		}

		g.renderer.Present()
		logger.Info("Loading step: %s", step.name)
		if !step.action() {
			return false
		}
	}

	g.renderer.NewFrame()
	g.renderer.DrawTextScaled(midX-160, midY-100, "INITIALIZING SYSTEMS...", greenColor, 2.0)
	barX, barY := midX-200, midY-50
	g.renderer.DrawRect(barX, barY, 400, 20, greenColor)
	g.renderer.DrawText(midX-15, barY+5, "100%", whiteColor)

	yOffset := midY + 20
	for j, step := range steps {
		g.renderer.DrawText(midX-150, yOffset+j*25, "[✓] "+step.name, whiteColor)
	}

	g.renderer.DrawText(midX-40, midY+140, "READY", greenColor)
	g.renderer.Present()
	logger.Info("Loading screen: Complete")
	return sleepContext(ctx, 400*time.Millisecond)
}
