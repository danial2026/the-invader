package entity

import (
	"image"
	"testing"
)

func TestSpriteLifecycleAndBounds(t *testing.T) {
	alien := NewAlien(100, 50, image.Rect(0, 0, 20, 14), image.Rect(20, 0, 40, 14), image.Rect(0, 59, 16, 69), 150)
	if !alien.IsAlive() {
		t.Fatal("expected new alien to be alive")
	}
	if alien.Points != 150 || alien.Ammo != 100 {
		t.Fatalf("unexpected alien attributes: points=%d ammo=%d", alien.Points, alien.Ammo)
	}

	alien.Move(15, -10)
	want := image.Rect(115, 40, 135, 54)
	if alien.Bounds() != want {
		t.Fatalf("Bounds() = %v, want %v", alien.Bounds(), want)
	}

	alien.Kill()
	if alien.IsAlive() {
		t.Fatal("expected alien to be dead after Kill()")
	}
	alien.Activate()
	if !alien.IsAlive() {
		t.Fatal("expected alien to be alive after Activate()")
	}
}

func TestProjectileLifetime(t *testing.T) {
	p := NewTypedProjectile(10, 20, 0, -15, image.Rect(0, 0, 2, 8), ProjectilePrimary, 1, 3, 0)
	if !p.IsAlive() {
		t.Fatal("expected typed projectile to start active")
	}
	if !p.StepLifetime() || !p.StepLifetime() {
		t.Fatal("expected projectile to remain alive before MaxLife")
	}
	if p.StepLifetime() {
		t.Fatal("expected projectile to expire at MaxLife")
	}
	if p.IsAlive() {
		t.Fatal("expected expired projectile to be inactive")
	}
}
