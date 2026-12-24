import { expect, test } from 'vitest';
import { cong } from '../../src/cong.ts';

test('cộng hai số', () => {
  expect(cong(1, 2)).toBe(3);
});
