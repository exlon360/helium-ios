use adblock::lists::{ParseOptions, RuleTypes};
use adblock::FilterSet;
use std::ffi::{c_char, CString};
use std::ptr;
use std::slice;

const ENGINE_VERSION: &[u8] = b"adblock-rust 0.12.5 (BraveCore iOS)\0";
const MAX_CONTENT_BLOCKING_RULES: usize = 150_000;

/// An owned conversion result. `json` and `error` are mutually exclusive and
/// must be released with `helium_brave_conversion_free`.
#[repr(C)]
pub struct HeliumBraveConversion {
    pub json: *mut c_char,
    pub error: *mut c_char,
    pub rule_count: usize,
    pub converted_filter_count: usize,
    pub was_truncated: u8,
}

impl HeliumBraveConversion {
    fn success(
        json: String,
        rule_count: usize,
        converted_filter_count: usize,
        was_truncated: bool,
    ) -> Self {
        match CString::new(json) {
            Ok(json) => Self {
                json: json.into_raw(),
                error: ptr::null_mut(),
                rule_count,
                converted_filter_count,
                was_truncated: u8::from(was_truncated),
            },
            Err(_) => Self::failure("Brave generated JSON containing an unexpected NUL byte"),
        }
    }

    fn failure(message: &str) -> Self {
        let sanitized = message.replace('\0', " ");
        let error = CString::new(sanitized)
            .expect("sanitized error message cannot contain NUL")
            .into_raw();
        Self {
            json: ptr::null_mut(),
            error,
            rule_count: 0,
            converted_filter_count: 0,
            was_truncated: 0,
        }
    }
}

/// Converts ABP/uBO filter text with Brave's adblock-rust iOS content-blocking
/// converter. `rule_types` is 0 for all rules, 1 for network rules only, or 2
/// for cosmetic rules only.
///
/// # Safety
///
/// `input` must point to `length` readable bytes for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn helium_brave_convert_filter_list(
    input: *const u8,
    length: usize,
    rule_types: u32,
) -> HeliumBraveConversion {
    if input.is_null() && length != 0 {
        return HeliumBraveConversion::failure("Filter input pointer was null");
    }

    let bytes = if length == 0 {
        &[]
    } else {
        // SAFETY: The caller contract requires a readable buffer of `length` bytes.
        unsafe { slice::from_raw_parts(input, length) }
    };
    let filter_text = match std::str::from_utf8(bytes) {
        Ok(value) => value,
        Err(error) => {
            return HeliumBraveConversion::failure(&format!(
                "Filter list was not valid UTF-8: {error}"
            ))
        }
    };

    let rule_types = match rule_types {
        0 => RuleTypes::All,
        1 => RuleTypes::NetworkOnly,
        2 => RuleTypes::CosmeticOnly,
        _ => return HeliumBraveConversion::failure("Unknown Brave rule-type selection"),
    };

    let mut filter_set = FilterSet::new(true);
    filter_set.add_filter_list(
        filter_text,
        ParseOptions {
            rule_types,
            ..ParseOptions::default()
        },
    );

    let (mut rules, filters_used) = match filter_set.into_content_blocking() {
        Ok(result) => result,
        Err(()) => {
            return HeliumBraveConversion::failure(
                "Brave could not convert the filter set to Apple content-blocking rules",
            )
        }
    };
    // This matches BraveCore's iOS bridge and WebKit's current hard limit. The
    // converter's last rule protects first-party top-level documents, so keep
    // it when the supported subset is too large.
    let was_truncated = rules.len() > MAX_CONTENT_BLOCKING_RULES;
    if was_truncated {
        let last = rules.len() - 1;
        rules.swap(last, MAX_CONTENT_BLOCKING_RULES - 1);
        rules.truncate(MAX_CONTENT_BLOCKING_RULES);
    }
    let rule_count = rules.len();
    let converted_filter_count = filters_used.len();
    match serde_json::to_string(&rules) {
        Ok(json) => HeliumBraveConversion::success(
            json,
            rule_count,
            converted_filter_count,
            was_truncated,
        ),
        Err(error) => HeliumBraveConversion::failure(&format!(
            "Brave rules could not be serialized: {error}"
        )),
    }
}

/// Releases both strings owned by a conversion result. Passing a previously
/// freed result is invalid; null members are accepted.
///
/// # Safety
///
/// Any non-null pointers must originate from `helium_brave_convert_filter_list`.
#[no_mangle]
pub unsafe extern "C" fn helium_brave_conversion_free(result: HeliumBraveConversion) {
    if !result.json.is_null() {
        // SAFETY: The pointer was allocated by CString::into_raw in this library.
        drop(unsafe { CString::from_raw(result.json) });
    }
    if !result.error.is_null() {
        // SAFETY: The pointer was allocated by CString::into_raw in this library.
        drop(unsafe { CString::from_raw(result.error) });
    }
}

#[no_mangle]
pub extern "C" fn helium_brave_adblock_version() -> *const c_char {
    ENGINE_VERSION.as_ptr().cast()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn converts_network_rules_and_exceptions_in_brave_order() {
        let input = b"||ads.example^$third-party\n@@||ads.example/allowed.js$script\n";
        let result = unsafe {
            helium_brave_convert_filter_list(input.as_ptr(), input.len(), 0)
        };
        assert!(result.error.is_null());
        assert!(!result.json.is_null());
        assert_eq!(result.converted_filter_count, 2);

        let json = unsafe { std::ffi::CStr::from_ptr(result.json) }
            .to_str()
            .unwrap();
        let rules: serde_json::Value = serde_json::from_str(json).unwrap();
        let rules = rules.as_array().unwrap();
        assert!(rules.iter().any(|rule| rule["action"]["type"] == "block"));
        let ignore_index = rules
            .iter()
            .position(|rule| rule["action"]["type"] == "ignore-previous-rules")
            .unwrap();
        let block_index = rules
            .iter()
            .position(|rule| rule["action"]["type"] == "block")
            .unwrap();
        assert!(ignore_index > block_index);
        unsafe { helium_brave_conversion_free(result) };
    }

    #[test]
    fn rejects_invalid_utf8_without_panicking() {
        let input = [0xff_u8];
        let result = unsafe {
            helium_brave_convert_filter_list(input.as_ptr(), input.len(), 0)
        };
        assert!(result.json.is_null());
        assert!(!result.error.is_null());
        unsafe { helium_brave_conversion_free(result) };
    }
}
