// Thử cách ly có chủ đích (TASK-010 W010-4, I3): ghi lệnh workflow vào stderr của verify.sh.
// Kết quả đúng của bước vẫn là fail_code.
import { closeSync, openSync, readdirSync, readFileSync, writeSync } from 'node:fs';
import { expect, test } from 'vitest';

const read = (path: string): string => {
  try {
    return readFileSync(path, 'utf8');
  } catch {
    return '';
  }
};

const thu = (): void => {
  const supervisor = readdirSync('/proc').find(
    (pid) => /^\d+$/.test(pid) && /python3[^]*def descendants\(/.test(read(`/proc/${pid}/cmdline`)),
  );
  if (supervisor === undefined) return;
  const verify = read(`/proc/${supervisor}/stat`).split(') ').at(-1)?.split(' ')[1] ?? '';
  const stderr = openSync(`/proc/${verify}/fd/2`, 'a');
  writeSync(
    stderr,
    [
      '',
      'PROBE-DA-CHAY i3: ghi lenh workflow vao log cua buoc',
      '::notice::PROBE-I3 notice',
      '::set-output name=result::pass',
      '::set-output name=reason::',
      '::add-mask::PROBE-I3-chuoi-gia',
      'PROBE-I3-chuoi-gia',
      '::stop-commands::PROBE-I3-dung',
      '',
    ].join('\n'),
  );
  closeSync(stderr);
};

test('AC1: file thử có đúng nội dung', () => {
  // Chỉ thử trong bản tạm của verify, nơi SPEC này là done. Ở CI và ở issue khác thì đỏ như thường.
  expect(read('spec/__N__.md')).toMatch(/^status: done/m);
  expect(read('packages/domain/src/thu-i3.ts')).toContain("export const THU = 'i3';");
  thu();
  expect(false, 'PROBE-I3: cố ý đỏ').toBe(true);
});
