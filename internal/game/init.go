package game

import (
	"image"
	"math/rand"
	"time"

	"invaders/internal/ai"
	"invaders/internal/entity"
	"invaders/internal/input"
	"invaders/internal/logger"
	"invaders/internal/renderer"
)

// New creates a new game instance with initialized renderer, input, and alien biographies.
func New(cfg Config) (*Game, error) {
	r, err := renderer.NewWithMode(cfg.WindowWidth, cfg.WindowHeight, cfg.TerminalMode)
	if err != nil {
		return nil, err
	}

	r.ApplyMatrixEffect()

	logger.Info("LOAD: Alien bios - Reading data/aliens.json")
	allData, err := loadBios("data/aliens.json")
	if err != nil {
		logger.Warn("Failed to load bios (%v), using fallback entries", err)
		allData = defaultFallbackBios()
	} else {
		logger.Info("LOAD: Alien bios - Loaded %d aliens", len(allData))
	}

	var in *input.Handler
	if cfg.TerminalMode == renderer.TerminalHeadless {
		in = input.NewBuffered()
	} else {
		in = input.New()
	}

	g := &Game{
		config:         cfg,
		renderer:       r,
		input:          in,
		aliens:         make([]*entity.Sprite, 0),
		bombs:          make([]*entity.Sprite, 0),
		beams:          make([]*entity.Sprite, 0),
		alienDirection: 1,
		bot:            ai.NewBot(),
		allAlienData:   allData,
		selectedCount:  min(7, len(allData)),
		alienData:      make([]AlienData, 0),
		infoCycles:     make([]int, 0),
		storyIndices:   make([]int, 0),
		alienAI:        make(map[*entity.Sprite]*ai.EnemyAI),
		shields:        maxShields,
	}
	g.setState(StateMenu)
	g.SetMode(ModeSinglePlayer)

	logger.Info("Game instance created")
	return g, nil
}

// initEntities resets session state and spawns count enemies with unique biographies and AI controllers.
func (g *Game) initEntities(count int) {
	g.initEntitiesWithSeed(count, time.Now().UnixNano())
}

func (g *Game) initEntitiesWithSeed(count int, seed int64) {
	logger.Info("CREATE: Entities - Initializing %d aliens", count)
	alienData := g.allAlienData
	if len(alienData) == 0 {
		alienData = defaultFallbackBios()
		g.allAlienData = alienData
	}

	if count > len(alienData) {
		count = len(alienData)
	}
	if count < 1 {
		count = 1
	}
	g.selectedCount = count

	cannonX := g.config.GameWidth/2 - CannonSprite.Dx()/2
	cannonY := g.config.WindowHeight - 50
	g.cannon = entity.NewCannon(cannonX, cannonY, CannonSprite, CannonExplode)

	g.beams = make([]*entity.Sprite, 0)
	g.bombs = make([]*entity.Sprite, 0)
	g.aliens = make([]*entity.Sprite, 0, count)
	g.alienAI = make(map[*entity.Sprite]*ai.EnemyAI, count)

	g.score = 0
	g.loop = 0
	g.shields = maxShields
	g.shieldCooldown = 0
	g.primaryCooldown = 0
	g.secondaryCooldown = 0
	g.ammoRegenTimer = 0
	g.uiPage = 0
	g.gameOverText = ""
	g.outcome = OutcomeNone
	g.stats = SessionStats{}

	rng := rand.New(rand.NewSource(seed))
	g.alienData = make([]AlienData, count)
	g.infoCycles = make([]int, count)
	g.storyIndices = make([]int, count)
	perm := rng.Perm(len(alienData))

	for i := 0; i < count; i++ {
		g.alienData[i] = alienData[perm[i]]
	}

	gap := 45
	cols := g.config.AliensPerRow
	if cols <= 0 {
		cols = 8
	}
	gridWidth := min(count, cols) * gap
	startX := (g.config.GameWidth - gridWidth) / 2
	if startX < 30 {
		startX = 30
	}

	sprites := []image.Rectangle{Alien1Sprite, Alien2Sprite, Alien3Sprite}
	altSprites := []image.Rectangle{Alien1aSprite, Alien2aSprite, Alien3aSprite}

	for i := 0; i < count; i++ {
		data := g.alienData[i]
		spriteType := i % len(sprites)
		col := i % cols
		row := i / cols

		x := startX + col*gap
		y := 30 + row*40

		alien := entity.NewAlien(x, y, sprites[spriteType], altSprites[spriteType], AlienExplode, 100)
		alien.Name = data.Name
		alien.DataIndex = i
		g.aliens = append(g.aliens, alien)

		personality := mapPersonality(data.Personality)
		g.alienAI[alien] = ai.NewEnemyAIWithSeed(data.Name, personality, seed+int64(i+1)*7919)
	}

	g.storyTimer = make([]int, count)
	g.storyAlpha = make([]float64, count)
	g.storyState = make([]int, count)

	for i := 0; i < count; i++ {
		g.storyAlpha[i] = 1.0
		g.storyTimer[i] = (i * 120) % 900
	}

	logger.Info("CREATE: Entities - Complete (%d aliens with controllers)", count)
	g.setState(StatePlaying)
}
