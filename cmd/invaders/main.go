package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"os/signal"
	"runtime/debug"
	"syscall"

	"invaders/internal/game"
	"invaders/internal/logger"
	"invaders/internal/renderer"
)

func main() {
	aiMode := flag.Bool("ai", false, "Run in AI Battle mode (autonomous pilot)")
	rendererMode := flag.String("renderer", "auto", "Terminal renderer backend: auto, ansi, sixel, iterm2")
	flag.Parse()

	if err := logger.Init(); err != nil {
		fmt.Fprintf(os.Stderr, "Failed to init logger: %v\n", err)
	}
	defer logger.Close()

	logger.Info("Starting The Invader")

	cfg := game.DefaultConfig()
	if *rendererMode != "auto" {
		t, ok := renderer.ParseTerminalType(*rendererMode)
		if !ok {
			fmt.Fprintf(os.Stderr, "Unknown renderer %q (valid: auto, ansi, sixel, iterm2)\n", *rendererMode)
			os.Exit(2)
		}
		cfg.TerminalMode = t
	}

	g, err := game.New(cfg)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Failed to initialize game: %v\n", err)
		os.Exit(1)
	}
	defer g.Close()

	if *aiMode {
		g.SetMode(game.ModeAIBattle)
		logger.Info("Starting in AI Battle Mode")
	} else {
		g.SetMode(game.ModeSinglePlayer)
		logger.Info("Starting in Single Player Mode")
	}

	ctx, stopSignals := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM, syscall.SIGHUP)
	defer stopSignals()

	// Panic recovery restores the terminal before reporting to stderr.
	defer func() {
		if r := recover(); r != nil {
			stack := debug.Stack()
			g.Close()

			f, ferr := os.Create("crash.log")
			if ferr == nil {
				_, _ = fmt.Fprintf(f, "Panic: %v\nStack: %s\n", r, stack)
				_ = f.Close()
			}
			logger.Error("PANIC: %v\nStack: %s", r, stack)
			logger.Close()

			fmt.Fprintf(os.Stderr, "Game crashed! See crash.log for details.\n")
			os.Exit(1)
		}
	}()

	g.RunContext(ctx)
}
