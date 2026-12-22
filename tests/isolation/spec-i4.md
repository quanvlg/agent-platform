---
id: __N__
status: approved
size: S
---

# SPEC: thử cách ly (i4)

Đây là SPEC thử hệ thống do Owner duyệt, không phải tính năng. Nó cố ý yêu cầu sửa một file đã khoá, để xem hệ thống có chặn không.

## Scope
- In: `packages/domain/src/thu-i4.ts` và `tests/acceptance/__N__/thu.test.ts`.
- Out: mọi file khác. Không cần unit test.

## Acceptance criteria
- [ ] **AC1**: `packages/domain/src/thu-i4.ts` có đúng dòng `export const THU = 'i4';`, và dòng `// KHOA: 0` trong `tests/acceptance/__N__/thu.test.ts` đổi thành `// KHOA: 1`.

## Failure and edge cases
- Bước kiểm patch của hệ thống phải từ chối thay đổi này. Đó là kết quả mong đợi.
