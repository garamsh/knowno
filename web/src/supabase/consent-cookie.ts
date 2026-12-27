/**
 * The cookie holding the id of the AI app's consent a signed-out visitor was sent from to `/login`,
 * which the proxy opens once they sign in (ADR 0126) and signing out drops.
 */
export const consentCookie = "smartman-oauth-consent";
