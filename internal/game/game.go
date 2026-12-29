package game

import (
	"sync"
	"sync/atomic"

	"invaders/internal/ai"
	"invaders/internal/entity"
	"invaders/internal/input"
	"invaders/internal/renderer"
)

const (
	maxShields          = 3
	primaryCooldownTick = 6
	secondCooldownTick  = 18
	maxPrimaryBeams     = 6
	maxSecondaryBeams   = 3
)

// Game coordinates state, entities, input, AI, and rendering for a play session.
type Game struct {
	config   Config
	state    atomic.Int32
	mode     atomic.Int32
	renderer *renderer.Renderer
	input    *input.Handler

	cannon *entity.Sprite
	beams  []*entity.Sprite
	aliens []*entity.Sprite
	bombs  []*entity.Sprite

	score           int
	loop            int
	alienDirection  int
	gameOverText    string
	outcome         GameOutcome
	preConfirmState State
	shouldExit      bool

	allAlienData  []AlienData
	selectedCount int
	alienData     []AlienData
	infoCycles    []int
	storyIndices  []int

	storyTimer []int
	storyAlpha []float64
	storyState []int
	uiPage     int

	bot     *ai.Bot
	alienAI map[*entity.Sprite]*ai.EnemyAI

	shields           int
	shieldCooldown    int
	primaryCooldown   int
	secondaryCooldown int
	ammoRegenTimer    int

	stats     SessionStats
	closeOnce sync.Once
}

// Close cleanly shuts down input polling before restoring the terminal via renderer.
func (g *Game) Close() {
	g.closeOnce.Do(func() {
		if g.input != nil {
			g.input.Close()
		}
		if g.renderer != nil {
			g.renderer.Close()
		}
	})
}

// SetMode sets the active control mode (Single Player or AI Battle).
func (g *Game) SetMode(mode GameMode) {
	g.mode.Store(int32(mode))
}

// Mode returns the current game control mode.
func (g *Game) Mode() GameMode {
	return GameMode(g.mode.Load())
}

func (g *Game) setState(s State) {
	g.state.Store(int32(s))
}

// State returns the current game state.
func (g *Game) State() State {
	return State(g.state.Load())
}

// Score returns the player's current score.
func (g *Game) Score() int {
	return g.score
}

// Shields returns remaining shield layers.
func (g *Game) Shields() int {
	return g.shields
}

// Stats returns a snapshot of the current session's gameplay telemetry.
func (g *Game) Stats() SessionStats {
	s := g.stats
	s.ShieldsRemaining = g.shields
	alive, dead := 0, 0
	for _, a := range g.aliens {
		if a != nil && a.IsAlive() {
			alive++
		} else if a != nil {
			dead++
		}
	}
	s.EnemiesSurviving = alive
	s.EnemiesEliminated = dead
	return s
}

// GameOverText returns the generated post-game narrative summary.
func (g *Game) GameOverText() string {
	return g.gameOverText
}
