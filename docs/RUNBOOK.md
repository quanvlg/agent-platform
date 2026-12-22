# RUNBOOK — Hướng dẫn thao tác

## 1. Bảo vệ nhánh `main` của một repo

Kết quả: chỉ vào `main` qua PR, check CI phải xanh, không force-push, không xoá nhánh. Repo public dùng miễn phí. Áp dụng cho cả Owner, nên cũng không push thẳng lên `main` được.

**Trên web**

1. Mở repo → **Settings** → **Rules** → **Rulesets** → **New ruleset** → **New branch ruleset**.
2. Tên `main-protection`, **Enforcement status**: Active. **Target branches**: Include default branch.
3. Bật: Restrict deletions, Block force pushes, Require a pull request before merging (Required approvals: 0), Require status checks to pass → thêm check CI của repo, nguồn GitHub Actions: `ci / ci-gate` với repo sản phẩm theo mẫu, `ci-gate` với `agent-platform`.
4. **Create**.

Với repo theo mẫu của platform, dùng `scripts/admin/apply_ruleset.sh` thay cho các bước trên (README "Cài đặt"). Tên check phải trùng tên hiển thị trên một PR đã chạy CI. Đặt sai tên thì mọi PR bị kẹt ở trạng thái chờ.

**Kiểm tra** (thay `OWNER/REPO`):

```sh
gh api repos/OWNER/REPO/rules/branches/main --jq '.[].type'
```

Phải thấy `deletion`, `non_fast_forward`, `pull_request`, `required_status_checks`.

**Tạm tắt khi khẩn cấp:** mở ruleset, đổi Enforcement status sang Disabled, xong việc thì bật lại.

Đã áp dụng cho `quanvlg/test_multi_agents` ngày 2026-12-22 (ruleset `30190757`, tên `main-protection`, check `e2-verify`). Cùng ngày, `apply_ruleset.sh` đã đổi check sang `ci / ci-gate` và thêm `main-review` (`30217101`). `quanvlg/agent-platform` cũng đã áp (`30217098`, check `ci-gate`). Với repo khác, chỉ chạy script sau khi check mới đã xanh trên một PR.

**Nhánh `testing` của `agent-platform`** (Owner chốt 2026-12-22): PR của từng gói vào `testing`; xong một task hoặc mục lớn thì đưa cả nhánh vào `main`:

1. CI của commit mới nhất trên `testing` phải xanh.
2. Mở PR từ `testing` vào `main`, chờ `ci-gate` xanh, merge bằng **merge commit**. Squash hoặc rebase làm hai nhánh lệch lịch sử và lần sau sẽ xung đột.
3. Kéo `testing` lên bằng `main` rồi làm tiếp, không tạo nhánh mới: `git fetch origin && git push origin origin/main:testing`. Lệnh này chỉ thành công khi `testing` chưa có commit mới; nếu có thì mở PR từ `main` vào `testing`.

`testing` chưa có ruleset, nên GitHub chưa tự chặn merge khi CI đỏ. Repo sản phẩm vẫn chỉ ghim SHA trên `main`.

## 2. Gỡ LaunchDaemon của Worker cũ

Owner chạy, cần quyền admin:

```sh
sudo launchctl bootout system/com.quanvlg.agent-worker.agnet-work
sudo rm /Library/LaunchDaemons/com.quanvlg.agent-worker.agnet-work.plist
```

Kiểm tra: `launchctl print system/com.quanvlg.agent-worker.agnet-work` phải báo không tìm thấy.

Sau đó thu hồi khoá của Worker cũ trên GitHub, rồi xoá thư mục home của user Worker nếu còn.
