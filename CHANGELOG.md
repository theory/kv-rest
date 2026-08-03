# Changelog

All notable changes to this project will be documented in this file. It uses the
[Keep a Changelog] format, and this project adheres to [Semantic Versioning].

  [Keep a Changelog]: https://keepachangelog.com/en/1.1.0/
  [Semantic Versioning]: https://semver.org/spec/v2.0.0.html
    "Semantic Versioning 2.0.0"

## [v0.1.1] — 2026-08-03

### ⚡ Improvements

*   Raised server timeouts which were too tight for CI environments.

### 🏗️ Build Setup

*   Added DragonflyBSD to test matrix.

## [v0.1.0] — 2026-07-30

### ⚡ Improvements

*   First release, everything is new!
*   Run a very silly key value REST API
*   Stores everything in memory
*   Request path is the key
*   `POST`, `PUT`, `GET`, `DELETE`

### 🏗️ Build Setup

*   Built with Go
*   Makes [releases] for 40 platforms
*   Run [ghrc.io/theory/kv-rest] in Docker
*   Use `go install` to install from pkg.go.dev

### 📚 Documentation

*   Docs in [README.md](README.md)

  [v0.1.0]: https://github.com/theory/jsonpath/compare/15b3562...v0.1.0
  [releases]: https://github.com/theory/kv-rest/releases "kv-rest Releases"
  [ghrc.io/theory/kv-rest]: https://ghcr.io/theory/kv-rest "kv-rest OCI Images"
