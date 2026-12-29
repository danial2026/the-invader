package game

import (
	"image"

	"invaders/internal/renderer"
)

// AlienData holds the biographical profile, stories, and relationships of an alien combatant.
type AlienData struct {
	Name        string     `json:"name"`
	Personality string     `json:"personality"`
	Bio         string     `json:"bio"`
	Stories     []string   `json:"stories"`
	Family      []Relative `json:"family"`
	Friends     []Relative `json:"friends"`
}

// Relative represents a family member or friend referenced in an alien's story feed.
type Relative struct {
	Name     string   `json:"name"`
	Relation string   `json:"relation"`
	Stories  []string `json:"stories"`
}

// GameMode identifies whether the player cannon is human-controlled or autopilot-controlled.
type GameMode int

const (
	ModeSinglePlayer GameMode = iota
	ModeAIBattle
)

// State identifies the current screen or lifecycle phase of the game loop.
type State int

const (
	StateMenu State = iota
	StatePlaying
	StatePaused
	StateSelectCount
	StateConfirmQuit
	StateGameOver
)

// GameOutcome describes how a gameplay session concluded.
type GameOutcome int

const (
	OutcomeNone GameOutcome = iota
	OutcomeVictory
	OutcomeDefeat
	OutcomeAborted
)

// SessionStats captures verified gameplay telemetry for post-game summaries.
type SessionStats struct {
	ActiveFrames      int
	ShotsFired        int
	ShotsHit          int
	PrimaryShots      int
	SecondaryShots    int
	BombsIntercepted  int
	DamageReceived    int
	EnemiesEliminated int
	EnemiesSurviving  int
	ShieldsRemaining  int
}

// SpriteRects defines crop coordinates inside imgs/sprites.png.
var (
	CannonSprite  = image.Rect(20, 47, 38, 60)
	CannonExplode = image.Rect(0, 46, 16, 58)
	Alien1Sprite  = image.Rect(0, 0, 20, 14)
	Alien1aSprite = image.Rect(20, 0, 40, 14)
	Alien2Sprite  = image.Rect(0, 14, 20, 27)
	Alien2aSprite = image.Rect(20, 14, 40, 27)
	Alien3Sprite  = image.Rect(0, 27, 20, 41)
	Alien3aSprite = image.Rect(20, 27, 40, 41)
	AlienExplode  = image.Rect(0, 59, 16, 69)
	BeamSprite    = image.Rect(20, 60, 23, 65)
	BombSprite    = image.Rect(0, 70, 6, 79)
)

// Config holds game dimensions, combat tuning, and renderer selection.
type Config struct {
	WindowWidth  int
	WindowHeight int
	GameWidth    int // Width of playable area
	UIWidth      int // Width of side panel
	AliensPerRow int
	BombProb     float64
	BombSpeed    int
	TerminalMode renderer.TerminalType
}

// DefaultConfig returns the standard 1100x600 tactical layout configuration.
func DefaultConfig() Config {
	return Config{
		WindowWidth:  1100,
		WindowHeight: 600,
		GameWidth:    600,
		UIWidth:      500,
		AliensPerRow: 8,
		BombProb:     0.005,
		BombSpeed:    10,
		TerminalMode: renderer.TerminalUnknown,
	}
}
