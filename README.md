kv-rest
=======

kv-rest is an incredibly simple (dare I say brain-dead?) little key/value RESt
service. `POST` to any path to create or update a value at that path, `GET`
to retrieve the value at the path. The service simply keeps the data in a hash
map in memory keyed on the path.

> [!CAUTION]
>
> ## Do Not Use in Production
>
> This is not a serious app. It's designed exclusively for testing and
> demoing. It stores no data, releases all values on shutdown, and provides no
> authentication.
>
> **You have been warned.**

## Usage

kv-rest takes only a single argument `--version` (or just `version`), which
causes it to print the version information and exit:

```console
kv-rest --version
kv-rest version v0.1.0 (0903349)
```

## Installation

### Source

Use [Go] to compile and install from source:

```sh
go install github.com/theory/kv-rest@latest
```

### Docker

Fetch the Docker image to run it locally:

```sh
docker pull ghcr.io/theory/kv-rest
```

### Ubi

Install the [universal binary installer (ubi)][ubi] and use it to install
`kv-rest` and many other tools:

```sh
ubi --project theory/kv-rest --in ~/bin
```

## Quick Start

Start kv-rest on port 8001:

```sh
env KVREST_PORT=8001 kv-rest
```

Or in Docker:

```sh
docker run -d -p 8001:80 --name kv-rest ghcr.io/theory/kv-rest
```

To create a value at some path, simply `POST` or `PUT` data to it:

```sh
curl -d "my data" https://localhost:8001/foo/bar
```

`GET` the same path to retrieve the value:

```sh
curl https://localhost:8001/foo/bar
```

`DELETE` the path to delete the value:

```sh
curl -X DELETE https://localhost:8001/foo/bar
```

## Configuration

kv-rest may be configured through the use of the following environment
variables:

### KVREST_PORT

The port on which kv-rest will listen. Defaults to `80`.

  [Go]: https://go.dev "The Go Programming Language"
  [ubi]: https://github.com/houseabsolute/ubi
  [Resource Owner Password Credentials Grant]: https://datatracker.ietf.org/doc/html/rfc6749#section-4.3
