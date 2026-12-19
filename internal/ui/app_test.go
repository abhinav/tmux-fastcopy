package ui

import (
	"bytes"
	"sync"
	"testing"
	"testing/synctest"
	"time"

	"github.com/abhinav/tmux-fastcopy/internal/log"
	"github.com/abhinav/tmux-fastcopy/internal/log/logtest"
	tcell "github.com/gdamore/tcell/v3"
	"github.com/gdamore/tcell/v3/vt"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
)

//nolint:paralleltest // shared state between subtests
func TestAppEvents(t *testing.T) {
	t.Parallel()

	newApp := func(screen tcell.Screen, widget *MockWidget) *App {
		t.Helper()
		return &App{
			Root:   widget,
			Screen: screen,
			Log:    logtest.NewLogger(t),
		}
	}

	t.Run("resize", func(t *testing.T) {
		const (
			initialWidth, initialHeight = 80, 40
			resizedWidth, resizedHeight = 100, 60
			drawTimeout                 = 5 * time.Second
		)

		ctrl := gomock.NewController(t)
		term, scr, fini := NewTestScreen(t, initialWidth, initialHeight)
		widget := NewMockWidget(ctrl)
		initialDraw := make(chan struct{})
		resizedDraw := make(chan struct{})
		notifyInitialDraw := sync.OnceFunc(func() { close(initialDraw) })
		notifyResizedDraw := sync.OnceFunc(func() { close(resizedDraw) })
		widget.EXPECT().
			Draw(gomock.Any()).
			AnyTimes().
			Do(func(any) {
				width, height := scr.Size()
				switch {
				case width == initialWidth && height == initialHeight:
					notifyInitialDraw()
				case width == resizedWidth && height == resizedHeight:
					notifyResizedDraw()
				}
			})
		app := newApp(scr, widget)
		app.Start()
		t.Cleanup(func() {
			app.Stop()
			assert.NoError(t, app.Wait())
			fini()
		})

		select {
		case <-initialDraw:
		case <-time.After(drawTimeout):
			t.Fatal("widget was not drawn at the initial size")
		}

		term.SetSize(vt.Coord{X: resizedWidth, Y: resizedHeight})
		select {
		case <-resizedDraw:
		case <-time.After(drawTimeout):
			t.Fatal("widget was not redrawn at the new size")
		}
	})

	t.Run("handled action", func(t *testing.T) {
		ctrl := gomock.NewController(t)
		term, scr, fini := NewTestScreen(t, 80, 40)
		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(gomock.Any()).AnyTimes()
		app := newApp(scr, widget)
		app.Start()
		defer func() {
			app.Stop()
			assert.NoError(t, app.Wait())
			fini()
		}()

		done := make(chan struct{})
		widget.EXPECT().
			HandleEvent(gomock.Any()).
			DoAndReturn(func(tcell.Event) bool {
				close(done)
				return true
			})

		term.KeyTap(vt.KeyF)
		select {
		case <-done:
		case <-time.After(100 * time.Millisecond):
			t.Fatal("widget did not receive injected key event")
		}
	})

	t.Run("quit/escape", func(t *testing.T) {
		ctrl := gomock.NewController(t)
		term, scr, fini := NewTestScreen(t, 80, 40)
		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(gomock.Any()).AnyTimes()
		app := newApp(scr, widget)
		app.Start()
		defer func() {
			app.Stop()
			assert.NoError(t, app.Wait())
			fini()
		}()

		term.KeyTap(vt.KeyEsc)

		// If this deadlocks, esc didn't quit.
		assert.NoError(t, app.Wait())
	})

	t.Run("quit/ctrl-c", func(t *testing.T) {
		ctrl := gomock.NewController(t)
		term, scr, fini := NewTestScreen(t, 80, 40)
		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(gomock.Any()).AnyTimes()
		app := newApp(scr, widget)
		app.Start()
		defer func() {
			app.Stop()
			assert.NoError(t, app.Wait())
			fini()
		}()

		term.KeyTap(vt.KeyLCtrl, vt.KeyC)
		assert.NoError(t, app.Wait())
	})
}

func TestAppStopWithoutPendingInput(t *testing.T) {
	t.Parallel()

	synctest.Test(t, func(t *testing.T) {
		ctrl := gomock.NewController(t)
		screen := &idleTestScreen{events: make(chan tcell.Event)}
		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(screen)

		app := App{
			Root:   widget,
			Screen: screen,
			Log:    logtest.NewLogger(t),
		}
		app.Start()

		// Wait for the event loop to block on the empty queue before stopping it.
		synctest.Wait()
		app.Stop()
		require.NoError(t, app.Wait())
	})
}

func TestAppPanic(t *testing.T) {
	t.Parallel()

	assertPanic := func(t *testing.T, app *App, buff *bytes.Buffer) {
		t.Helper()

		err := app.Wait()
		require.Error(t, err)
		assert.Contains(t, err.Error(), "great sadness")
		assert.Contains(t, buff.String(), "panic: great sadness")
		assert.Contains(t, buff.String(), "TestAppPanic")
		assert.Contains(t, buff.String(), "app_test.go")
	}

	t.Run("event panic", func(t *testing.T) {
		t.Parallel()

		ctrl := gomock.NewController(t)
		term, scr, fini := NewTestScreen(t, 80, 40)
		defer fini()

		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(gomock.Any()).AnyTimes()

		var buff bytes.Buffer
		app := App{
			Root:   widget,
			Screen: scr,
			Log:    log.New(&buff),
		}
		app.Start()

		widget.EXPECT().
			HandleEvent(gomock.Any()).
			Do(func(tcell.Event) {
				panic("great sadness")
			})

		term.KeyTap(vt.KeyF)
		assertPanic(t, &app, &buff)
	})

	t.Run("render panic", func(t *testing.T) {
		t.Parallel()

		ctrl := gomock.NewController(t)
		_, scr, fini := NewTestScreen(t, 80, 40)
		defer fini()

		widget := NewMockWidget(ctrl)
		widget.EXPECT().Draw(gomock.Any()).
			Do(func(tcell.Screen) {
				panic("great sadness")
			})

		var buff bytes.Buffer
		app := App{
			Root:   widget,
			Screen: scr,
			Log:    log.New(&buff),
		}
		app.Start()

		assertPanic(t, &app, &buff)
	})
}

type idleTestScreen struct {
	tcell.Screen

	events chan tcell.Event
}

func (*idleTestScreen) Clear() {}

func (*idleTestScreen) Show() {}

func (s *idleTestScreen) EventQ() chan tcell.Event { return s.events }
