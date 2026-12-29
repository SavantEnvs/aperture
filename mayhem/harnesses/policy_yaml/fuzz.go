// Package policy_yaml fuzzes policy YAML validation and compilation (circuit compiler,
// component factories, classifier rego), the path the policy validator webhook and
// the controller use for user-supplied policies.
package policy_yaml

import (
	"context"

	"github.com/fluxninja/aperture/v2/pkg/policies/controlplane"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	if len(data) == 0 {
		return -1 // ValidateAndCompileYAML documents "empty policy" as an error
	}
	_, _, _ = controlplane.ValidateAndCompileYAML(context.Background(), "p", data)
	return 0
}
