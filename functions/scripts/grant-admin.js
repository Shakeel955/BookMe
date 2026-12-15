const {applicationDefault, initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');

async function main() {
  const [projectId, uid, action = 'grant'] = process.argv.slice(2);
  if (!projectId || !uid || !['grant', 'revoke'].includes(action)) {
    throw new Error('Usage: npm run grant-admin -- <project-id> <staff-user-uid> [grant|revoke]');
  }
  initializeApp(process.env.FIREBASE_AUTH_EMULATOR_HOST
    ? {projectId}
    : {credential: applicationDefault(), projectId});
  const auth = getAuth();
  const account = await auth.getUser(uid);
  if (action === 'grant' && (!account.emailVerified || account.disabled)) {
    throw new Error('Grant access only to an active staff account with a verified email.');
  }
  const claims = {...account.customClaims};
  if (action === 'grant') claims.admin = true;
  else delete claims.admin;
  await auth.setCustomUserClaims(account.uid, claims);
  if (action === 'revoke') await auth.revokeRefreshTokens(account.uid);
  console.log(action === 'grant' ? 'Administrator access granted.' : 'Administrator access revoked.');
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
