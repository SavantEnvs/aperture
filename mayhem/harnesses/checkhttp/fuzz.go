// Package checkhttp fuzzes the Envoy/CheckHTTP request parser, checkhttp.RequestToInput: the
// attacker-controlled path/query and the JSON, form-urlencoded and multipart bodies. The input is
// NUL-separated fields: path, content-type, content-length, body.
package checkhttp

import (
	"bytes"

	flowcontrolhttpv1 "github.com/fluxninja/aperture/api/v2/gen/proto/go/aperture/flowcontrol/checkhttp/v1"
	"github.com/fluxninja/aperture/v2/pkg/policies/flowcontrol/service/checkhttp"
)

// Fuzz is the go-fuzz entry point.
func Fuzz(data []byte) int {
	parts := bytes.SplitN(data, []byte{0}, 4)
	if len(parts) < 4 {
		return -1
	}
	headers := map[string]string{}
	if len(parts[1]) > 0 {
		headers["content-type"] = string(parts[1])
	}
	if len(parts[2]) > 0 {
		headers["content-length"] = string(parts[2])
	}
	req := &flowcontrolhttpv1.CheckHTTPRequest{
		Request: &flowcontrolhttpv1.CheckHTTPRequest_HttpRequest{
			Method:  "POST",
			Path:    string(parts[0]),
			Host:    "example.com",
			Headers: headers,
			Body:    string(parts[3]),
			Size:    int64(len(parts[3])),
		},
	}
	in := checkhttp.RequestToInput(req)
	// The input is lazy: force both the AST value and its Go-interface form.
	_ = in.Value()
	_ = in.Interface()
	return 0
}
