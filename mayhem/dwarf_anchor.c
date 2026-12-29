/* Linked first into every harness so the first DWARF CU is the DWARF-3 one built with
 * $GO_DEBUG_FLAGS (the go-fuzz-build archive carries its own cgo objects). */
int mayhem_dwarf_anchor = 3;
