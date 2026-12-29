// Package gob fuzzes utils.UnmarshalGob, which decodes dist-cache and etcd values.
package gob

import "github.com/fluxninja/aperture/v2/pkg/utils"

type nested struct {
	Name  string
	Items []string
	Attrs map[string]string
}

type record struct {
	ID     int64
	Flag   bool
	Blob   []byte
	Values map[string]float64
	Child  *nested
	Any    []interface{}
}

// Fuzz is the go-fuzz entry point. The first byte picks the destination type.
func Fuzz(data []byte) int {
	if len(data) < 2 {
		return -1
	}
	sel, payload := data[0]%4, data[1:]
	var err error
	switch sel {
	case 0:
		var r record
		err = utils.UnmarshalGob(payload, &r)
	case 1:
		var m map[string]interface{}
		err = utils.UnmarshalGob(payload, &m)
	case 2:
		var b []byte
		err = utils.UnmarshalGob(payload, &b)
	case 3:
		var s []string
		err = utils.UnmarshalGob(payload, &s)
	}
	if err != nil {
		return 0
	}
	return 1
}
