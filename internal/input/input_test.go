package input

import (
	"testing"

	termbox "github.com/nsf/termbox-go"
)

func TestTranslateKey(t *testing.T) {
	cases := []struct {
		ev   termbox.Event
		want Key
	}{
		{termbox.Event{Type: termbox.EventKey, Ch: 'w'}, KeyUp},
		{termbox.Event{Type: termbox.EventKey, Ch: 'A'}, KeyLeft},
		{termbox.Event{Type: termbox.EventKey, Ch: 's'}, KeyDown},
		{termbox.Event{Type: termbox.EventKey, Ch: 'D'}, KeyRight},
		{termbox.Event{Type: termbox.EventKey, Ch: 'q'}, KeyShootLeft},
		{termbox.Event{Type: termbox.EventKey, Ch: 'E'}, KeyShootRight},
		{termbox.Event{Type: termbox.EventKey, Ch: 'p'}, KeyPause},
		{termbox.Event{Type: termbox.EventKey, Ch: 'c'}, KeyQuit},
		{termbox.Event{Type: termbox.EventKey, Ch: 'm'}, KeyToggleAI},
		{termbox.Event{Type: termbox.EventKey, Ch: 'r'}, KeyRestart},
		{termbox.Event{Type: termbox.EventKey, Key: termbox.KeyTab}, KeyToggleAI},
		{termbox.Event{Type: termbox.EventKey, Key: termbox.KeyCtrlC}, KeyForceQuit},
		{termbox.Event{Type: termbox.EventKey, Key: termbox.KeyEsc}, KeyQuit},
		{termbox.Event{Type: termbox.EventKey, Key: termbox.KeyEnter}, KeyEnter},
		{termbox.Event{Type: termbox.EventKey, Key: termbox.KeySpace}, KeySpace},
	}

	for _, tc := range cases {
		if got := translateKey(tc.ev); got != tc.want {
			t.Errorf("translateKey(%+v) = %v, want %v", tc.ev, got, tc.want)
		}
	}
}

func TestBufferedHandlerQueueAndResize(t *testing.T) {
	h := NewBuffered()
	defer h.Close()

	h.PushResize(120, 40)
	h.PushKey(KeyLeft)
	h.PushKey(KeyShootLeft)

	ev := h.PollEvent()
	if !ev.IsResize || ev.Width != 120 || ev.Height != 40 {
		t.Fatalf("expected resize event 120x40, got %+v", ev)
	}

	if got := h.Poll(); got != KeyLeft {
		t.Fatalf("expected KeyLeft, got %v", got)
	}
	if got := h.Poll(); got != KeyShootLeft {
		t.Fatalf("expected KeyShootLeft, got %v", got)
	}
	if got := h.Poll(); got != KeyNone {
		t.Fatalf("expected KeyNone when empty, got %v", got)
	}

	// Poll should skip resize events transparently when callers only want keys.
	h.PushResize(80, 24)
	h.PushKey(KeyPause)
	if got := h.Poll(); got != KeyPause {
		t.Fatalf("expected KeyPause after skipping resize, got %v", got)
	}

	// Idempotent close should not block or panic.
	h.Close()
}
