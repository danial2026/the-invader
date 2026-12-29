package game

import (
	"context"
	"image"
	"math/rand"
	"time"

	"invaders/internal/ai"
	"invaders/internal/entity"
	"invaders/internal/input"
	"invaders/internal/logger"
)

// Run starts the game main loop using a background context.
func (g *Game) Run() {
	g.RunContext(context.Background())
}

// RunContext runs the menu, selection, loading, and gameplay loops until exit or context cancellation.
func (g *Game) RunContext(ctx context.Context) {
	if !g.showStartScreen(ctx) {
		return
	}

	if !g.showSelectionScreen(ctx) {
		return
	}

	if !g.showLoadingScreen(ctx) {
		return
	}

	g.initEntities(g.selectedCount)

	for {
		if ctx.Err() != nil || g.shouldExit {
			return
		}

		switch g.State() {
		case StateGameOver:
			g.renderGameOver()
			ev := g.input.PollEvent()
			if ev.IsResize {
				g.renderer.HandleResize()
				continue
			}
			switch ev.Key {
			case input.KeyQuit, input.KeyForceQuit, input.KeyEnter, input.KeySpace:
				return
			case input.KeyRestart:
				if !g.showSelectionScreen(ctx) {
					return
				}
				if !g.showLoadingScreen(ctx) {
					return
				}
				g.initEntities(g.selectedCount)
				continue
			}
			if !sleepContext(ctx, 30*time.Millisecond) {
				return
			}

		case StatePaused:
			g.renderPaused()
			ev := g.input.PollEvent()
			if ev.IsResize {
				g.renderer.HandleResize()
				continue
			}
			switch ev.Key {
			case input.KeyForceQuit:
				return
			case input.KeyPause:
				g.setState(StatePlaying)
			case input.KeyToggleAI:
				g.toggleMode()
			case input.KeyQuit:
				g.preConfirmState = StatePaused
				g.setState(StateConfirmQuit)
			}
			if !sleepContext(ctx, 30*time.Millisecond) {
				return
			}

		default:
			g.Step()
			if g.shouldExit {
				return
			}
			g.render()
			if !sleepContext(ctx, 16*time.Millisecond) {
				return
			}
		}
	}
}

// Step executes one deterministic game simulation tick (input, AI, projectiles, collisions, narratives).
func (g *Game) Step() {
	g.update()
}

func (g *Game) update() {
	if g.Mode() == ModeAIBattle {
		g.handleAIInput()
	} else {
		g.handleHumanInput()
	}

	if g.shouldExit {
		return
	}

	if g.State() == StatePlaying {
		if g.primaryCooldown > 0 {
			g.primaryCooldown--
		}
		if g.secondaryCooldown > 0 {
			g.secondaryCooldown--
		}
		if g.shieldCooldown > 0 {
			g.shieldCooldown--
		}
		if g.cannon != nil && g.cannon.IsAlive() && g.cannon.Ammo < 100 {
			g.ammoRegenTimer++
			regenInterval := 60
			if g.cannon.Ammo == 0 {
				regenInterval = 20
			}
			if g.ammoRegenTimer >= regenInterval {
				g.cannon.Ammo++
				g.ammoRegenTimer = 0
			}
		}

		g.stats.ActiveFrames++
		g.updateAliens()
		g.updateBombs()
		g.updateBeam()
		g.updateStories()
		g.checkEndConditions()
	}

	if g.loop%60 == 0 {
		logger.Info("Heartbeat: Frame %d, State %d, Entities: %d", g.loop, g.State(), len(g.aliens))
	}
	g.loop++
}

func (g *Game) toggleMode() {
	if g.Mode() == ModeAIBattle {
		g.SetMode(ModeSinglePlayer)
		logger.Info("Switched to Single Player Mode")
	} else {
		g.SetMode(ModeAIBattle)
		logger.Info("Switched to AI Battle Mode")
	}
}

func (g *Game) handleHumanInput() {
	movedX, movedY := false, false
	for i := 0; i < 8; i++ {
		ev := g.input.PollEvent()
		if ev.IsResize {
			g.renderer.HandleResize()
			continue
		}
		key := ev.Key
		if key == input.KeyNone {
			break
		}

		if key == input.KeyForceQuit {
			g.shouldExit = true
			return
		}

		if g.State() == StateConfirmQuit {
			if key == input.KeyQuit {
				g.finishGame(OutcomeAborted)
			} else {
				g.setState(g.preConfirmState)
			}
			return
		}

		if key == input.KeyQuit {
			cur := g.State()
			if cur == StatePlaying || cur == StatePaused {
				g.preConfirmState = cur
				g.setState(StateConfirmQuit)
			}
			return
		}

		if key == input.KeyPause {
			cur := g.State()
			if cur == StatePlaying {
				g.setState(StatePaused)
			} else if cur == StatePaused {
				g.setState(StatePlaying)
			}
			return
		}

		if key == input.KeyToggleAI {
			g.toggleMode()
			return
		}

		if g.State() == StatePlaying && g.cannon != nil && g.cannon.IsAlive() {
			switch key {
			case input.KeyLeft:
				if !movedX {
					g.cannon.Move(-10, 0)
					movedX = true
				}
			case input.KeyRight:
				if !movedX {
					g.cannon.Move(10, 0)
					movedX = true
				}
			case input.KeyUp:
				if !movedY {
					g.cannon.Move(0, -10)
					movedY = true
				}
			case input.KeyDown:
				if !movedY {
					g.cannon.Move(0, 10)
					movedY = true
				}
			case input.KeyShootLeft:
				g.firePrimary()
			case input.KeyShootRight:
				g.fireSecondary()
			}
			g.clampCannon()
		}
	}
}

func (g *Game) handleAIInput() {
	for i := 0; i < 8; i++ {
		ev := g.input.PollEvent()
		if ev.IsResize {
			g.renderer.HandleResize()
			continue
		}
		key := ev.Key
		if key == input.KeyNone {
			break
		}

		if key == input.KeyForceQuit {
			g.shouldExit = true
			return
		}

		if g.State() == StateConfirmQuit {
			if key == input.KeyQuit {
				g.finishGame(OutcomeAborted)
			} else {
				g.setState(g.preConfirmState)
			}
			return
		}

		if key == input.KeyQuit {
			cur := g.State()
			if cur == StatePlaying || cur == StatePaused {
				g.preConfirmState = cur
				g.setState(StateConfirmQuit)
			}
			return
		}

		if key == input.KeyPause {
			cur := g.State()
			if cur == StatePlaying {
				g.setState(StatePaused)
			} else if cur == StatePaused {
				g.setState(StatePlaying)
			}
			return
		}

		if key == input.KeyToggleAI {
			g.toggleMode()
			return
		}
	}

	if g.State() != StatePlaying || g.cannon == nil || !g.cannon.IsAlive() {
		return
	}

	bounds := ai.Bounds{
		MinX: 0,
		MaxX: g.config.GameWidth,
		MinY: 0,
		MaxY: g.config.WindowHeight - 40,
	}
	action := g.bot.DecideWithBounds(g.cannon, g.aliens, g.bombs, g.beams, bounds)
	switch action {
	case ai.ActionMoveLeft:
		g.cannon.Move(-10, 0)
	case ai.ActionMoveRight:
		g.cannon.Move(10, 0)
	case ai.ActionMoveUp:
		g.cannon.Move(0, -10)
	case ai.ActionMoveDown:
		g.cannon.Move(0, 10)
	case ai.ActionShoot:
		g.firePrimary()
	case ai.ActionShootSecondary:
		g.fireSecondary()
	}
	g.clampCannon()
}

func (g *Game) updateAliens() {
	bounds := ai.Bounds{
		MinX: 0,
		MaxX: g.config.GameWidth,
		MinY: 0,
		MaxY: g.config.WindowHeight - 60,
	}

	for _, alien := range g.aliens {
		if alien == nil || !alien.IsAlive() {
			continue
		}

		var personality ai.EnemyPersonality
		if brain, ok := g.alienAI[alien]; ok {
			personality = brain.Personality
			if brain.Update(alien, g.cannon, g.beams, bounds) {
				g.fireEnemyBomb(alien, personality)
			}
		}

		for _, beam := range g.beams {
			if beam != nil && beam.IsAlive() && collide(alien, beam) {
				alien.Kill()
				pts := alien.Points
				if beam.Kind == entity.ProjectileSecondary {
					pts += 25
				}
				g.score += pts
				g.stats.ShotsHit++
				if beam.Pierce > 0 {
					beam.Pierce--
				} else {
					beam.Kill()
				}
				break
			}
		}

		if alien.IsAlive() && g.cannon != nil && g.cannon.IsAlive() && collideRect(g.cannonHitbox(), alien) {
			g.applyCannonHit(1)
			if g.cannon.IsAlive() {
				alien.Move(0, -35)
				if alien.Position.Y < bounds.MinY {
					alien.Position.Y = bounds.MinY
				}
			}
		}
	}

	// Proximity deconfliction between active aliens, clamped inside playable area.
	for i, a1 := range g.aliens {
		if a1 == nil || !a1.IsAlive() {
			continue
		}
		for j, a2 := range g.aliens {
			if i == j || a2 == nil || !a2.IsAlive() {
				continue
			}

			distX := a1.Position.X - a2.Position.X
			distY := a1.Position.Y - a2.Position.Y
			if abs(distX) < 30 && abs(distY) < 30 {
				if distX >= 0 {
					a1.Move(1, 0)
				} else {
					a1.Move(-1, 0)
				}
			}
		}
		if a1.Position.X < bounds.MinX {
			a1.Position.X = bounds.MinX
		}
		maxX := bounds.MaxX - a1.Size.Dx()
		if maxX >= bounds.MinX && a1.Position.X > maxX {
			a1.Position.X = maxX
		}
	}
}

func (g *Game) cannonHitbox() image.Rectangle {
	if g.cannon == nil {
		return image.Rectangle{}
	}
	if g.shields > 0 {
		return g.cannon.Bounds().Inset(-2)
	}
	return g.cannon.Bounds()
}

func (g *Game) applyCannonHit(damage int) {
	if g.cannon == nil || !g.cannon.IsAlive() || g.shieldCooldown > 0 {
		return
	}
	if damage <= 0 {
		damage = 1
	}

	g.stats.DamageReceived++
	if g.shields > 0 {
		g.shields -= damage
		if g.shields < 0 {
			g.shields = 0
		}
		g.shieldCooldown = 10
		logger.Info("Shield hit! Shields remaining: %d", g.shields)
		return
	}

	g.cannon.Kill()
	g.finishGame(OutcomeDefeat)
}

func (g *Game) updateBombs() {
	activeBombs := make([]*entity.Sprite, 0, len(g.bombs))
	for _, bomb := range g.bombs {
		if bomb == nil || !bomb.IsAlive() {
			continue
		}

		vy := bomb.VY
		if vy == 0 {
			vy = g.config.BombSpeed
		}
		bomb.Move(bomb.VX, vy)

		if !bomb.StepLifetime() {
			continue
		}

		if g.cannon != nil && g.cannon.IsAlive() && collideRect(g.cannonHitbox(), bomb) {
			bomb.Kill()
			g.applyCannonHit(bomb.Damage)
			continue
		}

		if bomb.Position.Y <= g.config.WindowHeight &&
			bomb.Position.Y+bomb.Size.Dy() >= 0 &&
			bomb.Position.X+bomb.Size.Dx() >= 0 &&
			bomb.Position.X <= g.config.GameWidth {
			activeBombs = append(activeBombs, bomb)
		} else {
			bomb.Kill()
		}
	}
	g.bombs = activeBombs
}

func (g *Game) fireEnemyBomb(alien *entity.Sprite, personality ai.EnemyPersonality) {
	if alien == nil || alien.Ammo <= 0 {
		return
	}
	bx := alien.Position.X + alien.Size.Dx()/2 - BombSprite.Dx()/2
	by := alien.Position.Y + alien.Size.Dy()
	vx := 0
	vy := g.config.BombSpeed
	kind := entity.ProjectileEnemyBomb

	// Snipers and Hunters fire higher-velocity aimed bolts when aligned with the player.
	if personality == ai.PersonalitySniper || personality == ai.PersonalityHunter {
		kind = entity.ProjectileEnemyBolt
		vy = g.config.BombSpeed + 3
		if g.cannon != nil && g.cannon.IsAlive() {
			dx := (g.cannon.Position.X + g.cannon.Size.Dx()/2) - (alien.Position.X + alien.Size.Dx()/2)
			if dx > 24 {
				vx = 2
			} else if dx < -24 {
				vx = -2
			} else if dx > 6 {
				vx = 1
			} else if dx < -6 {
				vx = -1
			}
		}
	}

	bomb := entity.NewTypedProjectile(bx, by, vx, vy, BombSprite, kind, 1, 140, 0)
	g.bombs = append(g.bombs, bomb)
	alien.Ammo--
}

func (g *Game) countBeams(kind entity.ProjectileKind) int {
	n := 0
	for _, b := range g.beams {
		if b != nil && b.IsAlive() && b.Kind == kind {
			n++
		}
	}
	return n
}

// firePrimary launches a rapid green kinetic laser from the left cannon mount (Q).
func (g *Game) firePrimary() bool {
	if g.cannon == nil || !g.cannon.IsAlive() || g.primaryCooldown > 0 || g.cannon.Ammo < 1 {
		return false
	}
	if g.countBeams(entity.ProjectilePrimary) >= maxPrimaryBeams {
		return false
	}

	beamX := g.cannon.Position.X + 2
	beamY := g.cannon.Position.Y - 4
	beam := entity.NewTypedProjectile(beamX, beamY, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)
	g.beams = append(g.beams, beam)
	g.cannon.Ammo--
	g.primaryCooldown = primaryCooldownTick
	g.stats.ShotsFired++
	g.stats.PrimaryShots++
	return true
}

// fireSecondary launches a high-velocity cyan disruptor bolt from the right mount (E)
// capable of intercepting enemy bombs mid-air and scoring bonus points on direct hits.
func (g *Game) fireSecondary() bool {
	if g.cannon == nil || !g.cannon.IsAlive() || g.secondaryCooldown > 0 || g.cannon.Ammo < 2 {
		return false
	}
	if g.countBeams(entity.ProjectileSecondary) >= maxSecondaryBeams {
		return false
	}

	beamX := g.cannon.Position.X + g.cannon.Size.Dx() - 4
	beamY := g.cannon.Position.Y - 6
	beam := entity.NewTypedProjectile(beamX, beamY, 0, -21, image.Rect(0, 0, 4, 10), entity.ProjectileSecondary, 2, 45, 1)
	g.beams = append(g.beams, beam)
	g.cannon.Ammo -= 2
	g.secondaryCooldown = secondCooldownTick
	g.stats.ShotsFired++
	g.stats.SecondaryShots++
	return true
}

func (g *Game) clampCannon() {
	if g.cannon == nil {
		return
	}
	if g.cannon.Position.X < 0 {
		g.cannon.Position.X = 0
	}
	maxX := g.config.GameWidth - g.cannon.Size.Dx()
	if maxX >= 0 && g.cannon.Position.X > maxX {
		g.cannon.Position.X = maxX
	}
	if g.cannon.Position.Y < 0 {
		g.cannon.Position.Y = 0
	}
	maxY := g.config.WindowHeight - 50
	if maxY >= 0 && g.cannon.Position.Y > maxY {
		g.cannon.Position.Y = maxY
	}
}

func (g *Game) updateBeam() {
	activeBeams := make([]*entity.Sprite, 0, len(g.beams))
	for _, beam := range g.beams {
		if beam == nil || !beam.IsAlive() {
			continue
		}

		vy := beam.VY
		if vy == 0 {
			vy = -15
		}
		beam.Move(beam.VX, vy)

		if !beam.StepLifetime() {
			continue
		}

		// Secondary disruptor bolts can intercept incoming enemy bombs in flight.
		if beam.Kind == entity.ProjectileSecondary {
			for _, bomb := range g.bombs {
				if bomb != nil && bomb.IsAlive() && collide(beam, bomb) {
					bomb.Kill()
					g.stats.BombsIntercepted++
					g.score += 15
					if beam.Pierce > 0 {
						beam.Pierce--
					} else {
						beam.Kill()
						break
					}
				}
			}
		}

		if beam.IsAlive() &&
			beam.Position.Y+beam.Size.Dy() > 0 &&
			beam.Position.Y < g.config.WindowHeight &&
			beam.Position.X+beam.Size.Dx() >= 0 &&
			beam.Position.X <= g.config.GameWidth {
			activeBeams = append(activeBeams, beam)
		} else {
			beam.Kill()
		}
	}
	g.beams = activeBeams
}

func (g *Game) updateStories() {
	const storyDuration = 900

	for i := range g.aliens {
		if i >= len(g.alienData) || i >= len(g.storyTimer) {
			break
		}
		data := g.alienData[i]
		g.storyTimer[i]++

		switch g.storyState[i] {
		case 0:
			if g.storyTimer[i] > storyDuration {
				g.storyState[i] = 1
			}
			g.storyAlpha[i] = 1.0
		case 1:
			g.storyAlpha[i] -= 0.05
			if g.storyAlpha[i] <= 0 {
				g.storyAlpha[i] = 0
				g.storyState[i] = 2
				g.storyTimer[i] = 0
				totalOptions := len(data.Stories) + len(data.Family) + len(data.Friends)
				if totalOptions > 0 {
					g.infoCycles[i] = rand.Intn(totalOptions)
					g.storyIndices[i]++
				}
			}
		case 2:
			g.storyAlpha[i] += 0.05
			if g.storyAlpha[i] >= 1.0 {
				g.storyAlpha[i] = 1.0
				g.storyState[i] = 0
			}
		}
	}

	if len(g.aliens) > 7 && g.loop > 0 && g.loop%300 == 0 {
		totalPages := (len(g.aliens) + 6) / 7
		if totalPages > 1 {
			g.uiPage = (g.uiPage + 1) % totalPages
		}
	}
}

func (g *Game) finishGame(outcome GameOutcome) {
	if g.State() == StateGameOver {
		return
	}
	g.outcome = outcome
	g.gameOverText = g.generateEndingText(outcome)
	g.setState(StateGameOver)
}

func (g *Game) checkEndConditions() {
	if g.State() == StateGameOver {
		return
	}
	if len(g.aliens) > 0 {
		allDead := true
		for _, a := range g.aliens {
			if a != nil && a.IsAlive() {
				allDead = false
				break
			}
		}
		if allDead {
			logger.Info("Game Won!")
			g.finishGame(OutcomeVictory)
			return
		}
	}

	if g.cannon == nil || !g.cannon.IsAlive() {
		logger.Info("Game Lost - Cannon Destroyed")
		g.finishGame(OutcomeDefeat)
	}
}

func abs(x int) int {
	if x < 0 {
		return -x
	}
	return x
}

func sleepContext(ctx context.Context, d time.Duration) bool {
	if ctx == nil || ctx.Done() == nil {
		time.Sleep(d)
		return true
	}
	timer := time.NewTimer(d)
	defer timer.Stop()
	select {
	case <-ctx.Done():
		return false
	case <-timer.C:
		return true
	}
}
