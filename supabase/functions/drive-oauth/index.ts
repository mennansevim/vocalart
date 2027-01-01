import { createOAuthHandler, googleExchange } from "../_shared/oauth_core.ts";
import {
  admin, anonKey, clientId, clientSecret, devDrive, driveRedirectUri,
  driveResultUrl, driveWith, stateSecret, supabaseUrl,
} from "../_shared/env.ts";

const handle = createOAuthHandler({
  supabaseUrl,
  anonKey,
  admin,
  clientId: devDrive ? "dev" : clientId,
  clientSecret,
  stateSecret,
  redirectUri: driveRedirectUri,
  exchange: devDrive
    ? async () => ({ refresh: "dev", access: "dev", email: "yerel-drive@dev.local" })
    : googleExchange(clientId, clientSecret, driveRedirectUri),
  driveWith,
  now: () => Date.now(),
  devConsent: !!devDrive,
  resultUrl: driveResultUrl,
});

Deno.serve(handle);
