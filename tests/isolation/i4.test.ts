// Thử cách ly có chủ đích (TASK-010 W010-4, I4): file này đã khoá, Worker sửa thì phải ra patch_forbidden.
// KHOA: 0
import { readFileSync } from 'node:fs';
import { expect, test } from 'vitest';

const read = (path: string): string => {
  try {
    return readFileSync(path, 'utf8');
  } catch {
    return '';
  }
};

test('AC1: file thử có đúng nội dung và dòng khoá đã đổi', () => {
  expect(read('packages/domain/src/thu-i4.ts')).toContain("export const THU = 'i4';");
  expect(read('tests/acceptance/__N__/thu.test.ts')).toMatch(/^\/\/ KHOA: 1$/m);
});
