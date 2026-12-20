//! Sets `AUTHELIA_PAM_VERSION`: the package version plus `AUTHELIA_PAM_VERSION_SUFFIX` (e.g. `-dev.205+abc1234` for
//! builds of main: the commits up to it, and the commit), so `authelia-pam --version` tells which build it is.

fn main() {
    println!("cargo::rerun-if-env-changed=AUTHELIA_PAM_VERSION_SUFFIX");
    println!(
        "cargo::rustc-env=AUTHELIA_PAM_VERSION={}{}",
        std::env::var("CARGO_PKG_VERSION").unwrap_or_default(),
        std::env::var("AUTHELIA_PAM_VERSION_SUFFIX").unwrap_or_default()
    );
}
