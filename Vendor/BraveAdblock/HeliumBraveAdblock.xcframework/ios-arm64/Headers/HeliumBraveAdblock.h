#ifndef HELIUM_BRAVE_ADBLOCK_H
#define HELIUM_BRAVE_ADBLOCK_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct HeliumBraveConversion {
    char *json;
    char *error;
    size_t rule_count;
    size_t converted_filter_count;
    uint8_t was_truncated;
} HeliumBraveConversion;

HeliumBraveConversion helium_brave_convert_filter_list(
    const uint8_t *input,
    size_t length,
    uint32_t rule_types
);

void helium_brave_conversion_free(HeliumBraveConversion result);

const char *helium_brave_adblock_version(void);

#ifdef __cplusplus
}
#endif

#endif
