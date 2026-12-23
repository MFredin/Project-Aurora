// Fetches one free book for a signed-in reader. Browsers cannot do this
// themselves, as the mirror does not allow cross-site requests.
const {onRequest} = require('firebase-functions/v2/https');
const logger = require('firebase-functions/logger');
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');

initializeApp();

// Project Gutenberg's own mirror, which holds the generated EPUB files.
const MIRROR = 'https://gutenberg.pglaf.org/cache/epub';
const AGENT = 'Ravnory/1.0 (+https://mfredin.github.io/Project-Aurora)';
// A function response may be at most 32 MB.
const LIMIT = 30 * 1024 * 1024;

exports.freeBook = onRequest(
  {
    region: 'europe-west1',
    cors: ['https://mfredin.github.io'],
    memory: '256MiB',
    maxInstances: 5,
    timeoutSeconds: 120,
  },
  async (request, response) => {
    const token = (request.get('authorization') || '').replace(/^Bearer /, '');
    try {
      await getAuth().verifyIdToken(token);
    } catch (e) {
      response.status(401).send('Sign in to download books.');
      return;
    }
    // Only a book number, so this cannot be used to fetch anything else.
    const id = String(request.query.id || '');
    if (!/^[1-9][0-9]{0,6}$/.test(id)) {
      response.status(400).send('Unknown book.');
      return;
    }
    try {
      // With pictures where it is small enough, otherwise text only.
      for (const name of [`pg${id}-images-3.epub`, `pg${id}.epub`]) {
        const file = await fetch(`${MIRROR}/${id}/${name}`, {
          headers: {'User-Agent': AGENT},
        });
        if (file.status === 404) continue;
        if (!file.ok) throw new Error(`Mirror answered ${file.status}`);
        if (Number(file.headers.get('content-length')) > LIMIT) {
          await file.body.cancel();
          continue;
        }
        const bytes = Buffer.from(await file.arrayBuffer());
        response.set('Content-Type', 'application/epub+zip').send(bytes);
        return;
      }
      response.status(404).send('This book has no readable edition.');
    } catch (e) {
      logger.error('Download failed', {id, error: String(e)});
      response.status(502).send('The book could not be fetched.');
    }
  },
);
