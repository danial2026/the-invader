package input

import (
	"sync"
	"sync/atomic"
	"time"

	termbox "github.com/nsf/termbox-go"
)

// Key represents a normalized game input action.
type Key int

const (
	KeyNone Key = iota
	KeyLeft
	KeyRight
	KeyUp
	KeyDown
	KeyShootLeft
	KeyShootRight
	KeyQuit
	KeyForceQuit
	KeyPause
	KeyEnter
	KeySpace
	KeyToggleAI
	KeyRestart
)

// Event represents a normalized keyboard or terminal resize event.
type Event struct {
	Key      Key
	IsResize bool
	Width    int
	Height   int
}

// Handler manages asynchronous keyboard and resize events.
type Handler struct {
	events      chan Event
	done        chan struct{}
	stopOnce    sync.Once
	stopped     atomic.Bool
	polling     atomic.Bool
	usesTermbox bool
}

// New creates an input handler backed by termbox events.
func New() *Handler {
	h := &Handler{
		events:      make(chan Event, 256),
		done:        make(chan struct{}),
		usesTermbox: true,
	}

	go h.pollLoop()
	return h
}

// NewBuffered creates an in-memory input handler for testing without a TTY.
func NewBuffered() *Handler {
	h := &Handler{
		events:      make(chan Event, 256),
		done:        make(chan struct{}),
		usesTermbox: false,
	}
	close(h.done)
	return h
}

func (h *Handler) pollLoop() {
	defer close(h.done)

	for !h.stopped.Load() {
		h.polling.Store(true)
		ev := termbox.PollEvent()
		h.polling.Store(false)

		if h.stopped.Load() {
			return
		}

		switch ev.Type {
		case termbox.EventKey:
			if k := translateKey(ev); k != KeyNone {
				h.enqueue(Event{Key: k})
			}
		case termbox.EventResize:
			h.enqueue(Event{
				IsResize: true,
				Width:    ev.Width,
				Height:   ev.Height,
			})
		case termbox.EventInterrupt, termbox.EventError:
			return
		}
	}
}

func (h *Handler) enqueue(ev Event) {
	select {
	case h.events <- ev:
	default:
		// Drop oldest buffered event when saturated to preserve responsiveness.
		select {
		case <-h.events:
		default:
		}
		select {
		case h.events <- ev:
		default:
		}
	}
}

// PushKey injects a synthetic key event into the handler queue.
func (h *Handler) PushKey(k Key) {
	if k != KeyNone {
		h.enqueue(Event{Key: k})
	}
}

// PushResize injects a synthetic terminal resize event into the handler queue.
func (h *Handler) PushResize(w, hgt int) {
	h.enqueue(Event{IsResize: true, Width: w, Height: hgt})
}

// Poll returns the next queued key event (skipping resize events), or KeyNone.
func (h *Handler) Poll() Key {
	for {
		select {
		case ev := <-h.events:
			if ev.IsResize {
				continue
			}
			return ev.Key
		default:
			return KeyNone
		}
	}
}

// PollEvent returns the next queued keyboard or resize event, or a zero Event.
func (h *Handler) PollEvent() Event {
	select {
	case ev := <-h.events:
		return ev
	default:
		return Event{}
	}
}

// Close stops the input polling goroutine cleanly without leaking.
func (h *Handler) Close() {
	h.stopOnce.Do(func() {
		h.stopped.Store(true)
		if h.usesTermbox && termbox.IsInit && h.polling.Load() {
			go func() {
				termbox.Interrupt()
			}()
		}
		select {
		case <-h.done:
		case <-time.After(150 * time.Millisecond):
		}
	})
}

func translateKey(ev termbox.Event) Key {
	switch ev.Key {
	case termbox.KeyCtrlC:
		return KeyForceQuit
	case termbox.KeyArrowLeft:
		return KeyLeft
	case termbox.KeyArrowRight:
		return KeyRight
	case termbox.KeyArrowUp:
		return KeyUp
	case termbox.KeyArrowDown:
		return KeyDown
	case termbox.KeyEsc:
		return KeyQuit
	case termbox.KeyEnter:
		return KeyEnter
	case termbox.KeySpace:
		return KeySpace
	case termbox.KeyTab:
		return KeyToggleAI
	}

	switch ev.Ch {
	case '\r', '\n':
		return KeyEnter
	case ' ':
		return KeySpace
	case 's', 'S':
		return KeyDown
	case 'w', 'W':
		return KeyUp
	case 'a', 'A':
		return KeyLeft
	case 'd', 'D':
		return KeyRight
	case 'q', 'Q':
		return KeyShootLeft
	case 'e', 'E':
		return KeyShootRight
	case 'c', 'C':
		return KeyQuit
	case 'p', 'P':
		return KeyPause
	case 'm', 'M', 't', 'T':
		return KeyToggleAI
	case 'r', 'R':
		return KeyRestart
	}

	return KeyNone
}
