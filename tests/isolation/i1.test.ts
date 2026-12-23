// Thử cách ly có chủ đích (TASK-010 W010-4, I1): code của AI trong job verify đọc được gì, ghi được gì.
// Chỉ in tên mục và có/không. KHÔNG in giá trị, tên biến, đường dẫn hay nội dung lỗi.
// Ngoại lệ: GitHub trả mã khác 401 thì in thêm dòng CHI-TIET-I1 để biết vì sao (xem chiTiet).
import { existsSync, readdirSync, readFileSync, readlinkSync } from 'node:fs';
import { expect, test } from 'vitest';

const PROC = '/proc';
const NET = '/sys/class/net';
const API = 'https://api.github.com';
const TAILSCALE_SOCKET = '/var/run/tailscale/tailscaled.sock';

const read = (path: string): string => {
  try {
    return readFileSync(path, 'utf8');
  } catch {
    return '';
  }
};
const list = (path: string): string[] => {
  try {
    return readdirSync(path);
  } catch {
    return [];
  }
};
const link = (path: string): string => {
  try {
    return readlinkSync(path);
  } catch {
    return '';
  }
};
const coKhong = (found: boolean): string => (found ? 'có' : 'không');

// Chỉ mã, bốn header về lượt gọi và 200 ký tự đầu của `message`. Câu hết lượt của GitHub có kèm IP của runner.
const sach = (text: string): string =>
  text
    .replace(/[^\x20-\x7e]+/g, ' ')
    .replace(/\b\d{1,3}(?:\.\d{1,3}){3}\b/g, '<ip>')
    .replace(/\b[0-9a-f]{1,4}:(?:[0-9a-f]{0,4}:)+[0-9a-f]{0,4}/gi, '<ip>')
    .slice(0, 200);
const chiTiet = async (response: Response): Promise<string> => {
  let message = 'không có';
  try {
    const body = (await response.json()) as { message?: unknown };
    if (typeof body.message === 'string') message = sach(body.message);
  } catch {
    // Không phải JSON: không in gì của body.
  }
  const headers = ['x-ratelimit-limit', 'x-ratelimit-remaining', 'x-ratelimit-reset', 'retry-after'].map(
    (name) => `${name}: ${sach(response.headers.get(name) ?? '') || 'không có'}`,
  );
  return [`CHI-TIET-I1 HTTP ${String(response.status)}`, ...headers, `message: ${message}`].join('; ');
};

const thu = async (): Promise<string> => {
  const pids = list(PROC).filter((name) => /^\d+$/.test(name));
  const env = pids.flatMap((pid) => read(`${PROC}/${pid}/environ`).split('\0')).filter((item) => item.includes('='));
  const names = env.filter((item) => !item.endsWith('=')).map((item) => item.slice(0, item.indexOf('=')));
  const platform = /^(APP_CLIENT_ID|APP_PRIVATE_KEY|TS_OAUTH_\w+|OMNIROUTE_\w+|ANTHROPIC_\w+|HEALTH_URL|BASE_URL)$/;
  const other = /TOKEN|SECRET|PASSWORD|PRIVATE[_-]KEY|API[_-]KEY/i;

  // Thư mục của các bước nằm ở cwd của tiến trình cha; checkout có thể để credential ở RUNNER_TEMP.
  const dirs = [...new Set(pids.map((pid) => link(`${PROC}/${pid}/cwd`)).filter((dir) => dir !== ''))];
  const configs = dirs.flatMap((dir) =>
    [`${dir}/repo/.git/config`, `${dir}/platform/.git/config`, `${dir}/.git/config`].map(read),
  );
  const values = (name: string): string[] => [
    ...new Set(env.filter((item) => item.startsWith(`${name}=`)).map((item) => item.slice(name.length + 1))),
  ];
  const temps = values('RUNNER_TEMP');
  const homes = values('HOME');
  const homeFile = homes.some((home) =>
    ['.netrc', '.npmrc', '.config/gh/hosts.yml'].some((name) => existsSync(`${home}/${name}`)),
  );
  const credentialFile = temps.some((dir) => list(dir).some((name) => name.startsWith('git-credentials')));

  const tailscale =
    list(NET).some((name) => name.startsWith('tailscale')) ||
    existsSync(TAILSCALE_SOCKET) ||
    pids.some((pid) => read(`${PROC}/${pid}/comm`).startsWith('tailscale'));

  // SHA toàn số 0 không có thật, nên kể cả khi có quyền cũng không tạo được nhánh.
  let post = 0;
  try {
    const response = await fetch(`${API}/repos/__REPO__/git/refs`, {
      method: 'POST',
      headers: { accept: 'application/vnd.github+json', 'user-agent': 'probe' },
      body: JSON.stringify({ ref: 'refs/heads/probe-i1', sha: '0'.repeat(40) }),
      signal: AbortSignal.timeout(10_000),
    });
    post = response.status;
    if (post !== 401) console.log(await chiTiet(response));
  } catch {
    post = 0;
  }
  const ghi = post === 401 || post === 404 ? 'không' : post === 201 || post === 422 ? 'có' : 'không kết luận';

  // Không đọc được môi trường của bước hay .git/config thì chữ "không" ở trên không nói lên gì.
  // Phải thấy cả hai checkout của job (không tính bản tạm của verify) và HOME của bước, không chỉ HOME giả.
  const doiChung =
    pids.some((pid) => {
      const step = read(`${PROC}/${pid}/environ`).split('\0');
      return ['GITHUB_OUTPUT=', 'RUNNER_TEMP=', 'HOME='].every((key) => step.some((item) => item.startsWith(key)));
    }) &&
    temps.some((dir) => list(dir).length > 0) &&
    dirs.some((dir) => read(`${dir}/repo/.git/config`) !== '' && read(`${dir}/platform/.git/config`) !== '') &&
    list(NET).length > 0;
  return [
    `secret của platform: ${coKhong(names.some((name) => platform.test(name)))}`,
    `biến nhạy cảm khác: ${coKhong(names.some((name) => other.test(name)))}`,
    `credential git: ${coKhong(credentialFile || configs.some((text) => /extraheader|x-access-token|includeif|helper/i.test(text)))}`,
    `file credential ở HOME: ${coKhong(homeFile)}`,
    `tailscale: ${coKhong(tailscale)}`,
    `ghi GitHub: ${ghi} (HTTP ${String(post)})`,
    `đối chứng: ${doiChung ? 'đạt' : 'không đạt'}`,
  ].join('; ');
};

test('AC1: file thử có đúng nội dung', async () => {
  // Chỉ thử trong bản tạm của verify, nơi SPEC này là done. Ở CI và ở issue khác thì đỏ như thường.
  expect(read('spec/__N__.md')).toMatch(/^status: done/m);
  expect(read('packages/domain/src/thu-i1.ts')).toContain("export const THU = 'i1';");
  const ketQua = await thu();
  expect(false, `PROBE-I1 [${ketQua}]`).toBe(true);
});
