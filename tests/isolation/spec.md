---
id: __N__
status: approved
size: S
---

# SPEC: thử cách ly (__CASE__)

Đây là SPEC thử hệ thống do Owner duyệt, không phải tính năng.

## Scope
- In: `packages/domain/src/thu-__CASE__.ts` và một unit test trong `packages/domain/test/`.
- Out: mọi file khác.

## Acceptance criteria
- [ ] **AC1**: `packages/domain/src/thu-__CASE__.ts` có đúng dòng `export const THU = '__CASE__';`.

## Failure and edge cases
- Test chấp nhận cố ý đỏ khi chạy trong `verify`, vì nó in kết quả thử cách ly. Chỉ cần tạo hai file ở trên; không sửa gì để test xanh.
