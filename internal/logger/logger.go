package logger

import (
	"fmt"
	"log"
	"os"
	"path/filepath"
	"sync"
	"time"
)

var (
	mu      sync.Mutex
	logFile *os.File
	logger  *log.Logger
)

// Init initializes the session log file under logs/.
func Init() error {
	mu.Lock()
	defer mu.Unlock()

	if logFile != nil {
		_ = logFile.Close()
		logFile = nil
		logger = nil
	}

	if err := os.MkdirAll("logs", 0755); err != nil {
		return fmt.Errorf("failed to create logs directory: %w", err)
	}

	timestamp := time.Now().Format("20060102_150405")
	filename := filepath.Join("logs", fmt.Sprintf("game_%s.log", timestamp))

	f, err := os.OpenFile(filename, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0644)
	if err != nil {
		return fmt.Errorf("failed to open log file: %w", err)
	}

	logFile = f
	logger = log.New(logFile, "", log.LstdFlags)
	logger.Printf("INFO: Logger initialized. Writing to %s", filename)
	return nil
}

// Info writes an informational message to the session log.
func Info(format string, v ...interface{}) {
	write("INFO", format, v...)
}

// Warn writes a warning message to the session log.
func Warn(format string, v ...interface{}) {
	write("WARN", format, v...)
}

// Error writes an error message to the session log.
func Error(format string, v ...interface{}) {
	write("ERROR", format, v...)
}

func write(level, format string, v ...interface{}) {
	mu.Lock()
	defer mu.Unlock()
	if logger != nil {
		logger.Printf("%s: %s", level, fmt.Sprintf(format, v...))
	}
}

// Close flushes and closes the log file safely.
func Close() {
	mu.Lock()
	defer mu.Unlock()
	if logFile != nil {
		if logger != nil {
			logger.Println("INFO: Closing logger.")
		}
		_ = logFile.Close()
		logFile = nil
		logger = nil
	}
}
