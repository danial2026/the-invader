package game

import (
	"fmt"
	"image/color"
	"math/rand"
	"strings"

	"invaders/internal/entity"
	"invaders/internal/renderer"
)

func (g *Game) renderPaused() {
	g.renderer.NewFrame()
	midX := g.config.WindowWidth / 2
	midY := g.config.WindowHeight / 2
	g.renderer.DrawTextScaled(midX-60, midY-20, "PAUSED", color.White, 2.0)
	g.renderer.DrawText(midX-110, midY+20, "PRESS 'P' TO RESUME  |  'C' TO QUIT", color.RGBA{180, 180, 180, 255})
	g.renderer.Present()
}

func (g *Game) generateEndingText(outcome GameOutcome) string {
	stats := g.Stats()
	durationSec := float64(stats.ActiveFrames) * 0.016
	accuracy := 0.0
	if stats.ShotsFired > 0 {
		accuracy = float64(stats.ShotsHit) * 100.0 / float64(stats.ShotsFired)
	}

	var eliminated []AlienData
	var survivors []AlienData
	for i, a := range g.aliens {
		if a == nil || i >= len(g.alienData) {
			continue
		}
		if a.IsAlive() {
			survivors = append(survivors, g.alienData[i])
		} else {
			eliminated = append(eliminated, g.alienData[i])
		}
	}

	var lines []string
	switch outcome {
	case OutcomeVictory:
		lines = append(lines,
			"VICTORY... BUT AT WHAT COST?",
			"",
			"The skies are clear, and their defense has fallen.",
			"Somewhere, far away, a family waits for a ship that will never return.",
		)
	case OutcomeDefeat:
		lines = append(lines,
			"DEFEAT.",
			"",
			"Your cannon has fallen. The fighters continue their journey.",
		)
	default:
		lines = append(lines,
			"ENGAGEMENT ABORTED.",
			"",
			"You disengaged from the sector before the battle reached its conclusion.",
		)
	}

	lines = append(lines,
		"",
		fmt.Sprintf("ELIMINATED: %d   SURVIVING: %d   DURATION: %.1fs", stats.EnemiesEliminated, stats.EnemiesSurviving, durationSec),
		fmt.Sprintf("DAMAGE TAKEN: %d   ACCURACY: %.0f%% (%d/%d)   INTERCEPTED: %d", stats.DamageReceived, accuracy, stats.ShotsHit, stats.ShotsFired, stats.BombsIntercepted),
	)

	switch outcome {
	case OutcomeVictory:
		if len(eliminated) > 0 {
			data := eliminated[rand.Intn(len(eliminated))]
			lines = append(lines, "")
			lines = append(lines, fmt.Sprintf("%s (%s) never made it home.", data.Name, data.Personality))
			if len(data.Family) > 0 {
				rel := data.Family[0]
				lines = append(lines, fmt.Sprintf("%s (%s) will keep looking at the sky.", rel.Name, rel.Relation))
				lines = append(lines, "\"We are orphans and fatherless, our mothers are as widows.\" - Lamentations 5:3")
			} else if len(data.Friends) > 0 {
				fr := data.Friends[0]
				lines = append(lines, fmt.Sprintf("%s (%s) still waits for a reply that will never arrive.", fr.Name, fr.Relation))
			} else {
				lines = append(lines, "Their story ends here, in cold silence.")
			}
		}
	case OutcomeDefeat:
		if len(survivors) > 0 {
			data := survivors[rand.Intn(len(survivors))]
			lines = append(lines, "")
			lines = append(lines, fmt.Sprintf("%s (%s) survives.", data.Name, data.Personality))
			if len(data.Family) > 0 {
				rel := data.Family[0]
				lines = append(lines, fmt.Sprintf("%s returns to %s (%s), carrying the memory of this battle.", data.Name, rel.Name, rel.Relation))
			} else {
				lines = append(lines, "The war continues for generations; only survivors return to what remains.")
			}
		}
	default:
		if len(eliminated) > 0 {
			data := eliminated[0]
			lines = append(lines, "", fmt.Sprintf("%s fell during the skirmish.", data.Name))
		}
		if len(survivors) > 0 {
			data := survivors[0]
			lines = append(lines, fmt.Sprintf("%s and %d other(s) remain adrift in the dark.", data.Name, len(survivors)-1))
		}
	}

	return strings.Join(lines, "\n")
}

func (g *Game) renderGameOver() {
	g.renderer.NewFrame()

	text := g.gameOverText
	if text == "" {
		text = g.generateEndingText(g.outcome)
	}
	rawLines := strings.Split(text, "\n")
	var lines []string
	for _, l := range rawLines {
		if l == "" {
			lines = append(lines, "")
			continue
		}
		lines = append(lines, wrapLine(l, 88)...)
	}

	lineHeight := 18
	boxW := 700
	if boxW > g.config.WindowWidth-40 {
		boxW = g.config.WindowWidth - 40
	}
	boxH := max(260, len(lines)*lineHeight+100)
	if boxH > g.config.WindowHeight-40 {
		boxH = g.config.WindowHeight - 40
	}

	midX := g.config.WindowWidth / 2
	midY := g.config.WindowHeight / 2
	left := midX - boxW/2
	top := midY - boxH/2

	g.renderer.DrawRect(left, top, boxW, boxH, color.RGBA{18, 22, 18, 240})
	g.renderer.DrawRect(left, top, boxW, 2, color.White)
	g.renderer.DrawRect(left, top+boxH, boxW, 2, color.White)
	g.renderer.DrawRect(left, top, 2, boxH, color.White)
	g.renderer.DrawRect(left+boxW, top, 2, boxH, color.White)

	startY := top + 28
	for i, line := range lines {
		if startY+i*lineHeight > top+boxH-40 {
			break
		}
		width := len(line) * 6
		textX := midX - (width / 2)

		var col color.Color = color.White
		if i == 0 {
			if g.outcome == OutcomeVictory {
				col = color.RGBA{0, 255, 120, 255}
			} else {
				col = color.RGBA{255, 60, 60, 255}
			}
		} else if strings.HasPrefix(line, "ELIMINATED:") || strings.HasPrefix(line, "DAMAGE TAKEN:") {
			col = color.RGBA{0, 255, 255, 255}
		}
		g.renderer.DrawText(textX, startY+(i*lineHeight), line, col)
	}

	footer := "PRESS 'C' OR [ENTER] TO QUIT  |  'R' TO PLAY AGAIN"
	g.renderer.DrawText(midX-(len(footer)*6)/2, top+boxH-26, footer, color.RGBA{140, 180, 140, 255})
	g.renderer.Present()
}

func (g *Game) render() {
	g.renderer.NewFrame()

	for _, alien := range g.aliens {
		if alien == nil {
			continue
		}
		if !alien.IsAlive() {
			if alien.FilterD != nil {
				g.renderer.DrawSprite(alien.FilterD, alien.Position.X, alien.Position.Y)
			}
			continue
		}

		filter := alien.Filter
		if g.loop%40 < 20 && alien.FilterA != nil {
			filter = alien.FilterA
		}
		g.renderer.DrawSprite(filter, alien.Position.X, alien.Position.Y)

		g.renderer.DrawText(alien.Position.X, alien.Position.Y-10, alien.Name, color.RGBA{0, 255, 0, 255})
		g.renderer.DrawText(alien.Position.X, alien.Position.Y+15, fmt.Sprintf("[%d]", alien.Ammo), color.RGBA{255, 0, 0, 255})
	}

	for _, bomb := range g.bombs {
		if bomb == nil || !bomb.IsAlive() {
			continue
		}
		if bomb.Kind == entity.ProjectileEnemyBolt {
			g.renderer.DrawRect(bomb.Position.X, bomb.Position.Y, 3, 9, color.RGBA{255, 160, 40, 255})
		} else {
			g.renderer.DrawSprite(bomb.Filter, bomb.Position.X, bomb.Position.Y)
		}
	}

	if g.cannon != nil {
		if g.cannon.IsAlive() {
			g.renderer.DrawSprite(g.cannon.Filter, g.cannon.Position.X, g.cannon.Position.Y)

			if g.shields > 0 {
				pulse := g.loop % 30
				alpha := uint8(130 + pulse*4)
				var shieldColor color.RGBA
				switch g.shields {
				case 3:
					shieldColor = color.RGBA{0, 255, 255, alpha}
				case 2:
					shieldColor = color.RGBA{255, 255, 0, alpha}
				default:
					shieldColor = color.RGBA{255, 70, 70, alpha}
				}

				cx, cy := g.cannon.Position.X, g.cannon.Position.Y
				cw, ch := g.cannon.Size.Dx(), g.cannon.Size.Dy()
				g.renderer.DrawRect(cx-2, cy-2, cw+4, 2, shieldColor)
				g.renderer.DrawRect(cx-2, cy+ch, cw+4, 2, shieldColor)
				g.renderer.DrawRect(cx-2, cy-2, 2, ch+4, shieldColor)
				g.renderer.DrawRect(cx+cw, cy-2, 2, ch+4, shieldColor)

				if g.shields >= 3 {
					outerCol := color.RGBA{0, 180, 220, 110}
					g.renderer.DrawRect(cx-4, cy-4, cw+8, 1, outerCol)
					g.renderer.DrawRect(cx-4, cy+ch+3, cw+8, 1, outerCol)
				}
			}

			g.renderer.DrawText(g.cannon.Position.X, g.cannon.Position.Y+16, fmt.Sprintf("AMMO: %d", g.cannon.Ammo), color.RGBA{0, 255, 255, 255})
		} else {
			g.renderer.DrawSprite(g.cannon.FilterE, g.cannon.Position.X, g.cannon.Position.Y)
		}
	}

	for _, beam := range g.beams {
		if beam == nil || !beam.IsAlive() {
			continue
		}
		if beam.Kind == entity.ProjectileSecondary {
			g.renderer.DrawRect(beam.Position.X, beam.Position.Y, 4, 10, color.RGBA{0, 230, 255, 255})
		} else {
			g.renderer.DrawRect(beam.Position.X, beam.Position.Y, 2, 8, color.RGBA{100, 255, 100, 255})
		}
	}

	panelX := g.config.GameWidth
	g.renderer.DrawRect(panelX, 0, g.config.UIWidth, g.config.WindowHeight, color.RGBA{0, 20, 0, 255})
	g.renderer.DrawRect(panelX, 0, 2, g.config.WindowHeight, color.RGBA{0, 255, 0, 255})

	g.renderer.DrawText(panelX+10, 20, fmt.Sprintf("SCORE: %05d", g.score), color.White)
	g.renderer.DrawText(panelX+200, 20, "SHIELDS:", color.White)

	shieldBoxX := panelX + 270
	shieldBoxY := 22
	boxW, boxH, spacing := 15, 8, 5

	for s := 0; s < maxShields; s++ {
		boxX := shieldBoxX + s*(boxW+spacing)
		g.renderer.DrawRect(boxX, shieldBoxY, boxW, boxH, color.RGBA{40, 40, 40, 255})

		if s < g.shields {
			var shieldCol color.RGBA
			switch g.shields {
			case 3:
				shieldCol = color.RGBA{0, 255, 255, 255}
			case 2:
				shieldCol = color.RGBA{255, 255, 0, 255}
			case 1:
				shieldCol = color.RGBA{255, 0, 0, 255}
			}
			g.renderer.DrawRect(boxX, shieldBoxY, boxW, boxH, shieldCol)
		}
	}

	modeStr := "1P"
	if g.Mode() == ModeAIBattle {
		modeStr = "AI"
	}
	totalPages := max(1, (len(g.aliens)+6)/7)
	page := g.uiPage % totalPages
	if totalPages > 1 {
		g.renderer.DrawText(panelX+10, 40, fmt.Sprintf("MODE:  %s   INTEL PAGE %d/%d", modeStr, page+1, totalPages), color.White)
	} else {
		g.renderer.DrawText(panelX+10, 40, fmt.Sprintf("MODE:  %s", modeStr), color.White)
	}

	g.renderer.DrawText(panelX+10, 70, "TARGET INFO:", color.RGBA{0, 255, 0, 255})

	col2X := panelX + 220
	g.renderer.DrawRect(col2X-10, 70, 2, g.config.WindowHeight-70, color.RGBA{0, 100, 0, 255})
	g.renderer.DrawText(col2X, 70, "STORIES:", color.RGBA{0, 255, 255, 255})

	startIdx := page * 7
	endIdx := min(len(g.aliens), startIdx+7)
	cards := make([]renderer.HUDCard, 0, endIdx-startIdx)

	startY := 100
	for slot, i := 0, startIdx; i < endIdx; slot, i = slot+1, i+1 {
		yPos := startY + (slot * 70)
		alien := g.aliens[i]
		data := g.alienData[i]

		nameColor := color.RGBA{255, 255, 0, 255}
		traitColor := color.RGBA{200, 200, 200, 255}
		var bioColor color.Color = color.White

		if !alien.IsAlive() {
			nameColor = color.RGBA{150, 150, 150, 255}
			traitColor = color.RGBA{100, 100, 100, 255}
			bioColor = color.RGBA{100, 100, 100, 255}
		}

		g.renderer.DrawText(panelX+10, yPos, alien.Name, nameColor)
		g.renderer.DrawText(panelX+10, yPos+15, "Trait: "+data.Personality, traitColor)

		bioShort := data.Bio
		if len(bioShort) > 28 {
			bioShort = bioShort[:28] + "..."
		}
		g.renderer.DrawText(panelX+10, yPos+30, bioShort, bioColor)

		title, person, storyText, titleColor := g.resolveStoryEntry(i, alien.Name, data)
		alpha := 1.0
		if i < len(g.storyAlpha) {
			alpha = g.storyAlpha[i]
		}

		applyAlpha := func(c color.RGBA, a float64) color.RGBA {
			return color.RGBA{
				R: uint8(float64(c.R) * a),
				G: uint8(float64(c.G) * a),
				B: uint8(float64(c.B) * a),
				A: 255,
			}
		}

		if storyText != "" {
			tCol, pCol, sCol := titleColor, color.RGBA{255, 255, 255, 255}, color.RGBA{200, 200, 200, 255}
			if !alien.IsAlive() {
				tCol, pCol, sCol = color.RGBA{100, 100, 100, 255}, color.RGBA{100, 100, 100, 255}, color.RGBA{80, 80, 80, 255}
			}
			g.renderer.DrawText(col2X, yPos, title, applyAlpha(tCol, alpha))
			g.renderer.DrawText(col2X, yPos+10, person, applyAlpha(pCol, alpha))

			textColor := applyAlpha(sCol, alpha)
			wrapped := wrapLine(storyText, 40)
			for lineIdx := 0; lineIdx < min(len(wrapped), 3); lineIdx++ {
				g.renderer.DrawText(col2X, yPos+25+lineIdx*10, wrapped[lineIdx], textColor)
			}
		}

		cards = append(cards, renderer.HUDCard{
			Name:        alien.Name,
			Personality: data.Personality,
			Bio:         data.Bio,
			StoryTitle:  title,
			StoryPerson: person,
			StoryText:   storyText,
			Alive:       alien.IsAlive(),
			Ammo:        alien.Ammo,
		})
	}

	if g.State() == StateConfirmQuit {
		cx, cy := g.config.WindowWidth/2-200, g.config.WindowHeight/2-50
		g.renderer.DrawRect(cx, cy, 400, 100, color.RGBA{50, 0, 0, 255})
		g.renderer.DrawRect(cx, cy, 400, 2, color.RGBA{255, 0, 0, 255})
		g.renderer.DrawRect(cx, cy+100, 400, 2, color.RGBA{255, 0, 0, 255})
		g.renderer.DrawRect(cx, cy, 2, 100, color.RGBA{255, 0, 0, 255})
		g.renderer.DrawRect(cx+400, cy, 2, 100, color.RGBA{255, 0, 0, 255})
		g.renderer.DrawText(cx+20, cy+30, "ARE YOU SURE YOU WANT TO QUIT?", color.White)
		g.renderer.DrawText(cx+40, cy+60, "PRESS 'C' AGAIN TO LEAVE", color.RGBA{255, 0, 0, 255})
	}

	ammo := 0
	if g.cannon != nil {
		ammo = g.cannon.Ammo
	}
	g.renderer.SetHUD(&renderer.HUDState{
		GameWidth: g.config.GameWidth,
		Score:     g.score,
		Shields:   g.shields,
		Mode:      modeStr,
		Ammo:      ammo,
		Page:      page,
		TotalPage: totalPages,
		Cards:     cards,
	})

	g.renderer.Present()
}

func (g *Game) resolveStoryEntry(idx int, alienName string, data AlienData) (string, string, string, color.RGBA) {
	cycle := 0
	if idx < len(g.infoCycles) {
		cycle = g.infoCycles[idx]
	}
	storySeq := idx
	if idx < len(g.storyIndices) {
		storySeq += g.storyIndices[idx]
	}

	if cycle < len(data.Stories) {
		return "PERSONAL MEMORY", alienName, data.Stories[cycle], color.RGBA{100, 255, 100, 255}
	}

	rem := cycle - len(data.Stories)
	if rem < len(data.Family) {
		rel := data.Family[rem]
		var storyText string
		if len(rel.Stories) > 0 {
			storyText = rel.Stories[storySeq%len(rel.Stories)]
		}
		return fmt.Sprintf("FAMILY: %s", rel.Relation), rel.Name, storyText, color.RGBA{255, 100, 255, 255}
	}

	rem -= len(data.Family)
	if rem < len(data.Friends) {
		rel := data.Friends[rem]
		var storyText string
		if len(rel.Stories) > 0 {
			storyText = rel.Stories[storySeq%len(rel.Stories)]
		}
		return fmt.Sprintf("FRIEND: %s", rel.Relation), rel.Name, storyText, color.RGBA{100, 200, 255, 255}
	}

	return "", "", "", color.RGBA{200, 200, 200, 255}
}

func wrapLine(s string, maxWidth int) []string {
	s = strings.TrimSpace(s)
	if s == "" || maxWidth <= 0 {
		return nil
	}
	if len(s) <= maxWidth {
		return []string{s}
	}

	words := strings.Fields(s)
	if len(words) == 0 {
		return nil
	}

	var lines []string
	cur := words[0]
	for _, w := range words[1:] {
		if len(cur)+1+len(w) <= maxWidth {
			cur += " " + w
		} else {
			lines = append(lines, cur)
			cur = w
		}
	}
	lines = append(lines, cur)
	return lines
}
