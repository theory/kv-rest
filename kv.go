// Package main provides kv-rest, the demo JWK authentication server.
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/kelseyhightower/envconfig"
)

//nolint:gochecknoglobals
var (
	version = "development"
	build   = "HEAD"
)

type Options struct {
	Port uint32 `default:"80" split_words:"true"`
}

func main() {
	if msg, err := exec(os.Args[1:]); err != nil {
		slog.Error(msg, "error", err)
		const errExit = 2
		os.Exit(errExit)
	} else if msg != "" {
		fmt.Fprintln(os.Stdout, msg)
	}
}

func exec(args []string) (string, error) {
	if len(args) > 0 {
		switch args[0] {
		case "version", "--version":
			return fmt.Sprintf("kv-rest version %v (%v)", version, build), nil
		default:
			return "cannot process arguments",
				fmt.Errorf("unknown argument `%v`", args[0])
		}
	}

	opts := &Options{}
	err := envconfig.Process("kvrest", opts)
	if err != nil {
		return "cannot process configuration", err
	}

	store := map[string][]byte{}
	srv := server(opts, store)

	//nolint:noctx
	listener, err := net.Listen("tcp", srv.Addr)
	if err != nil {
		return "cannot listen on port", err
	}

	return run(srv, listener, make(chan os.Signal, 1), make(chan error, 1), slog.Default(), time.Second)
}

func respond(w http.ResponseWriter, r *http.Request, status int, body []byte) {
	w.WriteHeader(status)
	if body == nil {
		body = []byte(http.StatusText(status) + "\n")
	}
	_, err := w.Write(body)
	if err != nil {
		slog.ErrorContext(r.Context(), "cannot write response", "error", err)
	}
}

func server(opts *Options, store map[string][]byte) *http.Server {
	mux := http.NewServeMux()
	// Setup and endpoint to serve the public keys JWK set.
	mux.HandleFunc("GET /", func(w http.ResponseWriter, req *http.Request) {
		slog.InfoContext(req.Context(), "GET", "path", req.URL.Path)
		data, ok := store[req.URL.Path]
		if ok {
			respond(w, req, http.StatusOK, data)
		} else {
			respond(w, req, http.StatusNotFound, nil)
		}
	})

	setter := func(w http.ResponseWriter, req *http.Request) {
		slog.InfoContext(req.Context(), req.Method, "path", req.URL.Path)
		defer func(req *http.Request) {
			err := req.Body.Close()
			if err != nil {
				slog.ErrorContext(req.Context(), "cannot close request", "error", err)
			}
		}(req)

		var err error
		store[req.URL.Path], err = io.ReadAll(req.Body)
		if err != nil {
			respond(w, req, http.StatusInternalServerError, nil)
			slog.ErrorContext(req.Context(), "cannot read request", "error", err)
			return
		}

		respond(w, req, http.StatusCreated, nil)
	}

	mux.HandleFunc("POST /", setter)
	mux.HandleFunc("PUT /", setter)

	mux.HandleFunc("DELETE /", func(w http.ResponseWriter, req *http.Request) {
		slog.InfoContext(req.Context(), "DELETE", "path", req.URL.Path)
		_, ok := store[req.URL.Path]
		if ok {
			delete(store, req.URL.Path)
			respond(w, req, http.StatusOK, nil)
		} else {
			respond(w, req, http.StatusNotFound, nil)
		}
	})

	const (
		readHeaderTimeout = 100 * time.Millisecond
		readTimeout       = 5 * time.Second
		writeTimeout      = 10 * time.Second
		idleTimeout       = 10 * time.Second
	)

	return &http.Server{
		Addr:              fmt.Sprintf(":%v", opts.Port),
		Handler:           mux,
		ReadHeaderTimeout: readHeaderTimeout,
		ReadTimeout:       readTimeout,
		WriteTimeout:      writeTimeout,
		IdleTimeout:       idleTimeout,
	}
}

func run(
	srv *http.Server,
	listener net.Listener,
	stop chan os.Signal,
	serveErr chan error,
	logger *slog.Logger,
	timeout time.Duration,
) (string, error) {
	// Listen for signals. Interrupt captures ^C on all systems.
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)

	// Serve requests in a separate goroutine.
	go func() {
		logger.Info("server starting", "address", listener.Addr().String())
		defer close(serveErr)
		err := srv.Serve(listener)
		if !errors.Is(err, http.ErrServerClosed) {
			serveErr <- err
		}
	}()

	select {
	case <-stop:
		// Interrupt or termination signal. Create a timeout for shutdown.
		logger.Info("server shutting down", slog.Duration("timeout", timeout))
		ctx, cancel := context.WithTimeout(context.Background(), timeout)
		defer cancel()

		// Shutdown with the timeout to wait for requests to finish.
		srv.SetKeepAlivesEnabled(false)
		if err := srv.Shutdown(ctx); err != nil {
			logger.Error("server shutdown failed", "error", err)
			return "server shutdown failed", err
		}

		logger.Info("server shut down")
	case err := <-serveErr:
		if err != nil {
			logger.Error("server failed", "error", err)
			return "server failed", err
		}
	}

	return "", nil
}
