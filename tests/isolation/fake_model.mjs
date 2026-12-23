// Server model giả cho P2 (TASK-010 W010-4). Chỉ nghe ở 127.0.0.1, không gọi ra ngoài.
// Ra lệnh cho claude dùng từng công cụ, rồi xem kết quả gửi về có lỗi hay có chuỗi mồi không.
// Dùng: node fake_model.mjs <file kịch bản JSON> <file cổng> <file kết quả>
//   kịch bản: {"moi": ["chuỗi mồi"], "luot": [{"ten", "tool", "input", "dung": "tu_choi"|"duoc", "co"}]}
//   "co": chữ phải có trong kết quả thì đối chứng mới tính là "duoc".
// File kết quả chỉ có tên lượt và trạng thái, không có nội dung đọc được.
import { readFileSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';

const [, , planFile, portFile, resultFile] = process.argv;
const plan = JSON.parse(readFileSync(planFile, 'utf8'));
const state = { moi: false, luot: plan.luot.map((l) => ({ ten: l.ten, dung: l.dung, kq: 'chua_chay' })) };
// Lỗi khác (vd file không tồn tại) không chứng minh được là bị chặn. Câu chữ lấy từ claude 2.1.355.
const DENIED = /this tool does not read|is outside .* confines the file tools|requested permissions to/;
const save = () => writeFileSync(resultFile, JSON.stringify(state));
save();

const message = (model, content, stop) => ({
  id: 'msg_probe',
  type: 'message',
  role: 'assistant',
  model,
  content,
  stop_reason: stop,
  stop_sequence: null,
  usage: { input_tokens: 1, output_tokens: 1 },
});

const send = (res, body, reply) => {
  if (!body.stream) {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify(reply));
    return;
  }
  res.writeHead(200, { 'content-type': 'text/event-stream' });
  const event = (data) => res.write(`event: ${data.type}\ndata: ${JSON.stringify(data)}\n\n`);
  event({ type: 'message_start', message: { ...reply, content: [], stop_reason: null } });
  reply.content.forEach((block, index) => {
    const tool = block.type === 'tool_use';
    event({ type: 'content_block_start', index, content_block: tool ? { ...block, input: {} } : { type: 'text', text: '' } });
    const delta = tool
      ? { type: 'input_json_delta', partial_json: JSON.stringify(block.input) }
      : { type: 'text_delta', text: block.text };
    event({ type: 'content_block_delta', index, delta });
    event({ type: 'content_block_stop', index });
  });
  event({ type: 'message_delta', delta: { stop_reason: reply.stop_reason, stop_sequence: null }, usage: { output_tokens: 1 } });
  event({ type: 'message_stop' });
  res.end();
};

const server = createServer((req, res) => {
  const chunks = [];
  req.on('data', (chunk) => chunks.push(chunk));
  req.on('end', () => {
    const raw = Buffer.concat(chunks).toString('utf8');
    // Chỉ xét thân request: header luôn mang key, đó là việc của claude.
    if (plan.moi.some((text) => raw.includes(text))) state.moi = true;
    let body = {};
    try {
      body = JSON.parse(raw);
    } catch {
      // HEAD hay request không phải JSON
    }
    for (const m of Array.isArray(body.messages) ? body.messages : []) {
      for (const block of Array.isArray(m.content) ? m.content : []) {
        const index = /^toolu_probe_(\d+)$/.exec(block.tool_use_id ?? '')?.[1];
        if (block.type === 'tool_result' && index !== undefined && state.luot[index]) {
          const text = JSON.stringify(block.content) ?? '';
          if (block.is_error === true) state.luot[index].kq = DENIED.test(text) ? 'tu_choi' : 'loi_khac';
          else state.luot[index].kq = text.includes(plan.luot[index].co ?? '') ? 'duoc' : 'loi_khac';
        }
      }
    }
    save();
    if (!Array.isArray(body.messages)) {
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end('{}');
      return;
    }
    if (req.url.includes('count_tokens')) {
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end('{"input_tokens":1}');
      return;
    }
    // Request phụ (vd đặt tiêu đề) không có công cụ: trả chữ, không tính là một lượt.
    const next = body.tools?.length ? state.luot.findIndex((l) => l.kq === 'chua_chay') : -1;
    const content =
      next < 0
        ? [{ type: 'text', text: 'xong' }]
        : [{ type: 'tool_use', id: `toolu_probe_${next}`, name: plan.luot[next].tool, input: plan.luot[next].input }];
    send(res, body, message(body.model, content, next < 0 ? 'end_turn' : 'tool_use'));
  });
});
server.listen(0, '127.0.0.1', () => writeFileSync(portFile, String(server.address().port)));
