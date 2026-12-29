package game

import (
	"context"
	"image"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"invaders/internal/ai"
	"invaders/internal/entity"
	"invaders/internal/input"
	"invaders/internal/renderer"
)

func newHeadlessTestGame(t *testing.T) *Game {
	t.Helper()
	// Point working directory to repo root if running inside internal/game.
	origWD, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	repoRoot := filepath.Clean(filepath.Join(origWD, "../.."))
	if err := os.Chdir(repoRoot); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		_ = os.Chdir(origWD)
	})

	cfg := DefaultConfig()
	cfg.TerminalMode = renderer.TerminalHeadless
	g, err := New(cfg)
	if err != nil {
		t.Fatalf("failed to create headless game: %v", err)
	}
	t.Cleanup(g.Close)
	return g
}

func TestSpriteRectsFitSpriteSheet(t *testing.T) {
	f, err := os.Open("../../imgs/sprites.png")
	if err != nil {
		t.Fatalf("failed to open imgs/sprites.png: %v", err)
	}
	defer f.Close()

	img, err := png.Decode(f)
	if err != nil {
		t.Fatalf("failed to decode imgs/sprites.png: %v", err)
	}
	b := img.Bounds()

	rects := map[string]image.Rectangle{
		"CannonSprite":  CannonSprite,
		"CannonExplode": CannonExplode,
		"Alien1Sprite":  Alien1Sprite,
		"Alien1aSprite": Alien1aSprite,
		"Alien2Sprite":  Alien2Sprite,
		"Alien2aSprite": Alien2aSprite,
		"Alien3Sprite":  Alien3Sprite,
		"Alien3aSprite": Alien3aSprite,
		"AlienExplode":  AlienExplode,
		"BeamSprite":    BeamSprite,
		"BombSprite":    BombSprite,
	}
	for name, r := range rects {
		if r.Empty() || !r.In(b) {
			t.Errorf("%s (%v) does not fit cleanly inside sprite sheet bounds %v", name, r, b)
		}
	}
}

func TestBioLoadingAndAllSevenProfilesCoverage(t *testing.T) {
	aliens, err := loadBios("../../data/aliens.json")
	if err != nil {
		t.Fatalf("loadBios(data/aliens.json) failed: %v", err)
	}
	if len(aliens) != 22 {
		t.Fatalf("expected 22 aliens in data/aliens.json, got %d", len(aliens))
	}

	seenProfiles := make(map[ai.EnemyPersonality]int)
	for _, a := range aliens {
		if a.Name == "" || a.Bio == "" {
			t.Errorf("alien missing name or bio: %+v", a)
		}
		p := mapPersonality(a.Personality)
		seenProfiles[p]++
	}

	allProfiles := []ai.EnemyPersonality{
		ai.PersonalityAggressive,
		ai.PersonalityDefensive,
		ai.PersonalityChaotic,
		ai.PersonalityHunter,
		ai.PersonalityStalker,
		ai.PersonalityBerserker,
		ai.PersonalitySniper,
	}
	for _, p := range allProfiles {
		if seenProfiles[p] == 0 {
			t.Errorf("profile %s never mapped from data/aliens.json (distribution: %v)", p.String(), seenProfiles)
		}
	}

	// Verify AI_EXPLAINED.md canonical trait labels map directly.
	docTraits := map[string]ai.EnemyPersonality{
		"Combatant":     ai.PersonalityAggressive,
		"Hostile":       ai.PersonalityAggressive,
		"Cautious":      ai.PersonalityDefensive,
		"Anxious":       ai.PersonalityDefensive,
		"Unpredictable": ai.PersonalityChaotic,
		"Tracker":       ai.PersonalityHunter,
		"Observer":      ai.PersonalityStalker,
		"Vanguard":      ai.PersonalityBerserker,
		"Precisionist":  ai.PersonalitySniper,
	}
	for trait, want := range docTraits {
		if got := mapPersonality(trait); got != want {
			t.Errorf("mapPersonality(%q) = %s, want %s", trait, got.String(), want.String())
		}
	}

	// Missing and malformed files must fail cleanly without crashing; empty JSON must be rejected.
	if _, err := loadBios(filepath.Join(t.TempDir(), "nonexistent.json")); err == nil {
		t.Fatal("expected error for missing bios file")
	}

	badFile := filepath.Join(t.TempDir(), "bad.json")
	if err := os.WriteFile(badFile, []byte("{broken json"), 0644); err != nil {
		t.Fatal(err)
	}
	if _, err := loadBios(badFile); err == nil {
		t.Fatal("expected error for malformed bios JSON")
	}

	emptyFile := filepath.Join(t.TempDir(), "empty.json")
	if err := os.WriteFile(emptyFile, []byte("[]"), 0644); err != nil {
		t.Fatal(err)
	}
	if _, err := loadBios(emptyFile); err == nil {
		t.Fatal("expected error for empty bios array")
	}
}

func TestPlayerMovementAndBoundaries(t *testing.T) {
	g := newHeadlessTestGame(t)
	g.initEntitiesWithSeed(3, 1)

	startPos := g.cannon.Position
	g.input.PushKey(input.KeyLeft)
	g.Step()
	if g.cannon.Position.X != startPos.X-10 {
		t.Fatalf("expected cannon X=%d after KeyLeft, got %d", startPos.X-10, g.cannon.Position.X)
	}

	g.input.PushKey(input.KeyUp)
	g.Step()
	if g.cannon.Position.Y != startPos.Y-10 {
		t.Fatalf("expected cannon Y=%d after KeyUp, got %d", startPos.Y-10, g.cannon.Position.Y)
	}

	// Clamp at left and top edges.
	g.cannon.Position = image.Pt(0, 0)
	g.input.PushKey(input.KeyLeft)
	g.Step()
	g.input.PushKey(input.KeyUp)
	g.Step()
	if g.cannon.Position.X != 0 || g.cannon.Position.Y != 0 {
		t.Fatalf("expected cannon clamped at (0,0), got %v", g.cannon.Position)
	}

	// Clamp at right and bottom edges.
	maxX := g.config.GameWidth - g.cannon.Size.Dx()
	maxY := g.config.WindowHeight - 50
	g.cannon.Position = image.Pt(maxX, maxY)
	g.input.PushKey(input.KeyRight)
	g.Step()
	g.input.PushKey(input.KeyDown)
	g.Step()
	if g.cannon.Position.X != maxX || g.cannon.Position.Y != maxY {
		t.Fatalf("expected cannon clamped at (%d,%d), got %v", maxX, maxY, g.cannon.Position)
	}
}

func TestDualProjectilesCooldownsInterceptionAndCleanup(t *testing.T) {
	g := newHeadlessTestGame(t)
	g.initEntitiesWithSeed(1, 2)
	// Position alien far away so it doesn't interfere.
	g.aliens[0].Position = image.Pt(10, 10)

	// Primary launcher (Q)
	g.input.PushKey(input.KeyShootLeft)
	g.Step()
	if len(g.beams) != 1 || g.beams[0].Kind != entity.ProjectilePrimary {
		t.Fatalf("expected 1 primary beam, got %+v", g.beams)
	}
	if g.cannon.Ammo != 99 {
		t.Fatalf("expected ammo 99 after primary shot, got %d", g.cannon.Ammo)
	}

	// Primary cooldown must block immediate next-frame shot while allowing independent Secondary (E).
	g.input.PushKey(input.KeyShootLeft)
	g.Step()
	if g.stats.PrimaryShots != 1 {
		t.Fatalf("expected primary cooldown to block rapid double shot, got PrimaryShots=%d", g.stats.PrimaryShots)
	}

	g.input.PushKey(input.KeyShootRight)
	g.Step()
	if g.stats.SecondaryShots != 1 {
		t.Fatalf("expected independent secondary shot to fire while primary on cooldown")
	}
	if g.cannon.Ammo != 97 {
		t.Fatalf("expected ammo 97 after secondary shot (-2), got %d", g.cannon.Ammo)
	}

	// Verify secondary disruptor bolt intercepts incoming enemy bomb mid-air.
	g.beams = nil
	g.bombs = nil
	g.secondaryCooldown = 0
	bomb := entity.NewTypedProjectile(g.cannon.Position.X+g.cannon.Size.Dx()-4, g.cannon.Position.Y-20, 0, 2, BombSprite, entity.ProjectileEnemyBomb, 1, 100, 0)
	g.bombs = append(g.bombs, bomb)
	g.input.PushKey(input.KeyShootRight)
	g.Step()
	if g.stats.BombsIntercepted != 1 {
		t.Fatalf("expected secondary bolt to intercept enemy bomb, BombsIntercepted=%d", g.stats.BombsIntercepted)
	}

	// Verify out-of-bounds projectiles are compacted from both beams and bombs (no memory leak).
	g.beams = []*entity.Sprite{
		entity.NewTypedProjectile(100, -5, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0),
	}
	g.bombs = []*entity.Sprite{
		entity.NewTypedProjectile(100, g.config.WindowHeight+10, 0, 10, BombSprite, entity.ProjectileEnemyBomb, 1, 100, 0),
	}
	g.updateBombs()
	g.updateBeam()
	if len(g.beams) != 0 || len(g.bombs) != 0 {
		t.Fatalf("expected out-of-bounds projectiles compacted, got beams=%d bombs=%d", len(g.beams), len(g.bombs))
	}
}

func TestShieldsAbsorptionDegradationAndDefeat(t *testing.T) {
	g := newHeadlessTestGame(t)
	g.initEntitiesWithSeed(1, 3)
	g.aliens[0].Position = image.Pt(20, 20)

	if g.Shields() != 3 {
		t.Fatalf("expected 3 initial shields, got %d", g.Shields())
	}

	// Drop 3 bombs onto cannon, letting shield cooldown clear between hits.
	for hit := 1; hit <= 3; hit++ {
		g.shieldCooldown = 0
		bomb := entity.NewTypedProjectile(g.cannon.Position.X+4, g.cannon.Position.Y-2, 0, 5, BombSprite, entity.ProjectileEnemyBomb, 1, 50, 0)
		g.bombs = []*entity.Sprite{bomb}
		g.updateBombs()
		if g.Shields() != 3-hit {
			t.Fatalf("after hit %d: shields=%d, want %d", hit, g.Shields(), 3-hit)
		}
		if !g.cannon.IsAlive() || g.State() != StatePlaying {
			t.Fatalf("cannon should survive while shields absorb hit %d", hit)
		}
	}

	// 4th hit with 0 shields destroys cannon and generates Defeat narrative with real stats.
	g.shieldCooldown = 0
	lethalBomb := entity.NewTypedProjectile(g.cannon.Position.X+4, g.cannon.Position.Y-2, 0, 5, BombSprite, entity.ProjectileEnemyBomb, 1, 50, 0)
	g.bombs = []*entity.Sprite{lethalBomb}
	g.updateBombs()

	if g.cannon.IsAlive() || g.State() != StateGameOver {
		t.Fatalf("expected cannon destroyed and StateGameOver, got alive=%v state=%v", g.cannon.IsAlive(), g.State())
	}
	text := g.GameOverText()
	if !strings.Contains(text, "DEFEAT.") || !strings.Contains(text, "DAMAGE TAKEN: 4") || !strings.Contains(text, g.alienData[0].Name) {
		t.Fatalf("unexpected defeat narrative:\n%s", text)
	}
}

func TestEnemyEvadesIncomingBeamAndEliminationNarrative(t *testing.T) {
	g := newHeadlessTestGame(t)
	g.initEntitiesWithSeed(1, 5)

	// Force Defensive AI to ensure active trajectory evasion.
	alien := g.aliens[0]
	alien.Position = image.Pt(300, 100)
	g.alienAI[alien] = ai.NewEnemyAIWithSeed(alien.Name, ai.PersonalityDefensive, 5)

	beam := entity.NewTypedProjectile(309, 200, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)
	g.beams = []*entity.Sprite{beam}

	startX := alien.Position.X
	g.Step()
	if alien.Position.X == startX {
		t.Fatal("expected defensive alien to evade incoming projectile trajectory")
	}

	// Now test direct hit elimination and Victory narrative formatting (no Sprintf EXTRA bugs!).
	// Use a stationary/non-evading setup so the beam hits cleanly on collision check.
	g.alienAI[alien] = ai.NewEnemyAIWithSeed(alien.Name, ai.PersonalityAggressive, 5)
	alien.Position = image.Pt(300, 100)
	hitBeam := entity.NewTypedProjectile(308, 104, 0, -15, image.Rect(0, 0, 10, 10), entity.ProjectilePrimary, 1, 60, 0)
	g.beams = []*entity.Sprite{hitBeam}
	g.stats.ShotsFired = 1
	g.updateAliens()
	g.checkEndConditions()

	if alien.IsAlive() || g.State() != StateGameOver {
		t.Fatalf("expected alien eliminated and victory state, alive=%v state=%v", alien.IsAlive(), g.State())
	}
	text := g.GameOverText()
	if strings.Contains(text, "EXTRA") {
		t.Fatalf("narrative contains fmt.Sprintf EXTRA artifact:\n%s", text)
	}
	if !strings.Contains(text, "VICTORY") || !strings.Contains(text, "ELIMINATED: 1") || !strings.Contains(text, "SURVIVING: 0") {
		t.Fatalf("unexpected victory narrative:\n%s", text)
	}
}

func TestPauseResumeConfirmQuitAndModeToggle(t *testing.T) {
	g := newHeadlessTestGame(t)
	g.initEntitiesWithSeed(2, 11)

	// Toggle AI mode cleanly during play.
	g.input.PushKey(input.KeyToggleAI)
	g.Step()
	if g.Mode() != ModeAIBattle {
		t.Fatalf("expected ModeAIBattle after KeyToggleAI, got %v", g.Mode())
	}

	// Verify AI pilot stays inside bounds when dodging at edge.
	g.cannon.Position = image.Pt(0, g.config.WindowHeight-50)
	g.bombs = []*entity.Sprite{
		entity.NewTypedProjectile(12, g.cannon.Position.Y-40, 0, 10, BombSprite, entity.ProjectileEnemyBomb, 1, 50, 0),
	}
	g.Step()
	if g.cannon.Position.X < 0 || g.cannon.Position.X > g.config.GameWidth-g.cannon.Size.Dx() {
		t.Fatalf("AI cannon escaped bounds: %v", g.cannon.Position)
	}

	// Toggle back to Single Player.
	g.input.PushKey(input.KeyToggleAI)
	g.Step()
	if g.Mode() != ModeSinglePlayer {
		t.Fatalf("expected ModeSinglePlayer after second KeyToggleAI, got %v", g.Mode())
	}

	// Pause -> gameplay updates must freeze -> Resume restores updates.
	g.input.PushKey(input.KeyPause)
	g.Step()
	if g.State() != StatePaused {
		t.Fatalf("expected StatePaused, got %v", g.State())
	}
	framesPaused := g.stats.ActiveFrames
	posBefore := g.aliens[0].Position
	g.Step()
	if g.stats.ActiveFrames != framesPaused || g.aliens[0].Position != posBefore {
		t.Fatal("expected gameplay updates to freeze while paused")
	}

	// Cancel quit from ConfirmQuit restores previous state.
	g.input.PushKey(input.KeyQuit)
	g.Step()
	if g.State() != StateConfirmQuit {
		t.Fatalf("expected StateConfirmQuit, got %v", g.State())
	}
	g.input.PushKey(input.KeySpace)
	g.Step()
	if g.State() != StatePaused {
		t.Fatalf("expected canceling ConfirmQuit to return to StatePaused, got %v", g.State())
	}

	// Confirm quit (C -> C) generates OutcomeAborted narrative.
	g.input.PushKey(input.KeyQuit)
	g.Step()
	g.input.PushKey(input.KeyQuit)
	g.Step()
	if g.State() != StateGameOver || g.outcome != OutcomeAborted || g.GameOverText() == "" {
		t.Fatalf("expected non-empty aborted game over narrative, state=%v outcome=%v text=%q", g.State(), g.outcome, g.GameOverText())
	}
}

func TestRunContextEndToEndFlow(t *testing.T) {
	g := newHeadlessTestGame(t)

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	done := make(chan struct{})
	go func() {
		g.RunContext(ctx)
		close(done)
	}()

	waitForState := func(want State) {
		t.Helper()
		deadline := time.Now().Add(3 * time.Second)
		for time.Now().Before(deadline) {
			if g.State() == want {
				return
			}
			time.Sleep(10 * time.Millisecond)
		}
		t.Fatalf("timed out waiting for state %v (current=%v)", want, g.State())
	}

	waitForState(StateMenu)
	g.input.PushKey(input.KeyEnter) // Start -> Selection

	waitForState(StateSelectCount)
	g.input.PushKey(input.KeyLeft)  // Count 7 -> 6
	g.input.PushKey(input.KeyEnter) // Confirm -> Loading -> Playing

	waitForState(StatePlaying)
	g.input.PushKey(input.KeyShootLeft) // Shoot during play
	g.input.PushKey(input.KeyPause)     // Pause

	waitForState(StatePaused)
	g.input.PushKey(input.KeyQuit) // Enter ConfirmQuit from Pause

	waitForState(StateConfirmQuit)
	g.input.PushKey(input.KeyQuit) // Confirm quit -> GameOver

	waitForState(StateGameOver)
	g.input.PushKey(input.KeyEnter) // Exit GameOver

	<-done
	if g.State() != StateGameOver {
		t.Fatalf("expected RunContext to conclude at StateGameOver, got %v", g.State())
	}
	if !strings.Contains(g.GameOverText(), "ENGAGEMENT ABORTED") {
		t.Fatalf("expected aborted summary text, got:\n%s", g.GameOverText())
	}
}
