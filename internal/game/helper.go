package game

import (
	"encoding/json"
	"fmt"
	"image"
	"os"
	"strings"

	"invaders/internal/ai"
	"invaders/internal/entity"
)

// mapPersonality maps biographical trait descriptors and explicit profile names
// into one of the seven specialized enemy behavioral profiles.
func mapPersonality(p string) ai.EnemyPersonality {
	p = strings.ToLower(strings.TrimSpace(p))

	switch {
	case strings.Contains(p, "aggressive") ||
		strings.Contains(p, "combatant") ||
		strings.Contains(p, "hostile") ||
		strings.Contains(p, "angry") ||
		strings.Contains(p, "fighter") ||
		strings.Contains(p, "rookie") ||
		strings.Contains(p, "sergeant"):
		return ai.PersonalityAggressive

	case strings.Contains(p, "defensive") ||
		strings.Contains(p, "anxious") ||
		strings.Contains(p, "cautious") ||
		strings.Contains(p, "shy") ||
		strings.Contains(p, "scared") ||
		strings.Contains(p, "reluctant") ||
		strings.Contains(p, "pacifist") ||
		strings.Contains(p, "tech support"):
		return ai.PersonalityDefensive

	case strings.Contains(p, "hunter") ||
		strings.Contains(p, "tracker") ||
		strings.Contains(p, "rival") ||
		strings.Contains(p, "speedster") ||
		strings.Contains(p, "small"):
		return ai.PersonalityHunter

	case strings.Contains(p, "stalker") ||
		strings.Contains(p, "observer") ||
		strings.Contains(p, "creepy") ||
		strings.Contains(p, "quiet") ||
		strings.Contains(p, "mime") ||
		strings.Contains(p, "geologist") ||
		strings.Contains(p, "academic") ||
		strings.Contains(p, "gardener") ||
		strings.Contains(p, "farmer"):
		return ai.PersonalityStalker

	case strings.Contains(p, "berserker") ||
		strings.Contains(p, "vanguard") ||
		strings.Contains(p, "trucker") ||
		strings.Contains(p, "strong") ||
		strings.Contains(p, "bear"):
		return ai.PersonalityBerserker

	case strings.Contains(p, "sniper") ||
		strings.Contains(p, "precisionist") ||
		strings.Contains(p, "precise") ||
		strings.Contains(p, "calm") ||
		strings.Contains(p, "accountant") ||
		strings.Contains(p, "gazer") ||
		strings.Contains(p, "hipster") ||
		strings.Contains(p, "nihilist"):
		return ai.PersonalitySniper

	case strings.Contains(p, "chaotic") ||
		strings.Contains(p, "unpredictable") ||
		strings.Contains(p, "crazy") ||
		strings.Contains(p, "wild") ||
		strings.Contains(p, "sleep") ||
		strings.Contains(p, "cursed") ||
		strings.Contains(p, "glitch"):
		return ai.PersonalityChaotic

	default:
		return ai.PersonalityChaotic
	}
}

func defaultFallbackBios() []AlienData {
	return []AlienData{
		{
			Name:        "Unit Unknown",
			Personality: "Cautious",
			Bio:         "Biographical records unavailable; telemetry recovered from emergency beacon.",
			Stories:     []string{"Signal lost during atmospheric entry."},
		},
	}
}

func loadBios(path string) ([]AlienData, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}

	var data []AlienData
	if err := json.Unmarshal(raw, &data); err != nil {
		return nil, err
	}
	if len(data) == 0 {
		return nil, fmt.Errorf("biography file %s contains zero entries", path)
	}

	sanitized := make([]AlienData, 0, len(data))
	for i, entry := range data {
		entry.Name = strings.TrimSpace(entry.Name)
		if entry.Name == "" {
			entry.Name = fmt.Sprintf("Unit-%02d", i+1)
		}
		entry.Personality = strings.TrimSpace(entry.Personality)
		if entry.Personality == "" {
			entry.Personality = "Unpredictable"
		}
		entry.Bio = strings.TrimSpace(entry.Bio)
		for j := range entry.Stories {
			entry.Stories[j] = strings.TrimSpace(entry.Stories[j])
		}
		for j := range entry.Family {
			entry.Family[j].Name = strings.TrimSpace(entry.Family[j].Name)
			entry.Family[j].Relation = strings.TrimSpace(entry.Family[j].Relation)
			for k := range entry.Family[j].Stories {
				entry.Family[j].Stories[k] = strings.TrimSpace(entry.Family[j].Stories[k])
			}
		}
		for j := range entry.Friends {
			entry.Friends[j].Name = strings.TrimSpace(entry.Friends[j].Name)
			entry.Friends[j].Relation = strings.TrimSpace(entry.Friends[j].Relation)
			for k := range entry.Friends[j].Stories {
				entry.Friends[j].Stories[k] = strings.TrimSpace(entry.Friends[j].Stories[k])
			}
		}
		sanitized = append(sanitized, entry)
	}

	return sanitized, nil
}

func min(a, b int) int {
	if a < b {
		return a
	}
	return b
}

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}

func collide(s1, s2 *entity.Sprite) bool {
	if s1 == nil || s2 == nil {
		return false
	}
	return s1.Bounds().Overlaps(s2.Bounds())
}

func collideRect(r image.Rectangle, s *entity.Sprite) bool {
	if s == nil {
		return false
	}
	return r.Overlaps(s.Bounds())
}
