// Package aperture fuzzes the config decoders (YAML/JSON/protobuf unmarshallers, Duration).
// The first byte selects the decoder; the rest is the payload.
package aperture

import (
	policylangv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/policy/language/v1"
	"github.com/fluxninja/aperture/v2/pkg/config"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	if len(data) < 2 {
		return -1
	}
	sel, payload := data[0]%6, data[1:]
	switch sel {
	case 0:
		var p policylangv1.Policy
		_ = config.UnmarshalYAML(payload, &p)
	case 1:
		var p policylangv1.Policy
		_ = config.UnmarshalJSON(payload, &p)
	case 2:
		// UnmarshalYAML (SetDefaults) only accepts struct targets.
		var c policylangv1.Classifier
		_ = config.UnmarshalYAML(payload, &c)
	case 3:
		u, err := config.NewProtobufUnmarshaller(payload)
		if err != nil {
			return 0
		}
		var p policylangv1.Policy
		_ = u.Unmarshal(&p)
	case 4:
		var d config.Duration
		_ = d.UnmarshalJSON(payload)
	case 5:
		u, err := config.KoanfUnmarshallerConstructor{ConfigFormat: config.YAML}.NewKoanfUnmarshaller(payload)
		if err != nil {
			return 0
		}
		var p policylangv1.Policy
		_ = u.Unmarshal(&p)
	}
	return 0
}
