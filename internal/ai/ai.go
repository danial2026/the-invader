package ai

import (
	"math"
	"math/rand"
	"time"

	"invaders/internal/entity"
	"invaders/internal/logger"
)

// Bounds defines the rectangular playfield limits for movement clamping.
type Bounds struct {
	MinX int
	MaxX int
	MinY int
	MaxY int
}

// Action represents an autonomous pilot control decision for a single update tick.
type Action int

const (
	ActionNone Action = iota
	ActionMoveLeft
	ActionMoveRight
	ActionShoot
	ActionMoveUp
	ActionMoveDown
	ActionShootSecondary
)

// Controller decides the autonomous pilot's next action from the current world state.
type Controller interface {
	Decide(cannon *entity.Sprite, aliens []*entity.Sprite, bombs []*entity.Sprite, beams []*entity.Sprite) Action
}

// Bot implements the deterministic autonomous pilot.
type Bot struct {
	lastShot          int
	lastSecondaryShot int
	minShotGap        int
	secondaryShotGap  int
}

// NewBot creates an autonomous pilot with stabilized firing cadence.
func NewBot() *Bot {
	logger.Info("INIT: AI - Player bot created")
	return &Bot{
		lastShot:          10,
		lastSecondaryShot: 20,
		minShotGap:        6,
		secondaryShotGap:  18,
	}
}

// Decide evaluates threats and targets using default arena bounds (600x550).
func (b *Bot) Decide(cannon *entity.Sprite, aliens []*entity.Sprite, bombs []*entity.Sprite, beams []*entity.Sprite) Action {
	return b.DecideWithBounds(cannon, aliens, bombs, beams, Bounds{MinX: 0, MaxX: 600, MinY: 0, MaxY: 550})
}

// DecideWithBounds evaluates incoming threats, collision hazards, and target alignment within bounds.
func (b *Bot) DecideWithBounds(cannon *entity.Sprite, aliens []*entity.Sprite, bombs []*entity.Sprite, beams []*entity.Sprite, bounds Bounds) Action {
	if cannon == nil || !cannon.IsAlive() {
		return ActionNone
	}

	b.lastShot++
	b.lastSecondaryShot++

	if action := b.dodgeThreats(cannon, aliens, bombs, bounds); action != ActionNone {
		return action
	}

	// Keep cannon near the defensive baseline if pushed out of position.
	baselineY := bounds.MaxY - cannon.Size.Dy()
	if baselineY > bounds.MinY && cannon.Position.Y < baselineY-10 {
		return ActionMoveDown
	}

	target := b.selectTarget(cannon, aliens)
	if target == nil {
		return ActionNone
	}

	cannonCenterX := cannon.Position.X + cannon.Size.Dx()/2
	targetCenterX := target.Position.X + target.Size.Dx()/2

	// If an enemy bomb is directly above the cannon line and secondary bolt is ready, intercept it.
	if b.hasInterceptableBomb(cannon, bombs) && b.lastSecondaryShot >= b.secondaryShotGap && cannon.Ammo >= 2 {
		b.lastSecondaryShot = 0
		return ActionShootSecondary
	}

	if abs(targetCenterX-cannonCenterX) <= 8 && cannon.Ammo > 0 {
		if b.lastSecondaryShot >= b.secondaryShotGap && cannon.Ammo >= 6 && len(beams) < 5 && b.lastShot >= b.minShotGap {
			b.lastSecondaryShot = 0
			b.lastShot = 0
			return ActionShootSecondary
		}
		if len(beams) < 4 && b.lastShot >= b.minShotGap {
			b.lastShot = 0
			return ActionShoot
		}
	}

	if targetCenterX < cannonCenterX-3 && cannon.Position.X > bounds.MinX {
		return ActionMoveLeft
	}
	if targetCenterX > cannonCenterX+3 && cannon.Position.X+cannon.Size.Dx() < bounds.MaxX {
		return ActionMoveRight
	}

	return ActionNone
}

func (b *Bot) hasInterceptableBomb(cannon *entity.Sprite, bombs []*entity.Sprite) bool {
	cannonCenterX := cannon.Position.X + cannon.Size.Dx()/2
	for _, bomb := range bombs {
		if bomb == nil || !bomb.IsAlive() {
			continue
		}
		if bomb.Position.Y >= cannon.Position.Y {
			continue
		}
		bombCenterX := bomb.Position.X + bomb.Size.Dx()/2
		if abs(bombCenterX-cannonCenterX) <= 10 && cannon.Position.Y-bomb.Position.Y <= 220 {
			return true
		}
	}
	return false
}

func (b *Bot) dodgeThreats(cannon *entity.Sprite, aliens []*entity.Sprite, bombs []*entity.Sprite, bounds Bounds) Action {
	cannonCenterX := float64(cannon.Position.X) + float64(cannon.Size.Dx())/2.0
	cannonCenterY := float64(cannon.Position.Y) + float64(cannon.Size.Dy())/2.0
	cannonHalfW := float64(cannon.Size.Dx()) / 2.0

	bestTime := math.MaxFloat64
	bestPredX := 0.0
	found := false

	for _, bomb := range bombs {
		if bomb == nil || !bomb.IsAlive() {
			continue
		}
		// Ignore projectiles already past the cannon bottom.
		if bomb.Position.Y > cannon.Position.Y+cannon.Size.Dy() {
			continue
		}
		vy := bomb.VY
		if vy <= 0 {
			vy = 10
		}
		bombCenterX := float64(bomb.Position.X) + float64(bomb.Size.Dx())/2.0
		bombCenterY := float64(bomb.Position.Y) + float64(bomb.Size.Dy())/2.0
		t := (cannonCenterY - bombCenterY) / float64(vy)
		if t < 0 {
			t = 0
		}
		if t > 14 {
			continue
		}
		predX := bombCenterX + float64(bomb.VX)*t
		dangerRadius := cannonHalfW + float64(bomb.Size.Dx())/2.0 + 18.0
		if math.Abs(predX-cannonCenterX) <= dangerRadius && t < bestTime {
			bestTime = t
			bestPredX = predX
			found = true
		}
	}

	// Also avoid diving aliens close to the cannon's horizontal lane.
	if !found {
		for _, alien := range aliens {
			if alien == nil || !alien.IsAlive() {
				continue
			}
			dy := cannon.Position.Y - (alien.Position.Y + alien.Size.Dy())
			if dy > 45 || dy < -alien.Size.Dy() {
				continue
			}
			alienCenterX := float64(alien.Position.X) + float64(alien.Size.Dx())/2.0
			if math.Abs(alienCenterX-cannonCenterX) < cannonHalfW+float64(alien.Size.Dx())/2.0+16.0 {
				bestPredX = alienCenterX
				found = true
				break
			}
		}
	}

	if !found {
		return ActionNone
	}

	return chooseHorizontalEvasion(cannon.Position.X, cannon.Size.Dx(), cannonCenterX, bestPredX, 10, bounds)
}

func chooseHorizontalEvasion(posX, width int, centerX, threatX float64, step int, bounds Bounds) Action {
	canLeft := posX-step >= bounds.MinX
	canRight := posX+width+step <= bounds.MaxX

	preferLeft := threatX >= centerX
	if preferLeft {
		if canLeft {
			return ActionMoveLeft
		}
		if canRight {
			return ActionMoveRight
		}
		return ActionNone
	}
	if canRight {
		return ActionMoveRight
	}
	if canLeft {
		return ActionMoveLeft
	}
	return ActionNone
}

func (b *Bot) selectTarget(cannon *entity.Sprite, aliens []*entity.Sprite) *entity.Sprite {
	cannonCenterX := cannon.Position.X + cannon.Size.Dx()/2
	var best *entity.Sprite
	bestScore := math.MaxFloat64

	for _, alien := range aliens {
		if alien == nil || !alien.IsAlive() {
			continue
		}
		alienCenterX := alien.Position.X + alien.Size.Dx()/2
		horizDist := math.Abs(float64(alienCenterX - cannonCenterX))
		// Favor horizontally close aliens while prioritizing lower (closer-to-cannon) threats.
		score := horizDist - float64(alien.Position.Y)*0.25
		if score < bestScore {
			bestScore = score
			best = alien
		}
	}
	return best
}

// EnemyPersonality identifies one of the seven tactical enemy behavior profiles.
type EnemyPersonality int

const (
	PersonalityAggressive EnemyPersonality = iota
	PersonalityDefensive
	PersonalityChaotic
	PersonalityHunter
	PersonalityStalker
	PersonalityBerserker
	PersonalitySniper
)

// String returns the canonical display name of the enemy personality.
func (p EnemyPersonality) String() string {
	switch p {
	case PersonalityAggressive:
		return "Aggressive"
	case PersonalityDefensive:
		return "Defensive"
	case PersonalityChaotic:
		return "Chaotic"
	case PersonalityHunter:
		return "Hunter"
	case PersonalityStalker:
		return "Stalker"
	case PersonalityBerserker:
		return "Berserker"
	case PersonalitySniper:
		return "Sniper"
	default:
		return "Unknown"
	}
}

// ThreatAssessment describes the highest-priority incoming projectile trajectory threat.
type ThreatAssessment struct {
	TimeToImpact float64
	PredictedX   float64
	EvadeDir     int // -1 (left) or +1 (right)
}

// EvaluateThreat predicts whether any active incoming projectile will intersect the enemy's
// threat radius within lookaheadFrames and returns the soonest threat and optimal evasion direction.
func EvaluateThreat(enemy *entity.Sprite, beams []*entity.Sprite, threatRadius, lookaheadFrames int, bounds Bounds) (ThreatAssessment, bool) {
	if enemy == nil || !enemy.IsAlive() || len(beams) == 0 {
		return ThreatAssessment{}, false
	}

	enemyCenterX := float64(enemy.Position.X) + float64(enemy.Size.Dx())/2.0
	enemyCenterY := float64(enemy.Position.Y) + float64(enemy.Size.Dy())/2.0
	enemyHalfW := float64(enemy.Size.Dx()) / 2.0
	enemyBottom := float64(enemy.Position.Y + enemy.Size.Dy())

	var best ThreatAssessment
	best.TimeToImpact = math.MaxFloat64
	found := false

	for _, beam := range beams {
		if beam == nil || !beam.IsAlive() {
			continue
		}
		vy := beam.VY
		if vy == 0 {
			vy = -15
		}
		// Only evaluate upward-moving player projectiles approaching from below or intersecting.
		if vy >= 0 {
			continue
		}
		beamCenterX := float64(beam.Position.X) + float64(beam.Size.Dx())/2.0
		beamCenterY := float64(beam.Position.Y) + float64(beam.Size.Dy())/2.0
		if beamCenterY < float64(enemy.Position.Y) {
			continue
		}

		t := (enemyBottom - beamCenterY) / float64(vy)
		if t < 0 {
			// Beam already overlapping vertical extent; compute time to center.
			t = (enemyCenterY - beamCenterY) / float64(vy)
			if t < 0 {
				t = 0
			}
		}
		if t > float64(lookaheadFrames) {
			continue
		}

		predX := beamCenterX + float64(beam.VX)*t
		dangerHalfW := enemyHalfW + float64(beam.Size.Dx())/2.0 + float64(threatRadius)
		if math.Abs(predX-enemyCenterX) <= dangerHalfW && t < best.TimeToImpact {
			evadeDir := -1
			if predX < enemyCenterX {
				evadeDir = 1
			}
			// Reverse evasion direction if the chosen side is blocked by the arena wall.
			if evadeDir < 0 && enemy.Position.X <= bounds.MinX+4 && enemy.Position.X+enemy.Size.Dx()+4 < bounds.MaxX {
				evadeDir = 1
			} else if evadeDir > 0 && enemy.Position.X+enemy.Size.Dx() >= bounds.MaxX-4 && enemy.Position.X-4 > bounds.MinX {
				evadeDir = -1
			}

			best = ThreatAssessment{
				TimeToImpact: t,
				PredictedX:   predX,
				EvadeDir:     evadeDir,
			}
			found = true
		}
	}

	return best, found
}

// EnemyAI drives movement, trajectory evasion, and firing decisions for a single enemy entity.
type EnemyAI struct {
	Name          string
	Personality   EnemyPersonality
	Speed         int
	ShootRate     float64
	Target        *entity.Sprite
	Direction     int
	MoveTimer     int
	VerticalSpeed int
	ThreatRadius  int
	Lookahead     int

	AnchorX          int
	HasAnchor        bool
	Phase            float64
	LastCannonX      int
	CannonVX         int
	HasTrackedCannon bool
	Evading          bool
	EvasionCount     int

	rng *rand.Rand
}

// NewEnemyAI creates a personality-configured AI controller for an enemy.
func NewEnemyAI(name string, personality EnemyPersonality) *EnemyAI {
	return NewEnemyAIWithSeed(name, personality, time.Now().UnixNano())
}

// NewEnemyAIWithSeed creates a deterministic AI controller using the provided random seed.
func NewEnemyAIWithSeed(name string, personality EnemyPersonality, seed int64) *EnemyAI {
	rng := rand.New(rand.NewSource(seed))
	speed := 3
	shootRate := 0.005
	threatRadius := 12
	lookahead := 20

	switch personality {
	case PersonalityAggressive:
		speed = 5
		shootRate = 0.03
		threatRadius = 6
		lookahead = 14
	case PersonalityDefensive:
		speed = 2
		shootRate = 0.011
		threatRadius = 26
		lookahead = 32
	case PersonalityChaotic:
		speed = 4
		shootRate = 0.02
		threatRadius = 14
		lookahead = 20
	case PersonalityHunter:
		speed = 4
		shootRate = 0.02
		threatRadius = 12
		lookahead = 22
	case PersonalityStalker:
		speed = 1
		shootRate = 0.02
		threatRadius = 10
		lookahead = 18
	case PersonalityBerserker:
		speed = 6
		shootRate = 0.038
		threatRadius = 5
		lookahead = 12
	case PersonalitySniper:
		speed = 2
		shootRate = 0.012
		threatRadius = 18
		lookahead = 28
	}

	logger.Info("CREATE: AI Controller - %s (Personality: %s)", name, personality.String())

	return &EnemyAI{
		Name:         name,
		Personality:  personality,
		Speed:        speed,
		ShootRate:    shootRate,
		Direction:    1,
		MoveTimer:    rng.Intn(30) + 10,
		ThreatRadius: threatRadius,
		Lookahead:    lookahead,
		rng:          rng,
	}
}

// Update advances one AI tick for enemy, returning true if the enemy decides to fire.
func (e *EnemyAI) Update(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) bool {
	if enemy == nil || !enemy.IsAlive() {
		return false
	}

	e.MoveTimer--
	e.Evading = false

	// Track player velocity for predictive profiles (Hunter).
	if cannon != nil && cannon.IsAlive() {
		if e.HasTrackedCannon {
			vx := cannon.Position.X - e.LastCannonX
			if vx > 15 {
				vx = 15
			} else if vx < -15 {
				vx = -15
			}
			e.CannonVX = vx
		}
		e.LastCannonX = cannon.Position.X
		e.HasTrackedCannon = true
	}

	switch e.Personality {
	case PersonalityAggressive:
		e.moveAggressive(enemy, cannon, beams, bounds)
	case PersonalityDefensive:
		e.moveDefensive(enemy, cannon, beams, bounds)
	case PersonalityChaotic:
		e.moveChaotic(enemy, beams, bounds)
	case PersonalityHunter:
		e.moveHunter(enemy, cannon, beams, bounds)
	case PersonalityStalker:
		e.moveStalker(enemy, cannon, beams, bounds)
	case PersonalityBerserker:
		e.moveBerserker(enemy, beams, bounds)
	case PersonalitySniper:
		e.moveSniper(enemy, cannon, beams, bounds)
	}

	e.checkBounds(enemy, bounds)

	shootChance := e.ShootRate
	if cannon != nil && cannon.IsAlive() {
		dx := abs((cannon.Position.X + cannon.Size.Dx()/2) - (enemy.Position.X + enemy.Size.Dx()/2))
		switch e.Personality {
		case PersonalitySniper:
			if dx <= 35 {
				shootChance *= 3.0
			} else {
				shootChance *= 0.4
			}
		case PersonalityStalker:
			if dx <= 15 {
				shootChance *= 2.5
			}
		case PersonalityHunter:
			if dx <= 30 {
				shootChance *= 1.6
			}
		}
	}

	return e.rng.Float64() < shootChance
}

func (e *EnemyAI) tryEvade(enemy *entity.Sprite, beams []*entity.Sprite, bounds Bounds, mult int) bool {
	threat, ok := EvaluateThreat(enemy, beams, e.ThreatRadius, e.Lookahead, bounds)
	if !ok {
		return false
	}
	step := maxInt(2, e.Speed*mult)
	enemy.Move(threat.EvadeDir*step, 0)
	e.Evading = true
	e.EvasionCount++
	return true
}

func (e *EnemyAI) moveAggressive(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 1) {
		return
	}
	if cannon != nil {
		dx := cannon.Position.X - enemy.Position.X
		step := e.Speed
		if abs(dx) < 20 {
			step = 1
		}
		if dx > 10 {
			enemy.Move(step, 0)
		} else if dx < -10 {
			enemy.Move(-step, 0)
		}
	}
	maxDiveY := bounds.MinY + (bounds.MaxY-bounds.MinY)*2/3
	if e.MoveTimer <= 0 && enemy.Position.Y < maxDiveY {
		enemy.Move(0, 15)
		e.MoveTimer = 40
	}
}

func (e *EnemyAI) moveDefensive(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 3) {
		return
	}

	if cannon != nil {
		dist := abs(enemy.Position.X - cannon.Position.X)
		if dist < 55 {
			if enemy.Position.X <= cannon.Position.X {
				enemy.Move(-e.Speed*2, 0)
			} else {
				enemy.Move(e.Speed*2, 0)
			}
		} else {
			center := bounds.MinX + (bounds.MaxX-bounds.MinX-enemy.Size.Dx())/2
			if enemy.Position.X < center-4 {
				enemy.Move(1, 0)
			} else if enemy.Position.X > center+4 {
				enemy.Move(-1, 0)
			}
		}
	}

	// Maintain a safe elevated standoff altitude.
	if enemy.Position.Y > bounds.MinY+160 {
		enemy.Move(0, -1)
	}
}

func (e *EnemyAI) moveChaotic(enemy *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 2) {
		if e.rng.Float64() < 0.35 {
			enemy.Move(0, []int{-6, 6}[e.rng.Intn(2)])
		}
		return
	}

	if e.MoveTimer <= 0 {
		e.Direction = []int{-1, 1}[e.rng.Intn(2)]
		e.VerticalSpeed = []int{-2, 0, 2}[e.rng.Intn(3)]
		e.MoveTimer = e.rng.Intn(20) + 5
		if e.rng.Float64() < 0.3 {
			enemy.Move(0, []int{-15, 15}[e.rng.Intn(2)])
		}
	}
	enemy.Move(e.Speed*e.Direction, e.VerticalSpeed)
}

func (e *EnemyAI) moveHunter(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 2) {
		return
	}

	if cannon != nil {
		// Predictive lead-tracking: intercept where the player cannon is moving.
		leadX := cannon.Position.X + e.CannonVX*6
		if leadX < bounds.MinX {
			leadX = bounds.MinX
		}
		if leadX > bounds.MaxX-enemy.Size.Dx() {
			leadX = bounds.MaxX - enemy.Size.Dx()
		}

		dx := leadX - enemy.Position.X
		if abs(dx) > 6 {
			if dx > 0 {
				enemy.Move(e.Speed, 0)
			} else {
				enemy.Move(-e.Speed, 0)
			}
		}
	}
}

func (e *EnemyAI) moveStalker(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 2) {
		return
	}

	if cannon != nil {
		dx := cannon.Position.X - enemy.Position.X
		if abs(dx) < 10 {
			// Pause and stabilize aim before firing.
			e.MoveTimer = 20
		} else if e.MoveTimer <= 0 {
			if dx > 0 {
				enemy.Move(e.Speed, 0)
			} else {
				enemy.Move(-e.Speed, 0)
			}
			if enemy.Position.Y < cannon.Position.Y-160 && e.rng.Float64() < 0.15 {
				enemy.Move(0, 1)
			}
		}
	}
}

func (e *EnemyAI) moveBerserker(enemy *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 1) {
		return
	}

	e.Phase += 0.18
	dy := int(math.Round(math.Sin(e.Phase) * 3.0))
	enemy.Move(e.Speed*e.Direction, dy)

	maxX := bounds.MaxX - enemy.Size.Dx()
	if enemy.Position.X <= bounds.MinX {
		enemy.Position.X = bounds.MinX
		e.Direction = 1
		enemy.Move(0, 18)
	} else if enemy.Position.X >= maxX {
		enemy.Position.X = maxX
		e.Direction = -1
		enemy.Move(0, 18)
	}

	// Keep berserkers rebounding inside the combat zone rather than dropping off-screen.
	maxCombatY := bounds.MaxY - enemy.Size.Dy() - 80
	if maxCombatY > bounds.MinY && enemy.Position.Y > maxCombatY {
		enemy.Position.Y = bounds.MinY + 30
	}
}

func (e *EnemyAI) moveSniper(enemy *entity.Sprite, cannon *entity.Sprite, beams []*entity.Sprite, bounds Bounds) {
	if e.tryEvade(enemy, beams, bounds, 2) {
		e.HasAnchor = false
		return
	}

	span := bounds.MaxX - bounds.MinX - enemy.Size.Dx()
	if span < 20 {
		span = 20
	}

	if !e.HasAnchor || e.MoveTimer <= -120 {
		anchors := []int{
			bounds.MinX + span*15/100,
			bounds.MinX + span*50/100,
			bounds.MinX + span*85/100,
		}
		e.AnchorX = anchors[e.rng.Intn(len(anchors))]
		e.HasAnchor = true
		e.MoveTimer = 80
	}

	dx := e.AnchorX - enemy.Position.X
	if abs(dx) > 4 {
		dir := 1
		if dx < 0 {
			dir = -1
		}
		step := minInt(e.Speed+1, abs(dx))
		enemy.Move(dir*step, 0)
	} else if cannon != nil && e.MoveTimer > 0 {
		// Micro-adjust toward player line only slightly while anchored if within tight band.
		cdx := cannon.Position.X - enemy.Position.X
		if abs(cdx) > 12 && abs(cdx) < 40 && e.MoveTimer%4 == 0 {
			if cdx > 0 {
				enemy.Move(1, 0)
			} else {
				enemy.Move(-1, 0)
			}
		}
	}

	// Snipers maintain elevated vantage altitude.
	if enemy.Position.Y > bounds.MinY+110 {
		enemy.Move(0, -1)
	}
}

func (e *EnemyAI) checkBounds(enemy *entity.Sprite, bounds Bounds) {
	maxX := bounds.MaxX - enemy.Size.Dx()
	if maxX < bounds.MinX {
		maxX = bounds.MinX
	}
	maxY := bounds.MaxY - enemy.Size.Dy()
	if maxY < bounds.MinY {
		maxY = bounds.MinY
	}

	if enemy.Position.X < bounds.MinX {
		enemy.Position.X = bounds.MinX
		e.Direction = 1
	} else if enemy.Position.X > maxX {
		enemy.Position.X = maxX
		e.Direction = -1
	}

	if enemy.Position.Y < bounds.MinY {
		enemy.Position.Y = bounds.MinY
		e.VerticalSpeed = 2
	} else if enemy.Position.Y > maxY {
		enemy.Position.Y = maxY
		e.VerticalSpeed = -2
	}
}

func abs(x int) int {
	if x < 0 {
		return -x
	}
	return x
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
