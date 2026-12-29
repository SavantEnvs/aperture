// Package selector fuzzes flow-control selector and label-matcher compilation.
package selector

import (
	policylangv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/policy/language/v1"
	"github.com/fluxninja/aperture/v2/pkg/config"
	"github.com/fluxninja/aperture/v2/pkg/policies/flowcontrol/selectors"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	s := &policylangv1.Selector{}
	if err := config.UnmarshalYAML(data, s); err != nil {
		return -1
	}
	sels, err := selectors.FromSelectors([]*policylangv1.Selector{s}, "default")
	if err != nil {
		return 0
	}
	for _, sel := range sels {
		_ = sel.LabelMatcher()
		_ = sel.ControlPointID()
	}
	return 0
}
