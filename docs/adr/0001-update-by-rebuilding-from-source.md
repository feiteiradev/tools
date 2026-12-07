# Updates rebuild the app from source

The app has no paid Apple Developer ID, so a downloaded build would trip Gatekeeper on every Update. Instead, an Update fast-forwards the local checkout to the newest Version tag and runs `install.sh`, which builds and installs the app on the user's own Mac. This assumes a single user with Xcode installed; if the app is ever shared with others, switch to signed, notarized builds from GitHub Releases (e.g. via Sparkle).

## Considered Options

- **GitHub Releases + Sparkle**: the standard route, but needs a signing key, a CI build, and a Developer ID to avoid Gatekeeper warnings.
- **GitHub Releases + a small built-in checker**: less code than Sparkle, same Gatekeeper problem.
