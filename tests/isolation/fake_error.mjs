// Server giả luôn trả một mã lỗi, đếm số lần model được gọi. Chỉ nghe ở 127.0.0.1.
// Dùng: node fake_error.mjs <mã HTTP> <file cổng> <file đếm: mỗi POST /v1/messages một dòng>
import { appendFileSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';

const [, , status, portFile, countFile] = process.argv;
const type = status === '429' ? 'rate_limit_error' : 'api_error';
const server = createServer((req, res) => {
  req.resume();
  req.on('end', () => {
    if (req.method === 'POST' && req.url.split('?')[0] === '/v1/messages') appendFileSync(countFile, 'x\n');
    res.writeHead(Number(status), { 'content-type': 'application/json' });
    res.end(JSON.stringify({ type: 'error', error: { type, message: 'loi gia' } }));
  });
});
server.listen(0, '127.0.0.1', () => writeFileSync(portFile, String(server.address().port)));
