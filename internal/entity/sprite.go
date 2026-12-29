package entity

import (
	"image"

	"github.com/disintegration/gift"
)

// ProjectileKind differentiates player and enemy projectile behaviors.
type ProjectileKind int

const (
	ProjectilePrimary ProjectileKind = iota
	ProjectileSecondary
	ProjectileEnemyBomb
	ProjectileEnemyBolt
)

// Sprite represents a renderable entity with position, velocity, and collision bounds.
type Sprite struct {
	Name      string
	Size      image.Rectangle
	Filter    *gift.GIFT
	FilterA   *gift.GIFT
	FilterE   *gift.GIFT
	FilterD   *gift.GIFT
	Position  image.Point
	Status    bool
	Points    int
	Ammo      int
	VX, VY    int
	Kind      ProjectileKind
	Damage    int
	Pierce    int
	Age       int
	MaxLife   int
	DataIndex int
}

// NewAlien creates an enemy alien sprite with regular, alternate, explode, and defeated filters.
func NewAlien(x, y int, sprite, alt, explode image.Rectangle, points int) *Sprite {
	return &Sprite{
		Size:     sprite,
		Filter:   gift.New(gift.Crop(sprite)),
		FilterA:  gift.New(gift.Crop(alt)),
		FilterE:  gift.New(gift.Crop(explode)),
		FilterD:  gift.New(gift.Crop(sprite), gift.Colorize(100, 100, 100), gift.Brightness(-50)),
		Position: image.Pt(x, y),
		Status:   true,
		Points:   points,
		Ammo:     100,
		Damage:   1,
	}
}

// NewCannon creates the player cannon sprite.
func NewCannon(x, y int, sprite, explode image.Rectangle) *Sprite {
	return &Sprite{
		Size:     sprite,
		Filter:   gift.New(gift.Crop(sprite)),
		FilterE:  gift.New(gift.Crop(explode)),
		Position: image.Pt(x, y),
		Status:   true,
		Ammo:     100,
		Damage:   1,
	}
}

// NewProjectile creates an inactive projectile sprite using the given sprite bounds.
func NewProjectile(x, y int, sprite image.Rectangle) *Sprite {
	return &Sprite{
		Size:     sprite,
		Filter:   gift.New(gift.Crop(sprite)),
		Position: image.Pt(x, y),
		Status:   false,
		Damage:   1,
	}
}

// NewTypedProjectile creates an active projectile configured with velocity, kind, damage, lifetime, and pierce count.
func NewTypedProjectile(x, y, vx, vy int, sprite image.Rectangle, kind ProjectileKind, damage, maxLife, pierce int) *Sprite {
	return &Sprite{
		Size:     sprite,
		Filter:   gift.New(gift.Crop(sprite)),
		Position: image.Pt(x, y),
		Status:   true,
		VX:       vx,
		VY:       vy,
		Kind:     kind,
		Damage:   damage,
		MaxLife:  maxLife,
		Pierce:   pierce,
	}
}

// Move shifts the sprite position by (dx, dy).
func (s *Sprite) Move(dx, dy int) {
	s.Position.X += dx
	s.Position.Y += dy
}

// Kill marks the sprite inactive.
func (s *Sprite) Kill() {
	s.Status = false
}

// Activate marks the sprite active.
func (s *Sprite) Activate() {
	s.Status = true
}

// IsAlive reports whether the sprite is currently active.
func (s *Sprite) IsAlive() bool {
	return s.Status
}

// StepLifetime advances projectile age and returns false if it has exceeded MaxLife.
func (s *Sprite) StepLifetime() bool {
	if !s.Status {
		return false
	}
	if s.MaxLife > 0 {
		s.Age++
		if s.Age >= s.MaxLife {
			s.Status = false
			return false
		}
	}
	return true
}

// Bounds returns the world-space axis-aligned bounding rectangle.
func (s *Sprite) Bounds() image.Rectangle {
	return image.Rect(
		s.Position.X,
		s.Position.Y,
		s.Position.X+s.Size.Dx(),
		s.Position.Y+s.Size.Dy(),
	)
}
