// Package migrations nhúng các file SQL migration vào binary.
package migrations

import "embed"

//go:embed *.sql
var FS embed.FS
