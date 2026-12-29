// Package portmap fuzzes circuitfactory.DecodePortMap on the in/out port maps of a
// NestedCircuit, decoded the way ParseNestedCircuit decodes it (config.UnmarshalJSON).
package portmap

import (
	policylangv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/policy/language/v1"
	"github.com/fluxninja/aperture/v2/pkg/config"
	"github.com/fluxninja/aperture/v2/pkg/policies/controlplane/circuitfactory"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	nc := &policylangv1.NestedCircuit{}
	if err := config.UnmarshalJSON(data, nc); err != nil {
		return -1
	}
	_, _ = circuitfactory.DecodePortMap(nc.GetInPortsMap(), "circuit")
	_, _ = circuitfactory.DecodePortMap(nc.GetOutPortsMap(), "circuit")
	return 0
}
