use helium_brave_adblock::{
    helium_brave_conversion_free, helium_brave_convert_filter_list,
};
use std::ffi::CStr;

fn main() {
    let mut args = std::env::args_os().skip(1);
    let first = args.next();
    let (rule_type, mut paths): (u32, Vec<_>) = match first.as_deref().and_then(|value| value.to_str()) {
        Some("--cosmetic") => (2, args.collect()),
        Some("--all") => (0, args.collect()),
        Some("--network") => (1, args.collect()),
        _ => (1, first.into_iter().chain(args).collect()),
    };
    if paths.is_empty() {
        eprintln!(
            "usage: cargo run --example count_rules -- [--network|--cosmetic|--all] <filter-list> [...]"
        );
        std::process::exit(2);
    }

    let mut input = Vec::new();
    for path in paths.drain(..) {
        input.extend(std::fs::read(&path).expect("filter list should be readable"));
        input.push(b'\n');
    }

    let result = unsafe {
        helium_brave_convert_filter_list(input.as_ptr(), input.len(), rule_type)
    };
    if !result.error.is_null() {
        let error = unsafe { CStr::from_ptr(result.error) }.to_string_lossy();
        eprintln!("conversion failed: {error}");
        unsafe { helium_brave_conversion_free(result) };
        std::process::exit(1);
    }

    let json_bytes = unsafe { CStr::from_ptr(result.json) }.to_bytes().len();
    println!(
        "rules={} converted_filters={} truncated={} json_bytes={}",
        result.rule_count,
        result.converted_filter_count,
        result.was_truncated != 0,
        json_bytes
    );
    unsafe { helium_brave_conversion_free(result) };
}
