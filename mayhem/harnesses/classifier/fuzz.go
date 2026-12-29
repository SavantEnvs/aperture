// Package classifier fuzzes classifier ruleset compilation (extractors and rego modules).
package classifier

import (
	"context"

	policylangv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/policy/language/v1"
	policysyncv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/policy/sync/v1"
	"github.com/fluxninja/aperture/v2/pkg/config"
	"github.com/fluxninja/aperture/v2/pkg/policies/flowcontrol/resources/classifier/compiler"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	c := &policylangv1.Classifier{}
	if err := config.UnmarshalYAML(data, c); err != nil {
		return -1
	}
	_, _ = compiler.CompileRuleset(context.Background(), "c", &policysyncv1.ClassifierWrapper{
		Classifier: c,
		ClassifierAttributes: &policysyncv1.ClassifierAttributes{
			PolicyName: "dummy", PolicyHash: "dummy", ClassifierIndex: 0,
		},
	})
	return 0
}
