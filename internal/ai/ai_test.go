package ai

import (
	"image"
	"testing"

	"invaders/internal/entity"
)

func testBounds() Bounds {
	return Bounds{MinX: 0, MaxX: 600, MinY: 0, MaxY: 540}
}

func TestEvaluateThreatTrajectoryAndPriority(t *testing.T) {
	bounds := testBounds()
	enemy := entity.NewAlien(300, 100, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)

	// Incoming beam moving straight toward enemy's center (X=310).
	directBeam := entity.NewTypedProjectile(309, 250, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)
	// Distant beam far to the right, not a threat.
	harmlessBeam := entity.NewTypedProjectile(500, 200, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)

	threat, ok := EvaluateThreat(enemy, []*entity.Sprite{harmlessBeam, directBeam}, 15, 25, bounds)
	if !ok {
		t.Fatal("expected trajectory threat to be detected for direct beam")
	}
	if threat.EvadeDir != -1 && threat.EvadeDir != 1 {
		t.Fatalf("unexpected evade dir: %d", threat.EvadeDir)
	}

	// Verify harmless beam alone triggers no evasion.
	if _, ok := EvaluateThreat(enemy, []*entity.Sprite{harmlessBeam}, 15, 25, bounds); ok {
		t.Fatal("expected no threat for beam far outside threat radius")
	}

	// Verify angled beam that crosses enemy's future position is detected while prioritizing soonest impact.
	angledCloser := entity.NewTypedProjectile(272, 220, 4, -12, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)
	// t = (114 - 224) / -12 = 9.16 frames -> predX = 273 + 4*9.16 = 309.6 -> hits enemy at 310!
	fartherBeam := entity.NewTypedProjectile(315, 450, 0, -12, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)

	threat, ok = EvaluateThreat(enemy, []*entity.Sprite{fartherBeam, angledCloser}, 12, 35, bounds)
	if !ok {
		t.Fatal("expected angled intersecting beam to be detected")
	}
	if threat.TimeToImpact > 12 {
		t.Fatalf("expected soonest threat (<12 frames), got %.2f", threat.TimeToImpact)
	}

	// Verify wall-aware evasion flips direction when enemy is pinned at left edge.
	leftPinned := entity.NewAlien(0, 100, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)
	edgeBeam := entity.NewTypedProjectile(12, 200, 0, -15, image.Rect(0, 0, 2, 8), entity.ProjectilePrimary, 1, 60, 0)
	threat, ok = EvaluateThreat(leftPinned, []*entity.Sprite{edgeBeam}, 15, 25, bounds)
	if !ok {
		t.Fatal("expected threat near left edge")
	}
	if threat.EvadeDir != 1 {
		t.Fatalf("expected wall-aware evasion right (+1) at left edge, got %d", threat.EvadeDir)
	}
}

func TestAllSevenPersonalitiesBehaviorAndBounds(t *testing.T) {
	bounds := testBounds()
	profiles := []EnemyPersonality{
		PersonalityAggressive,
		PersonalityDefensive,
		PersonalityChaotic,
		PersonalityHunter,
		PersonalityStalker,
		PersonalityBerserker,
		PersonalitySniper,
	}

	finalX := make(map[EnemyPersonality]int)
	finalY := make(map[EnemyPersonality]int)

	for _, p := range profiles {
		ctrl := NewEnemyAIWithSeed("Unit", p, 42)
		enemy := entity.NewAlien(200, 80, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)
		cannon := entity.NewCannon(420, 520, image.Rect(0, 0, 18, 13), image.Rect(0, 0, 16, 12))

		for tick := 0; tick < 120; tick++ {
			if tick%2 == 0 {
				cannon.Move(-2, 0)
			}
			ctrl.Update(enemy, cannon, nil, bounds)
			if enemy.Position.X < bounds.MinX || enemy.Position.X > bounds.MaxX-enemy.Size.Dx() {
				t.Fatalf("%s moved out of horizontal bounds: X=%d", p.String(), enemy.Position.X)
			}
			if enemy.Position.Y < bounds.MinY || enemy.Position.Y > bounds.MaxY-enemy.Size.Dy() {
				t.Fatalf("%s moved out of vertical bounds: Y=%d", p.String(), enemy.Position.Y)
			}
		}

		finalX[p] = enemy.Position.X
		finalY[p] = enemy.Position.Y
	}

	// Defensive must keep standoff instead of charging toward cannon X while Aggressive closes in.
	if finalY[PersonalityAggressive] <= finalY[PersonalityDefensive] {
		t.Errorf("expected Aggressive (Y=%d) to advance lower than Defensive (Y=%d)", finalY[PersonalityAggressive], finalY[PersonalityDefensive])
	}

	// Verify Sniper actually settles onto a stable anchor point instead of jittering randomly.
	sniperCtrl := NewEnemyAIWithSeed("Sniper", PersonalitySniper, 99)
	sniper := entity.NewAlien(300, 60, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)
	cannon := entity.NewCannon(100, 520, image.Rect(0, 0, 18, 13), image.Rect(0, 0, 16, 12))
	for i := 0; i < 60; i++ {
		sniperCtrl.Update(sniper, cannon, nil, bounds)
	}
	if !sniperCtrl.HasAnchor {
		t.Fatal("expected sniper to select a persistent tactical anchor")
	}

	// Verify Hunter tracks moving cannon velocity with predictive lead.
	hunterCtrl := NewEnemyAIWithSeed("Hunter", PersonalityHunter, 7)
	hunter := entity.NewAlien(200, 80, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)
	movingCannon := entity.NewCannon(200, 520, image.Rect(0, 0, 18, 13), image.Rect(0, 0, 16, 12))
	for i := 0; i < 10; i++ {
		movingCannon.Move(10, 0)
		hunterCtrl.Update(hunter, movingCannon, nil, bounds)
	}
	if hunterCtrl.CannonVX <= 0 {
		t.Fatalf("expected hunter to track positive CannonVX, got %d", hunterCtrl.CannonVX)
	}
}

func TestBotDodgeAndTargeting(t *testing.T) {
	bounds := testBounds()
	bot := NewBot()
	cannon := entity.NewCannon(300, 520, image.Rect(0, 0, 18, 13), image.Rect(0, 0, 16, 12))
	alien := entity.NewAlien(300, 80, image.Rect(0, 0, 20, 14), image.Rect(0, 0, 20, 14), image.Rect(0, 0, 16, 16), 100)

	// Threat directly above cannon moving down rapidly -> bot must dodge left or right.
	bomb := entity.NewTypedProjectile(306, 440, 0, 10, image.Rect(0, 0, 6, 9), entity.ProjectileEnemyBomb, 1, 100, 0)
	act := bot.DecideWithBounds(cannon, []*entity.Sprite{alien}, []*entity.Sprite{bomb}, nil, bounds)
	if act != ActionMoveLeft && act != ActionMoveRight {
		t.Fatalf("expected evasive movement for imminent bomb, got %v", act)
	}

	// Bomb already past cannon bottom should be ignored; aligned cannon should fire.
	passedBomb := entity.NewTypedProjectile(306, 560, 0, 10, image.Rect(0, 0, 6, 9), entity.ProjectileEnemyBomb, 1, 100, 0)
	act = bot.DecideWithBounds(cannon, []*entity.Sprite{alien}, []*entity.Sprite{passedBomb}, nil, bounds)
	if act != ActionShoot && act != ActionShootSecondary {
		t.Fatalf("expected firing action when aligned and bomb passed, got %v", act)
	}

	// Wall-aware dodge: cannon at left wall with bomb slightly right must move right or hold, never left into wall.
	wallCannon := entity.NewCannon(0, 520, image.Rect(0, 0, 18, 13), image.Rect(0, 0, 16, 12))
	wallBomb := entity.NewTypedProjectile(12, 460, 0, 10, image.Rect(0, 0, 6, 9), entity.ProjectileEnemyBomb, 1, 100, 0)
	act = bot.DecideWithBounds(wallCannon, []*entity.Sprite{alien}, []*entity.Sprite{wallBomb}, nil, bounds)
	if act == ActionMoveLeft {
		t.Fatal("bot attempted to dodge left out of arena bounds")
	}
}
