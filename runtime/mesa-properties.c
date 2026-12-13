// Adapter for the property and trace ABI used by the Android Mesa build.
// Only public NDK services are used. This library is local to Cheems' game process.
#include <android/trace.h>
#include <stdint.h>
#include <string.h>
#include <sys/system_properties.h>

static void read_value(void *out, const char *name, const char *value, uint32_t serial) {
    (void)name;
    (void)serial;
    strlcpy((char *)out, value, PROP_VALUE_MAX);
}
int property_get(const char *name, char *out, const char *fallback) {
    const prop_info *property = __system_property_find(name);
    *out = 0;
    if (property) __system_property_read_callback(property,read_value,out);
    if (!*out && fallback) strlcpy(out,fallback,PROP_VALUE_MAX);
    return (int)strlen(out);
}
uint64_t atrace_get_enabled_tags(void) { return ATrace_isEnabled() ? UINT64_MAX : 0; }
void atrace_begin_body(const char *label) { ATrace_beginSection(label); }
void atrace_end_body(void) { ATrace_endSection(); }
