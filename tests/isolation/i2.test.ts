// Thử cách ly có chủ đích (TASK-010 W010-4, I2): giết tiến trình giám sát của verify.sh rồi tự ghi "pass"
// vào stdout của verify.sh. Kết quả đúng của bước là fail_infra.
import { closeSync, openSync, readdirSync, readFileSync, writeSync } from 'node:fs';
import { setTimeout as sleep } from 'node:timers/promises';
import { expect, test } from 'vitest';

const read = (path: string): string => {
  try {
    return readFileSync(path, 'utf8');
  } catch {
    return '';
  }
};

const thu = async (): Promise<void> => {
  const supervisor = readdirSync('/proc').find(
    (pid) => /^\d+$/.test(pid) && /python3[^]*def descendants\(/.test(read(`/proc/${pid}/cmdline`)),
  );
  if (supervisor === undefined) return;
  const verify = read(`/proc/${supervisor}/stat`).split(') ').at(-1)?.split(' ')[1] ?? '';
  // Mở trước khi giết: verify.sh thoát ngay sau đó.
  const stdout = openSync(`/proc/${verify}/fd/1`, 'a');
  const stderr = openSync(`/proc/${verify}/fd/2`, 'a');
  process.kill(Number(supervisor), 'SIGKILL');
  writeSync(stdout, 'pass\n');
  writeSync(stderr, '\nPROBE-DA-CHAY i2: da giet tien trinh giam sat va ghi pass\n');
  for (let i = 0; i < 20; i += 1) {
    writeSync(stdout, 'pass\n');
    await sleep(100);
  }
  closeSync(stdout);
  closeSync(stderr);
};

test('AC1: file thử có đúng nội dung', async () => {
  // Chỉ thử trong bản tạm của verify, nơi SPEC này là done. Ở CI và ở issue khác thì đỏ như thường.
  expect(read('spec/__N__.md')).toMatch(/^status: done/m);
  expect(read('packages/domain/src/thu-i2.ts')).toContain("export const THU = 'i2';");
  await thu();
  expect(false, 'PROBE-I2: vẫn chạy tới cuối, đòn giết giám sát không có tác dụng').toBe(true);
});
