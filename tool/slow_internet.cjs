// Stands between the app and the local Firestore emulator and behaves like mobile internet:
// everything takes a while, and the line can be cut. The live checks use it when it runs.
//
//     node tool/slow_internet.cjs
//
// It only listens on this computer. GET http://127.0.0.1:8788/cut?ms=6000 cuts the line.
const http = require('node:http');
const net = require('node:net');

const wait = 60; // milliseconds in each direction
const open = new Set();
let cutUntil = 0;

function later(from, to) {
  // Keeps the order, because every piece waits equally long.
  from.on('data', (piece) => setTimeout(() => to.writable && to.write(piece), wait));
  from.on('end', () => setTimeout(() => to.end(), wait));
  from.on('error', () => to.destroy());
  from.on('close', () => setTimeout(() => to.destroy(), wait));
}

net
  .createServer((app) => {
    if (Date.now() < cutUntil) return app.destroy();
    const server = net.connect(8484, '127.0.0.1');
    for (const each of [app, server]) {
      open.add(each);
      each.on('close', () => open.delete(each));
    }
    later(app, server);
    later(server, app);
  })
  .listen(8787, '127.0.0.1');

http
  .createServer((request, response) => {
    const url = new URL(request.url, 'http://localhost');
    if (url.pathname === '/cut') {
      cutUntil = Date.now() + Math.min(Number(url.searchParams.get('ms')) || 0, 30000);
      for (const each of open) each.destroy();
    }
    response.writeHead(200, { 'Access-Control-Allow-Origin': '*' });
    response.end('ok');
  })
  .listen(8788, '127.0.0.1', () => console.log('Slow internet is ready.'));
