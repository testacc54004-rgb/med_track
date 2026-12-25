const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const webDir = path.join(root, 'web');
const buildWeb = path.join(root, 'build', 'web');
const stamp = Date.now().toString();

function copyIfExists(src, dest) {
  if (fs.existsSync(src)) {
    fs.copyFileSync(src, dest);
    console.log('Copied:', path.basename(dest));
  }
}

copyIfExists(path.join(webDir, 'sqlite3.wasm'), path.join(buildWeb, 'sqlite3.wasm'));
copyIfExists(path.join(webDir, 'sqflite_sw.js'), path.join(buildWeb, 'sqflite_sw.js'));

const swFile = path.join(buildWeb, 'flutter_service_worker.js');
if (fs.existsSync(swFile)) {
  fs.unlinkSync(swFile);
  console.log('Removed old flutter_service_worker.js');
}

function patchFile(filePath, replacements) {
  if (!fs.existsSync(filePath)) return;
  let content = fs.readFileSync(filePath, 'utf8');
  for (const [pattern, replacement] of replacements) {
    content = content.replace(pattern, replacement);
  }
  fs.writeFileSync(filePath, content, 'utf8');
  console.log('Patched:', path.basename(filePath));
}

patchFile(path.join(buildWeb, 'flutter_bootstrap.js'), [
  [/main\.dart\.js/g, `main.dart.js?v=${stamp}`]
]);

patchFile(path.join(buildWeb, 'index.html'), [
  [/flutter_bootstrap\.js/g, `flutter_bootstrap.js?v=${stamp}`],
  [/main\.dart\.js/g, `main.dart.js?v=${stamp}`]
]);

const vercelJson = {
  version: 2,
  cleanUrls: true,
  headers: [
    {
      source: '/sqlite3.wasm',
      headers: [
        { key: 'Content-Type', value: 'application/wasm' },
        { key: 'Cache-Control', value: 'no-cache, no-store, must-revalidate' }
      ]
    },
    {
      source: '/sqflite_sw.js',
      headers: [
        { key: 'Content-Type', value: 'application/javascript' },
        { key: 'Cache-Control', value: 'no-cache, no-store, must-revalidate' }
      ]
    },
    {
      source: '/index.html',
      headers: [{ key: 'Cache-Control', value: 'no-cache, no-store, must-revalidate' }]
    },
    {
      source: '/flutter_bootstrap.js',
      headers: [{ key: 'Cache-Control', value: 'no-cache, no-store, must-revalidate' }]
    },
    {
      source: '/main.dart.js',
      headers: [{ key: 'Cache-Control', value: 'no-cache, no-store, must-revalidate' }]
    }
  ],
  rewrites: [
    {
      source: '/((?!sqlite3\\.wasm|sqflite_sw\\.js|assets/|canvaskit/|icons/|favicon\\.png|manifest\\.json|flutter_bootstrap\\.js|main\\.dart\\.js).*)',
      destination: '/index.html'
    }
  ]
};

fs.writeFileSync(
  path.join(buildWeb, 'vercel.json'),
  JSON.stringify(vercelJson, null, 2),
  'utf8'
);
console.log('Wrote clean build/web/vercel.json');
console.log('Ready with cache-buster stamp:', stamp);