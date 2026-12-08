// package db holds the SQL migration
package db

import "embed"

//go:embed migrations/*.sql
var Migration embed.FS
