/// The OAuth client ID of the web version. It is public, not a secret.
/// Android needs none: Google recognises the app by its package name and signing key.
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
